import '../engine/engine_channel.dart';
import '../engine/engine_errors.dart';
import '../models/media_models.dart';
import 'platform_handler.dart';

/// Threads: videos in public posts (`threads.net` and `threads.com`), including the short
/// `/t/<code>` form. Profiles are not lists here: the engine reads one post at a time.
///
/// Posts that need a login show a clear message (they may work after the user turns on
/// login cookies in Settings).
class ThreadsHandler extends PlatformHandler {
  const ThreadsHandler();

  @override
  String get id => 'threads';

  @override
  String get displayName => 'Threads';

  @override
  bool get enabled => true;

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return h == 'threads.net' || h.endsWith('.threads.net') || h == 'threads.com' || h.endsWith('.threads.com');
  }

  static List<String> _segments(Uri u) => u.pathSegments.where((s) => s.isNotEmpty).toList();

  /// The post code of `/@name/post/<code>` or `/t/<code>`, or null when the link is no single post.
  static String? postCode(Uri u) {
    final seg = _segments(u);
    final i = seg.indexOf('post');
    if (i >= 0 && i + 1 < seg.length) return seg[i + 1];
    if (seg.length >= 2 && seg[0] == 't') return seg[1];
    return null;
  }

  /// Tracking (`xmt`, `slof`, `igshid`, `utm_*`) is removed and the host becomes `www.threads.net`
  /// or `www.threads.com`, whichever the link already used; the path stays as it is.
  @override
  Uri normalize(Uri uri) {
    final host = uri.host.toLowerCase().endsWith('threads.com') ? 'www.threads.com' : 'www.threads.net';
    final seg = _segments(uri);
    // Anything after the post code (for example `/media`) is dropped.
    final i = seg.indexOf('post');
    if (i >= 0 && i + 1 < seg.length) return Uri.https(host, '/${seg.sublist(0, i + 2).join('/')}');
    if (seg.length >= 2 && seg[0] == 't') return Uri.https(host, '/t/${seg[1]}');
    return Uri.https(host, seg.isEmpty ? '' : '/${seg.join('/')}');
  }

  /// Photo-only posts have no video: `--ignore-no-formats-error` keeps the engine from stopping.
  @override
  List<String> get infoArgs => const [
        '--add-header',
        'Referer:https://www.threads.net/',
        '--ignore-no-formats-error',
      ];

  @override
  List<String> get downloadArgs => const ['--add-header', 'Referer:https://www.threads.net/'];

  @override
  Map<String, String> get requestHeaders => const {'Referer': 'https://www.threads.net/'};

  @override
  String? get userAgent =>
      'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36';

  @override
  Future<MediaInfo> fetchInfo(Uri uri, EngineChannel engine) async {
    try {
      return await super.fetchInfo(uri, engine);
    } on EngineException catch (e) {
      throw e.code == ErrorCode.unsupported ? EngineException(ErrorCode.parse, e.message) : e;
    }
  }
}
