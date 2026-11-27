import 'platform_handler.dart';
import '../models/media_models.dart';

/// Dailymotion: videos, dai.ly short links, embed links and playlists. No login needed.
class DailymotionHandler extends PlatformHandler {
  const DailymotionHandler();

  @override
  String get id => 'dailymotion';

  @override
  String get displayName => 'Dailymotion';

  @override
  bool get enabled => true;

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return h == 'dai.ly' || h == 'dailymotion.com' || h.endsWith('.dailymotion.com');
  }

  /// Video ids are lowercase letters and digits ("x8k5ayd"). Old links continue with
  /// `_<title>` after the id.
  static final _idRe = RegExp(r'^([a-z0-9]+)(?:_.*)?$', caseSensitive: false);

  static List<String> _segments(Uri u) => u.pathSegments.where((s) => s.isNotEmpty).toList();

  /// The video id of a link, or null.
  /// Understands `dailymotion.com/video/<id>`, `/embed/video/<id>`, `dai.ly/<id>` and
  /// player links with `?video=<id>`.
  static String? videoId(Uri u) {
    final host = u.host.toLowerCase();
    final seg = _segments(u);
    if (host == 'dai.ly') return seg.isEmpty ? null : _idRe.firstMatch(seg.first)?.group(1)?.toLowerCase();
    final fromQuery = u.queryParameters['video'];
    if (fromQuery != null && fromQuery.isNotEmpty) return _idRe.firstMatch(fromQuery)?.group(1)?.toLowerCase();
    for (var i = 0; i < seg.length - 1; i++) {
      if (seg[i].toLowerCase() == 'video') return _idRe.firstMatch(seg[i + 1])?.group(1)?.toLowerCase();
    }
    return null;
  }

  /// Every video ends up as `https://www.dailymotion.com/video/<id>`. Other links
  /// (playlists, channels) only lose their query.
  @override
  Uri normalize(Uri uri) {
    final id = videoId(uri);
    if (id != null) return Uri.https('www.dailymotion.com', '/video/$id');
    return Uri.https(uri.host.toLowerCase(), uri.path);
  }

  /// A playlist, or a person's page: yt-dlp returns a list of videos.
  @override
  bool isPlaylist(Uri u) {
    if (!matches(u) || u.host.toLowerCase() == 'dai.ly' || videoId(u) != null) return false;
    final seg = _segments(u);
    if (seg.isEmpty) return false;
    if (seg.first.toLowerCase() == 'playlist') return seg.length >= 2;
    // dailymotion.com/<name>: the videos of that person
    return seg.length == 1 && !const {'search', 'videos', 'embed', 'player', 'legal', 'login'}.contains(seg.first.toLowerCase());
  }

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
    return id.isEmpty || id == 'NA' ? null : 'https://www.dailymotion.com/video/$id';
  }
}
