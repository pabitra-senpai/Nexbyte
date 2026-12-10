import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import '../../core/app_config.dart';

class ReleaseAsset {
  const ReleaseAsset({required this.name, required this.url, required this.size});

  final String name;
  final String url;
  final int size;
}

class ReleaseInfo {
  const ReleaseInfo({required this.tag, required this.notes, required this.assets});

  final String tag;
  final String notes;
  final List<ReleaseAsset> assets;

  String get version => tag.startsWith('v') ? tag.substring(1) : tag;

  /// Bullet lines under "What's new" in the release notes (stops at a `---` line).
  List<String> get whatsNew {
    final out = <String>[];
    for (final raw in notes.split('\n')) {
      final line = raw.trim();
      if (line == '---') break;
      if (!(line.startsWith('- ') || line.startsWith('* '))) continue;
      var t = line.substring(2).trim();
      t = t.replaceFirst(
        RegExp(r'^(new|improved|improve|fixed|fix|feat)\s*:\s*', caseSensitive: false),
        '',
      );
      if (t.isEmpty) continue;
      out.add(t[0].toUpperCase() + t.substring(1));
      if (out.length >= 10) break;
    }
    return out;
  }

  ReleaseAsset? get checksums {
    for (final a in assets) {
      if (a.name.toLowerCase() == 'sha256sums.txt') return a;
    }
    return null;
  }
}

const _requestLimit = Duration(seconds: 20);

HttpClient _newClient() => HttpClient()
  ..userAgent = 'Nexbyte'
  ..connectionTimeout = const Duration(seconds: 10);

/// Talks to GitHub Releases (no login needed for public repos).
class UpdateRepository {
  Future<ReleaseInfo?> fetchLatest() async {
    if (!AppConfig.repoConfigured) return null;
    final client = _newClient();
    try {
      // Without a time limit a dead connection kept "Checking…" on screen forever.
      return await _latest(client).timeout(_requestLimit);
    } finally {
      client.close(force: true);
    }
  }

  Future<ReleaseInfo?> _latest(HttpClient client) async {
    final req = await client.getUrl(Uri.parse(AppConfig.latestReleaseApi));
    req.headers.set('Accept', 'application/vnd.github+json');
    final res = await req.close();
    if (res.statusCode == 404) {
      await res.drain<void>();
      return null; // no releases yet
    }
    if (res.statusCode != 200) {
      await res.drain<void>();
      throw HttpException('GitHub returned ${res.statusCode}');
    }
    final body = await res.transform(utf8.decoder).join();
    return parseRelease(jsonDecode(body) as Map<String, dynamic>);
  }

  static ReleaseInfo? parseRelease(Map<String, dynamic> j) {
    if (j['draft'] == true || j['prerelease'] == true) return null;
    final tag = j['tag_name'] as String?;
    if (tag == null) return null;
    final assets = <ReleaseAsset>[
      for (final a in (j['assets'] as List?) ?? const [])
        if (a is Map && a['name'] is String && a['browser_download_url'] is String)
          ReleaseAsset(
            name: a['name'] as String,
            url: a['browser_download_url'] as String,
            size: (a['size'] as num?)?.toInt() ?? 0,
          ),
    ];
    return ReleaseInfo(tag: tag, notes: (j['body'] as String?) ?? '', assets: assets);
  }

  /// Chooses the APK that matches the phone's CPU (first ABI = most preferred).
  static ReleaseAsset? pickApk(List<ReleaseAsset> assets, List<String> abis) {
    final apks = assets.where((a) => a.name.toLowerCase().endsWith('.apk')).toList();
    if (apks.isEmpty) return null;
    for (final abi in abis) {
      for (final a in apks) {
        if (a.name.toLowerCase().contains('-${abi.toLowerCase()}.apk')) return a;
      }
    }
    for (final a in apks) {
      if (a.name.toLowerCase().contains('universal')) return a;
    }
    return apks.length == 1 ? apks.first : null;
  }

  Future<File> download(ReleaseAsset asset, String dir, void Function(double) onProgress) async {
    final folder = Directory(dir);
    if (folder.existsSync()) folder.deleteSync(recursive: true);
    folder.createSync(recursive: true);
    final file = File('$dir/nexbyte-update.apk');

    final client = _newClient();
    try {
      final req = await client.getUrl(Uri.parse(asset.url));
      // A server that never answers must fail too, not only a transfer that stalls.
      final res = await req.close().timeout(_requestLimit);
      if (res.statusCode != 200) throw HttpException('Download failed (${res.statusCode})');
      final total = res.contentLength > 0 ? res.contentLength : asset.size;
      final sink = file.openWrite();
      var received = 0;
      try {
        // A connection that goes silent for 30 s fails instead of hanging.
        await for (final chunk in res.timeout(const Duration(seconds: 30))) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) onProgress((received / total).clamp(0.0, 1.0));
        }
      } finally {
        await sink.close();
      }
      return file;
    } finally {
      client.close(force: true);
    }
  }

  /// true = checksum matches, false = mismatch, null = release has no checksum file.
  Future<bool?> verify(File apk, ReleaseInfo release, String apkAssetName) async {
    final sums = release.checksums;
    if (sums == null) return null;
    final client = _newClient();
    try {
      final req = await client.getUrl(Uri.parse(sums.url));
      final res = await req.close().timeout(_requestLimit);
      if (res.statusCode != 200) {
        await res.drain<void>();
        return null;
      }
      final text = await res.transform(utf8.decoder).join().timeout(_requestLimit);
      String? expected;
      for (final line in text.split('\n')) {
        final parts = line.trim().split(RegExp(r'\s+'));
        if (parts.length >= 2 && parts.last.replaceAll('*', '') == apkAssetName) {
          expected = parts.first.toLowerCase();
        }
      }
      if (expected == null) return null;
      final digest = await sha256.bind(apk.openRead()).first;
      return digest.toString() == expected;
    } finally {
      client.close(force: true);
    }
  }
}
