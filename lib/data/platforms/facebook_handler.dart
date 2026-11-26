import 'dart:io';

import '../engine/engine_channel.dart';
import '../engine/engine_errors.dart';
import '../models/media_models.dart';
import 'platform_handler.dart';

/// Facebook: videos, Reels, Watch videos and fb.watch short links.
///
/// Public videos work without a login. Private videos, friends-only posts and
/// some group videos need a logged-in session, so they show a clear message
/// (or work after the user turns on login cookies in Settings).
class FacebookHandler extends PlatformHandler {
  const FacebookHandler();

  @override
  String get id => 'facebook';

  @override
  String get displayName => 'Facebook';

  @override
  bool get enabled => true;

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return h == 'facebook.com' || h.endsWith('.facebook.com') || h == 'fb.watch' || h == 'fb.com';
  }

  /// Facebook's CDN and pages expect the site as the referrer.
  @override
  List<String> get infoArgs => const ['--add-header', 'Referer:https://www.facebook.com/'];

  @override
  List<String> get downloadArgs => const ['--add-header', 'Referer:https://www.facebook.com/'];

  @override
  Map<String, String> get requestHeaders => const {'Referer': 'https://www.facebook.com/'};

  /// The only query parameters that decide which video a link points to.
  /// Everything else (`fbclid`, `mibextid`, `rdid`, `share_url`, `__cft__`, ...) is tracking.
  static const _keep = {
    'v',
    'video_id',
    'story_fbid',
    'id',
    'fbid',
    'set',
    'multi_permalinks',
    'href',
  };

  /// Removes tracking parameters and turns mobile hosts (`m.`, `mbasic.`, `web.`,
  /// `touch.`) and `fb.com` into `www.facebook.com`. Short `fb.watch` links keep
  /// their host (the engine follows them), only the query is cleaned.
  /// Share links (`/share/v/<id>/`, `/share/r/<id>/`) keep their path.
  @override
  Uri normalize(Uri uri) {
    final h = uri.host.toLowerCase();
    final kept = <String, String>{
      for (final e in uri.queryParameters.entries)
        if (_keep.contains(e.key) && e.value.isNotEmpty) e.key: e.value,
    };
    final host = h == 'fb.watch' ? 'fb.watch' : 'www.facebook.com';
    return Uri(
      scheme: 'https',
      host: host,
      path: uri.path,
      queryParameters: kept.isEmpty ? null : kept,
    );
  }

  // ------------------------------------------------------------------ login-wall fallback
  //
  // Facebook often answers a logged-out request with its login page even for a public
  // video, depending on the link form: `/share/...` and `fb.watch` links redirect through
  // a login check, and one video can work as `/reel/ID` but not as `/watch/?v=ID`.
  // So: (1) short and share links are resolved to the real video link first, and
  // (2) if the engine reports "login needed", the same video is tried in its other forms.

  static final _idRe = RegExp(r'^\d{5,}$');

  /// Error codes after which another form of the same link is worth a try.
  static const _retryCodes = {
    ErrorCode.fbLogin,
    ErrorCode.loginRequired,
    ErrorCode.parse,
    ErrorCode.unknown,
  };

  /// Follows a share / short link to the real video link. null = could not resolve.
  /// A static field so tests can replace it (no network in tests).
  static Future<Uri?> Function(Uri) resolver = _followRedirects;

  /// The numeric video id of a link, or null (share links and vanity links have none).
  static String? videoId(Uri uri) {
    for (final k in const ['v', 'video_id']) {
      final v = uri.queryParameters[k];
      if (v != null && _idRe.hasMatch(v)) return v;
    }
    final seg = uri.pathSegments;
    for (var i = 0; i < seg.length - 1; i++) {
      if ((seg[i] == 'reel' || seg[i] == 'videos') && _idRe.hasMatch(seg[i + 1])) return seg[i + 1];
    }
    return null;
  }

  /// The link itself first, then the other forms of the same video (when its id is known).
  static List<Uri> candidates(Uri uri) {
    final out = <Uri>[uri];
    final id = videoId(uri);
    if (id == null) return out;
    for (final u in [
      Uri.https('www.facebook.com', '/reel/$id'),
      Uri.https('www.facebook.com', '/watch/', {'v': id}),
      Uri.https('www.facebook.com', '/video.php', {'v': id}),
    ]) {
      if (!out.any((o) => o.toString() == u.toString())) out.add(u);
    }
    return out;
  }

  bool _needsResolving(Uri uri) =>
      uri.host.toLowerCase() == 'fb.watch' || uri.path.startsWith('/share/');

  @override
  Future<MediaInfo> fetchInfo(Uri uri, EngineChannel engine) async {
    Uri? resolved;
    if (_needsResolving(uri)) {
      try {
        final r = await resolver(uri);
        if (r != null) resolved = normalize(r);
      } catch (_) {
        resolved = null; // fall back to the original link
      }
    }
    final tries = <Uri>[
      ...candidates(resolved ?? uri),
      if (resolved != null && resolved.toString() != uri.toString()) uri,
    ];

    EngineException? first;
    for (final t in tries) {
      try {
        return await super.fetchInfo(t, engine);
      } on EngineException catch (e) {
        first ??= e;
        if (!_retryCodes.contains(e.code)) rethrow;
      }
    }
    throw first!; // tries is never empty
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
        var next = current.resolve(loc);
        if (next.path.startsWith('/login')) {
          // The login page carries the real target in `next`.
          final target = next.queryParameters['next'];
          final t = target == null ? null : Uri.tryParse(target);
          if (t == null) return null;
          next = t.hasScheme ? t : Uri.https('www.facebook.com').resolveUri(t);
        }
        current = next;
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}

