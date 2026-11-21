import '../models/media_models.dart';
import 'engine_errors.dart';

const _imageExts = ['jpg', 'jpeg', 'png', 'webp'];

String _extOf(String url) {
  final path = url.toLowerCase().split('?').first;
  final dot = path.lastIndexOf('.');
  return dot < 0 ? '' : path.substring(dot + 1);
}

int _w(Map t) => ((t['width'] as num?) ?? 0).toInt();
int _area(Map t) => _w(t) * ((t['height'] as num?) ?? 0).toInt();

/// Builds an [ImageAsset] from a yt-dlp `thumbnails` list (or `thumbnail`).
ImageAsset? thumbnailAsset(Map<String, dynamic> j) {
  var list = (j['thumbnails'] as List?)?.whereType<Map>().where((t) => t['url'] is String).toList() ?? <Map>[];
  final plain = list.where((t) {
    final e = _extOf(t['url'] as String);
    return e == 'jpg' || e == 'jpeg' || e == 'png';
  }).toList();
  if (plain.isNotEmpty) list = plain;

  if (list.isEmpty) {
    final t = j['thumbnail'];
    return t is String && t.isNotEmpty ? ImageAsset(original: t) : null;
  }

  if (list.every((t) => _area(t) == 0)) {
    // yt-dlp lists thumbnails from worst to best when sizes are unknown.
    list = list.reversed.toList();
  } else {
    list.sort((a, b) => _area(b).compareTo(_area(a)));
  }

  String? widest(int max) {
    for (final t in list) {
      final w = _w(t);
      if (w > 0 && w <= max) return t['url'] as String;
    }
    return null;
  }

  return ImageAsset(original: list.first['url'] as String, hd: widest(1280), standard: widest(640));
}

String? _entryImageUrl(Map<String, dynamic> e) {
  final url = e['url'];
  final ext = (e['ext'] as String?)?.toLowerCase() ?? (url is String ? _extOf(url) : '');
  if (url is String && _imageExts.contains(ext)) return url;
  return thumbnailAsset(e)?.original;
}

/// Converts yt-dlp JSON into the app's [MediaInfo].
MediaInfo parseMediaInfo(
  Map<String, dynamic> j, {
  required String sourceUrl,
  required String platformId,
  required String platformName,
}) {
  if (j['is_live'] == true) {
    throw EngineException('live', 'Live streams are not supported yet');
  }

  final heights = <int>{};
  for (final f in (j['formats'] as List?) ?? const []) {
    if (f is! Map) continue;
    final vcodec = f['vcodec'];
    final h = f['height'];
    if (h is int && h >= 144 && vcodec != null && vcodec != 'none') heights.add(h);
  }
  final sortedHeights = heights.toList()..sort((a, b) => b.compareTo(a));

  var images = <ImageAsset>[];
  final entries = j['entries'];
  if (entries is List && entries.isNotEmpty) {
    for (final e in entries) {
      if (e is! Map) continue;
      final u = _entryImageUrl(Map<String, dynamic>.from(e));
      if (u != null) images.add(ImageAsset(original: u));
    }
  } else {
    final single = thumbnailAsset(j);
    if (single != null) images = [single];
  }

  final durationSec = j['duration'];
  final hasVideo = sortedHeights.isNotEmpty || durationSec is num;
  final thumb = (j['thumbnail'] as String?) ?? (images.isNotEmpty ? images.first.preview : null);

  return MediaInfo(
    id: (j['id'] ?? '').toString(),
    sourceUrl: sourceUrl,
    platformId: platformId,
    platformName: platformName,
    title: ((j['title'] as String?)?.trim().isNotEmpty ?? false) ? (j['title'] as String).trim() : 'Untitled',
    author: ((j['uploader'] ?? j['channel'] ?? j['uploader_id'] ?? '') as Object).toString(),
    duration: durationSec is num && hasVideo ? Duration(seconds: durationSec.toInt()) : null,
    thumbnailUrl: thumb,
    videoHeights: sortedHeights,
    images: images,
  );
}

/// yt-dlp arguments for a download request (video / audio only; images use HTTP).
List<String> buildYtDlpArgs(DownloadRequest r) {
  final args = <String>['--newline', '--no-warnings', ...r.extraArgs];
  switch (r.kind) {
    case MediaKind.video:
      final h = r.height;
      final selector = h == null
          ? 'bv*[ext=mp4]+ba[ext=m4a]/b[ext=mp4]/bv*+ba/b'
          : 'bv*[height<=$h][ext=mp4]+ba[ext=m4a]/b[height<=$h][ext=mp4]/bv*[height<=$h]+ba/b[height<=$h]';
      args.addAll(['-f', selector, '--merge-output-format', 'mp4']);
    case MediaKind.audio:
      if (r.audioFormat == 'mp3') {
        args.addAll(['-f', 'bestaudio/best', '-x', '--audio-format', 'mp3', '--audio-quality', r.audioQuality ?? '192K']);
      } else {
        args.addAll(['-f', 'bestaudio[ext=m4a]/bestaudio', '-x', '--audio-format', 'm4a']);
      }
    case MediaKind.image:
      break;
  }
  return args;
}
