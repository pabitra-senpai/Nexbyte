import '../engine/engine_channel.dart';
import '../engine/engine_errors.dart';
import '../models/media_models.dart';
import 'platform_handler.dart';
import 'redirect_resolver.dart';

/// Reddit: posts with a video (also from `old.`, `np.` and `m.reddit.com`), the app's share links
/// (`reddit.com/r/<sub>/s/<code>`) and `redd.it` short links. Public posts need no login.
///
/// The engine reads one post at a time, so subreddit and profile pages are not lists here.
class RedditHandler extends PlatformHandler {
  const RedditHandler();

  @override
  String get id => 'reddit';

  @override
  String get displayName => 'Reddit';

  @override
  bool get enabled => true;

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return h == 'redd.it' || h == 'v.redd.it' || h == 'reddit.com' || h.endsWith('.reddit.com');
  }

  static List<String> _segments(Uri u) => u.pathSegments.where((s) => s.isNotEmpty).toList();

  static bool _isRedditHost(String h) => h == 'reddit.com' || h.endsWith('.reddit.com');

  /// `redd.it/<id>`, `v.redd.it/<id>` and the share links `reddit.com/r/<sub>/s/<code>`:
  /// the real post link is found by following their redirects (see [fetchInfo]).
  static bool _isShort(Uri u) {
    final h = u.host.toLowerCase();
    if (h == 'redd.it' || h == 'v.redd.it') return true;
    final seg = _segments(u);
    return _isRedditHost(h) &&
        seg.length >= 4 &&
        (seg[0] == 'r' || seg[0] == 'u' || seg[0] == 'user') &&
        seg[2] == 's';
  }

  /// A link to one post: `reddit.com/r/<sub>/comments/<id>/...`.
  static bool _isPost(Uri u) => _isRedditHost(u.host.toLowerCase()) && _segments(u).contains('comments');

  /// Every post ends up as `https://www.reddit.com/<path>` without tracking (`utm_*`, `context`,
  /// `share_id`). Short links on `redd.it` keep their host.
  @override
  Uri normalize(Uri uri) {
    final host = uri.host.toLowerCase();
    if (host == 'redd.it' || host == 'v.redd.it') return Uri.https(host, uri.path);
    final seg = _segments(uri);
    return Uri.https('www.reddit.com', seg.isEmpty ? '' : '/${seg.join('/')}');
  }

  // ------------------------------------------------------------------ short links

  /// Follows a short or share link to the real post link. null = could not resolve.
  /// A static field so tests can replace it (no network in tests).
  static Future<Uri?> Function(Uri) resolver = _resolveShort;

  static Future<Uri?> _resolveShort(Uri u) => followRedirects(u, isDone: _isPost);

  @override
  Future<MediaInfo> fetchInfo(Uri uri, EngineChannel engine) async {
    if (!_isShort(uri)) return super.fetchInfo(uri, engine);
    var target = uri;
    try {
      final r = await resolver(uri);
      if (r != null && _isPost(r)) target = normalize(r);
    } catch (_) {
      target = uri; // fall back to the short link itself
    }
    try {
      return await super.fetchInfo(target, engine);
    } on EngineException catch (e) {
      // The resolved link failed: the short link is the last resort.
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

  /// An unresolved short link would otherwise say "Site not supported yet", which is wrong.
  static EngineException _readable(EngineException e) =>
      e.code == ErrorCode.unsupported ? EngineException(ErrorCode.parse, e.message) : e;
}
