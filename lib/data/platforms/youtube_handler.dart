import '../models/media_models.dart';
import 'platform_handler.dart';

class YoutubeHandler extends PlatformHandler {
  const YoutubeHandler();

  @override
  String get id => 'youtube';

  @override
  String get displayName => 'YouTube';

  @override
  bool get enabled => true;

  @override
  List<String> get infoArgs => const ['--no-playlist'];

  @override
  List<String> get downloadArgs => const ['--no-playlist'];

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return h == 'youtu.be' ||
        h == 'youtube.com' ||
        h.endsWith('.youtube.com') ||
        h == 'youtube-nocookie.com' ||
        h.endsWith('.youtube-nocookie.com');
  }

  /// A pure playlist, channel, search or "@user" link: yt-dlp returns a list of videos.
  /// A link that also carries a video id is NOT a list (`--no-playlist` handles it).
  @override
  bool isPlaylist(Uri u) {
    final h = u.host.toLowerCase();
    if (h != 'youtube.com' && !h.endsWith('.youtube.com')) return false;
    final seg = u.pathSegments.where((s) => s.isNotEmpty).toList();
    if (seg.isNotEmpty) {
      final first = seg.first;
      if (first == 'playlist' || first.startsWith('@')) return true;
      if (const {'channel', 'c', 'user', 'results'}.contains(first)) return true;
    }
    if (videoId(u) != null) return false;
    return u.queryParameters.containsKey('list');
  }

  /// Flat listing: only ids and titles, and only one page ([kPlaylistLimit] videos) at a time.
  /// A channel with thousands of videos used to run until the time limit;
  /// "Load more" reads the next page with [playlistPageArgs].
  @override
  List<String> get playlistInfoArgs => playlistPageArgs(1, kPlaylistLimit);

  @override
  bool get supportsPaging => true;

  @override
  List<String> playlistPageArgs(int start, int end) =>
      ['--flat-playlist', '--playlist-start', '$start', '--playlist-end', '$end'];

  @override
  String? entryUrl(Map<String, dynamic> e) {
    final direct = super.entryUrl(e);
    if (direct != null) return direct;
    final id = (e['id'] ?? '').toString();
    return id.isEmpty || id == 'NA' ? null : 'https://www.youtube.com/watch?v=$id';
  }

  @override
  String? entryThumb(Map<String, dynamic> e) {
    final id = (e['id'] ?? '').toString();
    return id.isEmpty || id == 'NA' ? null : 'https://i.ytimg.com/vi/$id/hqdefault.jpg';
  }

  /// Extracts the video id from watch / shorts / live / embed / youtu.be links.
  static String? videoId(Uri u) {
    final host = u.host.toLowerCase();
    final seg = u.pathSegments.where((s) => s.isNotEmpty).toList();
    if (host == 'youtu.be') return seg.isNotEmpty ? seg.first : null;
    if (seg.length > 1 && const {'shorts', 'live', 'embed', 'v'}.contains(seg.first)) return seg[1];
    return u.queryParameters['v'];
  }

  @override
  Uri normalize(Uri uri) {
    final id = videoId(uri);
    if (id == null || id.isEmpty) return uri;
    return Uri.https('www.youtube.com', '/watch', {'v': id});
  }
}
