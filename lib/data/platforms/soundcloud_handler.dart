import '../engine/engine_channel.dart';
import '../engine/engine_errors.dart';
import '../engine/info_parser.dart';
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
    MediaInfo info;
    try {
      info = await super.fetchInfo(target, engine);
    } on EngineException catch (e) {
      // The resolved link failed: the short link is the last resort.
      if (target == uri || e.code == ErrorCode.network || e.code == ErrorCode.timeout) rethrow;
      info = await super.fetchInfo(uri, engine);
    }
    if (!info.isPlaylist) return info;
    // The flat list of a set only has track ids: fill in the titles and covers.
    return info.withPlaylist(await _fillDetails(info.playlist, engine));
  }

  @override
  Future<PlaylistPage> fetchPlaylistPage(Uri uri, EngineChannel engine, {required int start}) async {
    final page = await super.fetchPlaylistPage(uri, engine, start: start);
    return PlaylistPage(await _fillDetails(page.entries, engine), hasMore: page.hasMore);
  }

  // ------------------------------------------------------------------ track details

  /// How many tracks are read at the same time.
  static const _detailWorkers = 4;

  /// After this long no new track is started; the rest keep the title "Untitled".
  /// A static field so tests can shorten it.
  static Duration detailBudget = const Duration(seconds: 70);

  /// Reads one track without its audio streams (only the title, cover and length are needed).
  static const _detailArgs = [
    '--no-playlist',
    '--ignore-no-formats-error',
    '--extractor-args',
    'soundcloud:formats=http_mp3',
  ];

  /// yt-dlp's flat list of a SoundCloud set carries no title or cover for most tracks.
  /// Reads those tracks one by one (a few at a time) and fills them in. A track that cannot
  /// be read keeps its entry as it was.
  static Future<List<PlaylistEntry>> _fillDetails(List<PlaylistEntry> list, EngineChannel engine) async {
    final todo = [
      for (var i = 0; i < list.length; i++)
        if (list[i].title == 'Untitled') i,
    ];
    if (todo.isEmpty) return list;
    final out = [...list];
    final clock = Stopwatch()..start();
    var next = 0;
    Future<void> worker() async {
      while (next < todo.length && clock.elapsed < detailBudget) {
        final i = todo[next++];
        try {
          final j = await engine.getInfo(out[i].url, _detailArgs, timeout: const Duration(seconds: 25));
          final title = (j['title'] as String?)?.trim();
          final length = j['duration'];
          out[i] = PlaylistEntry(
            title: (title == null || title.isEmpty) ? out[i].title : title,
            url: out[i].url,
            thumbnailUrl: thumbnailAsset(j)?.original ?? out[i].thumbnailUrl,
            duration: length is num ? Duration(seconds: length.toInt()) : out[i].duration,
          );
        } catch (_) {
          // Keep the track as it is.
        }
      }
    }

    await Future.wait([for (var k = 0; k < _detailWorkers; k++) worker()]);
    return out;
  }
}
