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
}
