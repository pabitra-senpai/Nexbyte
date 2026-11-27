import '../engine/engine_channel.dart';
import '../engine/engine_errors.dart';
import '../models/media_models.dart';
import 'platform_handler.dart';
import 'redirect_resolver.dart';

/// LinkedIn: videos in public posts (`linkedin.com/posts/...`, `/feed/update/urn:li:...`,
/// `/embed/feed/update/...`, `/video/...`) and `lnkd.in` short links.
///
/// Posts that only members can see show a clear message (they may work after the user
/// turns on login cookies in Settings). LinkedIn Learning courses and live events are not supported.
class LinkedinHandler extends PlatformHandler {
  const LinkedinHandler();

  @override
  String get id => 'linkedin';

  @override
  String get displayName => 'LinkedIn';

  @override
  bool get enabled => true;

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return h == 'lnkd.in' || h == 'linkedin.com' || h.endsWith('.linkedin.com');
  }

  static List<String> _segments(Uri u) => u.pathSegments.where((s) => s.isNotEmpty).toList();

  static bool _isShort(Uri u) => u.host.toLowerCase() == 'lnkd.in';

  /// A link to one post or video.
  static bool _isPost(Uri u) {
    final h = u.host.toLowerCase();
    if (!(h == 'linkedin.com' || h.endsWith('.linkedin.com'))) return false;
    final seg = _segments(u);
    if (seg.isEmpty) return false;
    return seg[0] == 'posts' ||
        seg[0] == 'video' ||
        (seg[0] == 'feed' && seg.length >= 3 && seg[1] == 'update') ||
        (seg[0] == 'embed' && seg.contains('update'));
  }

  /// Country sites (`in.linkedin.com`) become `www.linkedin.com`; tracking (`utm_*`, `rcm`,
  /// `trk`, `lipi`) is removed. `lnkd.in` links keep their host.
  @override
  Uri normalize(Uri uri) {
    final host = uri.host.toLowerCase();
    if (host == 'lnkd.in') return Uri.https('lnkd.in', uri.path);
    final seg = _segments(uri);
    return Uri.https('www.linkedin.com', seg.isEmpty ? '' : '/${seg.join('/')}');
  }

  @override
  Map<String, String> get requestHeaders => const {'Referer': 'https://www.linkedin.com/'};

  // ------------------------------------------------------------------ short links

  /// Follows an `lnkd.in` link. null = could not resolve.
  /// A static field so tests can replace it (no network in tests).
  static Future<Uri?> Function(Uri) resolver = _resolveShort;

  static Future<Uri?> _resolveShort(Uri u) => followRedirects(u, isDone: _isPost);

  @override
  Future<MediaInfo> fetchInfo(Uri uri, EngineChannel engine) async {
    var target = uri;
    if (_isShort(uri)) {
      try {
        final r = await resolver(uri);
        if (r != null && matches(r) && _isPost(r)) target = normalize(r);
      } catch (_) {
        target = uri; // fall back to the short link itself
      }
    }
    try {
      return await super.fetchInfo(target, engine);
    } on EngineException catch (e) {
      if (target != uri && e.code != ErrorCode.network && e.code != ErrorCode.timeout) {
        try {
          return await super.fetchInfo(uri, engine);
        } on EngineException catch (e2) {
          throw _readable(e2);
        }
      }
      throw _readable(e);
    }
  }

  /// A post without a video would otherwise say "Site not supported yet", which is wrong.
  static EngineException _readable(EngineException e) =>
      e.code == ErrorCode.unsupported ? EngineException(ErrorCode.parse, e.message) : e;
}
