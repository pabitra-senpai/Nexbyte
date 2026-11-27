import 'platform_handler.dart';
import '../models/media_models.dart';

/// Twitch: past broadcasts (videos), clips (`clips.twitch.tv`), collections and a channel's
/// videos or clips. Live streams are not supported yet and show a clear message.
class TwitchHandler extends PlatformHandler {
  const TwitchHandler();

  @override
  String get id => 'twitch';

  @override
  String get displayName => 'Twitch';

  @override
  bool get enabled => true;

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return h == 'twitch.tv' || h.endsWith('.twitch.tv');
  }

  static final _digits = RegExp(r'^\d+$');

  static List<String> _segments(Uri u) => u.pathSegments.where((s) => s.isNotEmpty).toList();

  /// Removes tracking and the time stamp (`?t=1h2m`), moves `m.` / `go.` links to `www.`, and turns
  /// player and embed links into normal ones: `player.twitch.tv/?video=v123` becomes
  /// `https://www.twitch.tv/videos/123`, `clips.twitch.tv/embed?clip=<slug>` becomes
  /// `https://clips.twitch.tv/<slug>`.
  @override
  Uri normalize(Uri uri) {
    final host = uri.host.toLowerCase();
    if (host == 'player.twitch.tv') {
      final video = (uri.queryParameters['video'] ?? '').replaceFirst(RegExp(r'^v'), '');
      if (_digits.hasMatch(video)) return Uri.https('www.twitch.tv', '/videos/$video');
      final channel = uri.queryParameters['channel'];
      if (channel != null && channel.isNotEmpty) return Uri.https('www.twitch.tv', '/$channel');
      return Uri.https(host, uri.path);
    }
    if (host == 'clips.twitch.tv') {
      final clip = uri.queryParameters['clip'];
      if (uri.path.startsWith('/embed') && clip != null && clip.isNotEmpty) return Uri.https(host, '/$clip');
      return Uri.https(host, uri.path);
    }
    return Uri.https('www.twitch.tv', uri.path);
  }

  /// A collection, or the videos / clips page of a channel. A channel's main page is its live
  /// stream, so it is not a list.
  @override
  bool isPlaylist(Uri u) {
    if (!matches(u)) return false;
    final host = u.host.toLowerCase();
    if (host == 'clips.twitch.tv' || host == 'player.twitch.tv') return false;
    final seg = _segments(u);
    if (seg.isEmpty) return false;
    final first = seg.first.toLowerCase();
    if (first == 'collections') return seg.length >= 2;
    if (const {'videos', 'directory', 'settings', 'downloads'}.contains(first)) return false;
    // twitch.tv/<channel>/videos and twitch.tv/<channel>/clips
    return seg.length >= 2 && (seg[1].toLowerCase() == 'videos' || seg[1].toLowerCase() == 'clips');
  }

  @override
  List<String> get playlistInfoArgs => playlistPageArgs(1, kPlaylistLimit);

  @override
  bool get supportsPaging => true;

  @override
  List<String> playlistPageArgs(int start, int end) =>
      ['--flat-playlist', '--playlist-start', '$start', '--playlist-end', '$end'];
}
