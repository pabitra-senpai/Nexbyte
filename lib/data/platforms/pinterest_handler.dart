import 'dart:io';

import '../engine/engine_channel.dart';
import '../engine/engine_errors.dart';
import '../models/media_models.dart';
import 'platform_handler.dart';

/// Pinterest: video pins, image pins and pin.it short links (public pins).
///
/// Image-only pins have no video, so the engine reads them with
/// `--ignore-no-formats-error` and the app saves the original image.
/// Private pins and boards that need a login show a clear message
/// (or work after the user turns on login cookies in Settings).
class PinterestHandler extends PlatformHandler {
  const PinterestHandler();

  @override
  String get id => 'pinterest';

  @override
  String get displayName => 'Pinterest';

  @override
  bool get enabled => true;

  // pinterest.com plus the country sites (pinterest.fr, pinterest.co.uk, pinterest.com.au ...).
  static final _hostRe = RegExp(r'^(?:[a-z0-9-]+\.)*pinterest\.[a-z]{2,3}(?:\.[a-z]{2})?$');

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return h == 'pin.it' || _hostRe.hasMatch(h);
  }

  /// Pinterest's image CDN and pages expect the site as the referrer.
  /// `--ignore-no-formats-error` lets image pins through: they have no video, and without
  /// this flag yt-dlp stops with "No video formats found".
  @override
  List<String> get infoArgs => const [
        '--add-header',
        'Referer:https://www.pinterest.com/',
        '--ignore-no-formats-error',
      ];

  @override
  List<String> get downloadArgs => const ['--add-header', 'Referer:https://www.pinterest.com/'];

  /// Images are fetched by the app itself (not yt-dlp), so they need the same Referer
  /// and a browser-like User-Agent.
  @override
  Map<String, String> get requestHeaders => const {'Referer': 'https://www.pinterest.com/'};

  @override
  String? get userAgent =>
      'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36';

  static final _pinSegment = RegExp(r'^(?:[\w-]+--)?(\d+)$');

  /// The numeric pin id of a link (`/pin/123/`, `/pin/some-title--123/`, `/pin/123/sent/`), or null.
  static String? pinId(Uri uri) {
    final seg = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    for (var i = 0; i < seg.length - 1; i++) {
      if (seg[i].toLowerCase() == 'pin') {
        final m = _pinSegment.firstMatch(seg[i + 1]);
        if (m != null) return m.group(1);
      }
    }
    return null;
  }

  /// Removes tracking (`utm_*`, `invite_code`, `sfo`, ...), the language prefix, the title
  /// slug and country hosts, so every pin ends up as `https://www.pinterest.com/pin/<id>/`.
  /// Short `pin.it` links keep their host (they are resolved in [fetchInfo]); other links
  /// (boards, profiles) only lose their query.
  @override
  Uri normalize(Uri uri) {
    final h = uri.host.toLowerCase();
    final id = pinId(uri);
    if (id != null) return Uri.https('www.pinterest.com', '/pin/$id/');
    if (h == 'pin.it') return Uri.https('pin.it', uri.path);
    return Uri.https(h, uri.path);
  }

  // ------------------------------------------------------------------ short links

  /// Follows a pin.it short link to the real pin link. null = could not resolve.
  /// A static field so tests can replace it (no network in tests).
  static Future<Uri?> Function(Uri) resolver = _followRedirects;

  @override
  Future<MediaInfo> fetchInfo(Uri uri, EngineChannel engine) async {
    var target = uri;
    if (uri.host.toLowerCase() == 'pin.it') {
      try {
        final r = await resolver(uri);
        if (r != null && matches(r) && r.host.toLowerCase() != 'pin.it') target = normalize(r);
      } catch (_) {
        target = uri; // fall back to the short link itself
      }
    }
    try {
      return await super.fetchInfo(target, engine);
    } on EngineException catch (e) {
      // The resolved link failed: the short link is the last resort.
      if (target == uri || e.code == ErrorCode.network || e.code == ErrorCode.timeout) rethrow;
      return await super.fetchInfo(uri, engine);
    }
  }

  static const _browserUa =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/124.0.0.0 Safari/537.36';

  static Future<Uri?> _followRedirects(Uri start) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8)
      ..userAgent = _browserUa;
    try {
      var current = start;
      for (var hop = 0; hop < 6; hop++) {
        final req = await client.getUrl(current).timeout(const Duration(seconds: 8));
        req.followRedirects = false;
        req.headers.set(HttpHeaders.acceptLanguageHeader, 'en-US,en;q=0.9');
        final res = await req.close().timeout(const Duration(seconds: 8));
        await res.drain<void>().timeout(const Duration(seconds: 8));
        if (!res.isRedirect) return current == start ? null : current;
        final loc = res.headers.value(HttpHeaders.locationHeader);
        if (loc == null || loc.isEmpty) return null;
        current = current.resolve(loc);
        if (pinId(current) != null) return current; // the real pin is enough, stop here
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
