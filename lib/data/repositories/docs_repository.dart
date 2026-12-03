import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_config.dart';
import 'prefs.dart';

/// The pages under Settings > About. Their text lives in files of the repository, so it can be
/// changed without a new release; a copy of each file is also packed into the app.
enum AppDoc {
  whatsNew('whats-new', "What's new", ['CHANGELOG.md']),
  help('help', 'Help & FAQ', ['docs/HELP.md']),
  privacy('privacy', 'Privacy policy', ['docs/PRIVACY.md']),
  terms('terms', 'Terms of use', ['docs/TERMS.md']),
  licenses('licenses', 'Licenses', ['NOTICE', 'LICENSE'], markdown: false);

  const AppDoc(this.slug, this.title, this.paths, {this.markdown = true});

  /// The last part of the page's route.
  final String slug;
  final String title;

  /// Paths in the repository, which are also the asset names (see pubspec.yaml).
  final List<String> paths;
  final bool markdown;

  static AppDoc? bySlug(String? slug) {
    for (final d in values) {
      if (d.slug == slug) return d;
    }
    return null;
  }
}

enum DocStatus {
  /// A saved copy is shown while the newest one is being fetched.
  checking,

  /// This is the newest text from GitHub.
  latest,

  /// GitHub could not be reached: a saved copy is shown.
  saved,
}

class DocSnapshot {
  const DocSnapshot(this.text, this.status);

  final String text;
  final DocStatus status;
}

/// Returns the text at [url]. Throws when it cannot be read.
typedef DocFetcher = Future<String> Function(Uri url);

/// Returns the copy of a file that was packed into the app.
typedef DocAssetLoader = Future<String> Function(String path);

const _timeLimit = Duration(seconds: 15);
const _maxBytes = 512 * 1024;

Future<String> _fetchText(Uri url) async {
  final client = HttpClient()
    ..userAgent = 'Nexbyte'
    ..connectionTimeout = const Duration(seconds: 10);
  Future<String> read() async {
    final res = await (await client.getUrl(url)).close();
    if (res.statusCode != 200) throw HttpException('GitHub returned ${res.statusCode}');
    final bytes = <int>[];
    await for (final chunk in res) {
      bytes.addAll(chunk);
      if (bytes.length > _maxBytes) throw const HttpException('The page is too large');
    }
    return utf8.decode(bytes);
  }

  try {
    return await read().timeout(_timeLimit);
  } finally {
    client.close(force: true);
  }
}

class DocsRepository {
  DocsRepository(this._prefs, {DocFetcher? fetch, DocAssetLoader? asset})
      : _fetch = fetch ?? _fetchText,
        _asset = asset ?? rootBundle.loadString;

  final SharedPreferences _prefs;
  final DocFetcher _fetch;
  final DocAssetLoader _asset;

  static String cacheKey(AppDoc doc) => 'doc_cache_${doc.slug}';

  /// The last text fetched from GitHub, else the copy packed into the app, else null.
  Future<String?> saved(AppDoc doc) async {
    final cached = _prefs.getString(cacheKey(doc));
    if (cached != null && cached.trim().isNotEmpty) return cached;
    try {
      return _join([for (final p in doc.paths) await _asset(p)]);
    } catch (_) {
      return null;
    }
  }

  /// Fetches the newest text and keeps it. Throws when any of its files cannot be read.
  Future<String> latest(AppDoc doc) async {
    final parts = <String>[];
    for (final p in doc.paths) {
      final text = await _fetch(Uri.parse('${AppConfig.rawBaseUrl}/$p'));
      if (text.trim().isEmpty) throw const FormatException('The page is empty');
      parts.add(text);
    }
    final text = _join(parts);
    await _prefs.setString(cacheKey(doc), text);
    return text;
  }

  /// First the saved copy (at once), then the newest text.
  /// Ends with an error only when there is nothing at all to show.
  Stream<DocSnapshot> watch(AppDoc doc) async* {
    final old = await saved(doc);
    if (old != null) yield DocSnapshot(old, DocStatus.checking);
    try {
      yield DocSnapshot(await latest(doc), DocStatus.latest);
    } catch (_) {
      if (old == null) rethrow;
      yield DocSnapshot(old, DocStatus.saved);
    }
  }

  static String _join(List<String> parts) => parts.join('\n\n');
}

final docsRepositoryProvider = Provider<DocsRepository>((ref) => DocsRepository(ref.read(sharedPrefsProvider)));

/// Read only while its page is open, so nothing is fetched at app start.
final docProvider = StreamProvider.autoDispose.family<DocSnapshot, AppDoc>(
  (ref, doc) => ref.watch(docsRepositoryProvider).watch(doc),
);
