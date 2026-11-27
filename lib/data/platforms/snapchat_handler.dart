import '../engine/engine_channel.dart';
import '../engine/engine_errors.dart';
import '../models/media_models.dart';
import 'platform_handler.dart';
import 'redirect_resolver.dart';

/// Snapchat: public Spotlight videos (`snapchat.com/spotlight/<id>`), public stories
/// (`story.snapchat.com/s/...`, `snapchat.com/p/...`) and `snapchat.com/t/<code>` short links.
///
/// Private snaps and profiles (`/add/<name>`) cannot be downloaded.
class SnapchatHandler extends PlatformHandler {
  const SnapchatHandler();

  @override
  String get id => 'snapchat';

  @override
  String get displayName => 'Snapchat';

  @override
  bool get enabled => true;

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return h == 'snapchat.com' || h.endsWith('.snapchat.com');
  }

  static List<String> _segments(Uri u) => u.pathSegments.where((s) => s.isNotEmpty).toList();

  /// `snapchat.com/t/<code>`: the real link is found by following the redirects (see [fetchInfo]).
  static bool _isShort(Uri u) {
    final seg = _segments(u);
    return u.host.toLowerCase().endsWith('snapchat.com') && seg.length >= 2 && seg[0] == 't';
  }

  /// A page the engine can read: Spotlight, a story or a public post.
  static bool _isContent(Uri u) {
    final seg = _segments(u);
    if (!u.host.toLowerCase().endsWith('snapchat.com')) return false;
    if (u.host.toLowerCase() == 'story.snapchat.com') return seg.isNotEmpty;
    return seg.length >= 2 && const {'spotlight', 'story', 'p'}.contains(seg[0]);
  }

  /// Tracking (`sender_web_id`, `device_type`, `is_copy_url`, `utm_*`) is removed; the host
  /// becomes `www.snapchat.com`, except for `story.snapchat.com` which keeps its own.
  @override
  Uri normalize(Uri uri) {
    final host = uri.host.toLowerCase() == 'story.snapchat.com' ? 'story.snapchat.com' : 'www.snapchat.com';
    final seg = _segments(uri);
    return Uri.https(host, seg.isEmpty ? '' : '/${seg.join('/')}');
  }

  @override
  Map<String, String> get requestHeaders => const {'Referer': 'https://www.snapchat.com/'};

  // ------------------------------------------------------------------ short links

  /// Follows a short link to the real Spotlight/story link. null = could not resolve.
  /// A static field so tests can replace it (no network in tests).
  static Future<Uri?> Function(Uri) resolver = _resolveShort;

  static Future<Uri?> _resolveShort(Uri u) => followRedirects(u, isDone: (next) => _isContent(next));

  @override
  Future<MediaInfo> fetchInfo(Uri uri, EngineChannel engine) async {
    var target = uri;
    if (_isShort(uri)) {
      try {
        final r = await resolver(uri);
        if (r != null && matches(r) && _isContent(r)) target = normalize(r);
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

  /// Profiles and private snaps would otherwise say "Site not supported yet", which is wrong.
  static EngineException _readable(EngineException e) =>
      e.code == ErrorCode.unsupported ? EngineException(ErrorCode.parse, e.message) : e;
}
