import '../engine/engine_channel.dart';
import '../engine/engine_errors.dart';
import '../models/media_models.dart';
import 'platform_handler.dart';
import 'redirect_resolver.dart';

/// X (Twitter): videos and GIFs in public posts, from `x.com`, `twitter.com`, the mobile site,
/// `t.co` short links and the preview mirrors (`fxtwitter.com`, `vxtwitter.com`, `fixupx.com`).
///
/// Posts without a video, protected accounts and sensitive posts that need a login show a clear
/// message (sensitive posts may work after the user turns on login cookies in Settings).
/// Live broadcasts are not supported.
class XHandler extends PlatformHandler {
  const XHandler();

  @override
  String get id => 'x';

  @override
  String get displayName => 'X (Twitter)';

  @override
  bool get enabled => true;

  static const _mirrors = {'fxtwitter.com', 'vxtwitter.com', 'fixupx.com', 'fixvx.com'};

  static bool _isXHost(String h) =>
      h == 'x.com' ||
      h == 'twitter.com' ||
      h.endsWith('.x.com') ||
      h.endsWith('.twitter.com') ||
      _mirrors.contains(h) ||
      _mirrors.any((m) => h.endsWith('.$m'));

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return h == 't.co' || _isXHost(h);
  }

  static List<String> _segments(Uri u) => u.pathSegments.where((s) => s.isNotEmpty).toList();

  /// The numeric id of a post: `/<name>/status/<id>`, `/i/status/<id>`, `/i/web/status/<id>`,
  /// `/<name>/statuses/<id>`. null when the link is not a single post.
  static String? statusId(Uri u) {
    final seg = _segments(u);
    for (var i = 0; i < seg.length - 1; i++) {
      if ((seg[i] == 'status' || seg[i] == 'statuses') && RegExp(r'^\d+$').hasMatch(seg[i + 1])) {
        return seg[i + 1];
      }
    }
    return null;
  }

  static bool _isShort(Uri u) => u.host.toLowerCase() == 't.co';

  /// A post ends up as `https://x.com/<name>/status/<id>` without tracking (`s`, `t`, `ref_src`)
  /// and without the `/video/1` or `/photo/1` tail. `t.co` links keep their host.
  @override
  Uri normalize(Uri uri) {
    final host = uri.host.toLowerCase();
    if (host == 't.co') return Uri.https('t.co', uri.path);
    final id = statusId(uri);
    if (id == null) return Uri.https('x.com', uri.path);
    final seg = _segments(uri);
    final name = seg.isNotEmpty && seg.first != 'i' ? seg.first : 'i';
    return Uri.https('x.com', '/$name/status/$id');
  }

  /// The media servers expect the site as the referrer.
  @override
  List<String> get infoArgs => const ['--add-header', 'Referer:https://x.com/'];

  @override
  List<String> get downloadArgs => const ['--add-header', 'Referer:https://x.com/'];

  @override
  Map<String, String> get requestHeaders => const {'Referer': 'https://x.com/'};

  // ------------------------------------------------------------------ short links

  /// Follows a `t.co` link to the real post link. null = could not resolve.
  /// A static field so tests can replace it (no network in tests).
  static Future<Uri?> Function(Uri) resolver = _resolveShort;

  static Future<Uri?> _resolveShort(Uri u) =>
      followRedirects(u, isDone: (next) => _isXHost(next.host.toLowerCase()) && statusId(next) != null);

  @override
  Future<MediaInfo> fetchInfo(Uri uri, EngineChannel engine) async {
    var target = uri;
    if (_isShort(uri)) {
      try {
        final r = await resolver(uri);
        if (r != null && _isXHost(r.host.toLowerCase()) && statusId(r) != null) target = normalize(r);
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
