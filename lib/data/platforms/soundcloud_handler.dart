import '../engine/engine_channel.dart';
import '../engine/engine_errors.dart';
import '../models/media_models.dart';
import 'platform_handler.dart';
import 'redirect_resolver.dart';

/// SoundCloud: tracks, private-link tracks (`/<user>/<track>/s-...`), playlists ("sets"),
/// a person's tracks and the `on.soundcloud.com` short links of the app's Share button.
///
/// SoundCloud has audio only, so the Format screen shows no Video tab.
class SoundcloudHandler extends PlatformHandler {
  const SoundcloudHandler();

  @override
  String get id => 'soundcloud';

  @override
  String get displayName => 'SoundCloud';

  @override
  bool get enabled => true;

  @override
  bool get audioOnly => true;

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return h == 'snd.sc' || h == 'soundcloud.com' || h.endsWith('.soundcloud.com');
  }

  static bool _isShort(Uri u) {
    final h = u.host.toLowerCase();
    return h == 'on.soundcloud.com' || h == 'snd.sc';
  }

  static List<String> _segments(Uri u) => u.pathSegments.where((s) => s.isNotEmpty).toList();

  /// Pages of a person or a set, as the second part of the link: `soundcloud.com/<user>/<this>`.
  static const _listPages = {'sets', 'tracks', 'albums', 'likes', 'reposts', 'popular-tracks'};

  /// Removes tracking (`si`, `utm_*`, `in`) and moves a `?secret_token=` of a private track into
  /// the path, so every link ends up as `https://soundcloud.com/<user>/<track>[/<secret>]`.
  /// Short links keep their host: they are resolved in [fetchInfo].
  @override
  Uri normalize(Uri uri) {
    final seg = _segments(uri);
    final host = uri.host.toLowerCase();
    // Short links and api.soundcloud.com/tracks/<id> keep their host.
    if (_isShort(uri) || host.startsWith('api')) return Uri.https(host, uri.path);
    var path = seg.join('/');
    final secret = uri.queryParameters['secret_token'];
    if (secret != null && secret.isNotEmpty && seg.length == 2 && !_listPages.contains(seg[1])) {
      path = '$path/$secret';
    }
    return Uri.https('soundcloud.com', path.isEmpty ? '' : '/$path');
  }

  /// A person's page (all tracks) or a set: yt-dlp returns a list of tracks.
  @override
  bool isPlaylist(Uri u) {
    if (!matches(u) || _isShort(u)) return false;
    final seg = _segments(u);
    if (seg.isEmpty) return false;
    if (seg.length == 1) return !const {'discover', 'stream', 'you', 'search', 'charts', 'upload', 'pages'}.contains(seg.first);
    return _listPages.contains(seg[1]);
  }

  @override
  List<String> get playlistInfoArgs => playlistPageArgs(1, kPlaylistLimit);

  @override
  bool get supportsPaging => true;

  @override
  List<String> playlistPageArgs(int start, int end) =>
      ['--flat-playlist', '--playlist-start', '$start', '--playlist-end', '$end'];

  // ------------------------------------------------------------------ short links

  /// Follows a short link to the real track link. null = could not resolve.
  /// A static field so tests can replace it (no network in tests).
  static Future<Uri?> Function(Uri) resolver = _resolveShort;

  static Future<Uri?> _resolveShort(Uri u) => followRedirects(
        u,
        isDone: (next) => next.host.toLowerCase().endsWith('soundcloud.com') && !_isShort(next),
      );

  @override
  Future<MediaInfo> fetchInfo(Uri uri, EngineChannel engine) async {
    var target = uri;
    if (_isShort(uri)) {
      try {
        final r = await resolver(uri);
        if (r != null && matches(r) && !_isShort(r)) target = normalize(r);
      } catch (_) {
        target = uri; // fall back to the short link itself
      }
    }
    try {
      return await super.fetchInfo(target, engine);
    } on EngineException catch (e) {
      // The resolved link failed: the short link is the last resort.
      if (target == uri || e.code == ErrorCode.network || e.code == ErrorCode.timeout) rethrow;
      return await super.fetchInfo(uri, engine);
    }
  }
}
