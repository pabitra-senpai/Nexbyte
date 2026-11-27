import 'platform_handler.dart';
import '../models/media_models.dart';

/// TikTok: videos, short links (`vm.` / `vt.tiktok.com`, `tiktok.com/t/...`), a person's videos
/// and collections. Public videos need no login.
///
/// Photo posts and live streams are not supported by the engine.
class TiktokHandler extends PlatformHandler {
  const TiktokHandler();

  @override
  String get id => 'tiktok';

  @override
  String get displayName => 'TikTok';

  @override
  bool get enabled => true;

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return h == 'tiktok.com' || h.endsWith('.tiktok.com');
  }

  /// `/@name/video/<id>` (the name may be empty: `/@/video/<id>`).
  static final _videoPath = RegExp(r'^/@([\w.\-]*)/video/(\d+)');

  /// The old mobile form `m.tiktok.com/v/<id>.html`.
  static final _oldMobile = RegExp(r'^/v/(\d+)(?:\.html)?/?$');

  static List<String> _segments(Uri u) => u.pathSegments.where((s) => s.isNotEmpty).toList();

  static bool _isShortHost(String host) => host == 'vm.tiktok.com' || host == 'vt.tiktok.com';

  /// The id of one video, or null when the link is not a single video.
  static String? videoId(Uri u) =>
      _videoPath.firstMatch(u.path)?.group(2) ?? _oldMobile.firstMatch(u.path)?.group(1);

  /// Removes tracking (`_t`, `_r`, `is_from_webapp`, `sender_device`, ...), so a video ends up as
  /// `https://www.tiktok.com/@name/video/<id>`. Short links keep their host: the engine follows them.
  @override
  Uri normalize(Uri uri) {
    final host = uri.host.toLowerCase();
    final video = _videoPath.firstMatch(uri.path);
    if (video != null) return Uri.https('www.tiktok.com', '/@${video.group(1)}/video/${video.group(2)}');
    final old = _oldMobile.firstMatch(uri.path);
    if (old != null) return Uri.https('www.tiktok.com', '/@/video/${old.group(1)}');
    if (_isShortHost(host)) return Uri.https(host, uri.path);
    return Uri.https('www.tiktok.com', uri.path);
  }

  /// A person's page (`/@name`) or one of their collections (`/@name/collection/<name>`).
  @override
  bool isPlaylist(Uri u) {
    if (!matches(u) || videoId(u) != null) return false;
    final seg = _segments(u);
    if (seg.isEmpty || !seg.first.startsWith('@')) return false;
    return seg.length == 1 || (seg.length >= 3 && seg[1] == 'collection');
  }

  @override
  List<String> get playlistInfoArgs => playlistPageArgs(1, kPlaylistLimit);

  @override
  bool get supportsPaging => true;

  @override
  List<String> playlistPageArgs(int start, int end) =>
      ['--flat-playlist', '--playlist-start', '$start', '--playlist-end', '$end'];

  /// The cover pictures come from TikTok's own servers.
  @override
  Map<String, String> get requestHeaders => const {'Referer': 'https://www.tiktok.com/'};
}
