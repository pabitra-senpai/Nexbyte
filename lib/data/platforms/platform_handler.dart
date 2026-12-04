import '../engine/engine_channel.dart';
import '../engine/info_parser.dart';
import '../models/media_models.dart';

/// One website with its own handling. To add a new site:
///   1. create `<site>_handler.dart` extending this class,
///   2. add it to the list in `platform_registry.dart` (before the generic fallback),
///   3. set `enabled => true`.
/// No UI changes are needed. Sites without a handler are still tried through
/// `generic_handler.dart`; a handler is only needed for site-specific fixes.
abstract class PlatformHandler {
  const PlatformHandler();

  String get id; // 'youtube'
  String get displayName; // 'YouTube'

  /// false = shown as "Soon" on the Home screen.
  bool get enabled;

  /// true = the catch-all fallback for any other site (see `generic_handler.dart`).
  /// It is never listed on the Home screen.
  bool get isGeneric => false;

  /// The site name stored with a download (file name, library, notifications).
  String platformNameFor(Uri uri) => displayName;

  /// true = the site only has audio (SoundCloud): the Format screen shows no Video tab.
  bool get audioOnly => false;

  /// Does this link belong to the site?
  bool matches(Uri uri);

  /// Cleans the link (removes tracking parameters, converts short links).
  Uri normalize(Uri uri) => uri;

  /// Extra yt-dlp arguments used when reading metadata.
  List<String> get infoArgs => const [];

  /// Extra yt-dlp arguments used when downloading.
  List<String> get downloadArgs => const [];

  /// HTTP headers for downloads done directly by the app (images), such as a Referer.
  /// yt-dlp gets its own copy through [downloadArgs].
  Map<String, String> get requestHeaders => const {};

  /// User-Agent for those direct downloads. null = the app's default.
  String? get userAgent => null;

  Future<MediaInfo> fetchInfo(Uri uri, EngineChannel engine) async {
    final list = isPlaylist(uri);
    final json = await engine.getInfo(
      uri.toString(),
      list ? playlistInfoArgs : infoArgs,
      timeout: Duration(seconds: list ? 90 : 45),
    );
    final parsed = parseMediaInfo(
      json,
      sourceUrl: uri.toString(),
      platformId: id,
      platformName: platformNameFor(uri),
      entryUrl: entryUrl,
      entryThumb: entryThumb,
    );
    final info = audioOnly ? parsed.withAudioOnly() : parsed;
    if (!list || !info.isPlaylist || !supportsPaging) return info;
    // A full first page means the list may go on: "Load more" reads the next page.
    final raw = (json['entries'] as List?)?.length ?? 0;
    final count = json['playlist_count'];
    final total = count is int && count > 0 ? count : null;
    // A site can report more videos than the flat page holds (private/deleted entries).
    // Trust that count when it exists; otherwise fall back to a full page as before.
    return info.withPaging(hasMore: total != null ? raw < total : raw >= kPlaylistLimit, total: total);
  }

  /// Reads one more page of a list, starting at the 1-based position [start]
  /// ("Load more"). Only sites with [supportsPaging] can do this.
  Future<PlaylistPage> fetchPlaylistPage(Uri uri, EngineChannel engine, {required int start}) async {
    final json = await engine.getInfo(
      uri.toString(),
      playlistPageArgs(start, start + kPlaylistLimit - 1),
      timeout: const Duration(seconds: 90),
    );
    final info = parseMediaInfo(
      json,
      sourceUrl: uri.toString(),
      platformId: id,
      platformName: platformNameFor(uri),
      entryUrl: entryUrl,
      entryThumb: entryThumb,
    );
    final raw = (json['entries'] as List?)?.length ?? 0;
    return PlaylistPage(info.playlist, hasMore: raw >= kPlaylistLimit);
  }

  /// True when this link points at a list of videos (playlist, channel, search).
  bool isPlaylist(Uri uri) => false;

  /// Extra yt-dlp arguments used when reading the metadata of a list.
  List<String> get playlistInfoArgs => infoArgs;

  /// true = a list can be read page by page ([playlistPageArgs]), so "Load more" works.
  bool get supportsPaging => false;

  /// yt-dlp arguments that read videos [start] to [end] (1-based, inclusive) of a list.
  List<String> playlistPageArgs(int start, int end) => playlistInfoArgs;

  /// Watch URL for one entry of a list. A flat list often only carries an id.
  String? entryUrl(Map<String, dynamic> e) {
    final w = e['webpage_url'];
    if (w is String && w.startsWith('http')) return w;
    final u = e['url'];
    if (u is String && u.startsWith('http')) return u;
    return null;
  }

  /// Thumbnail for one entry, used only when the extractor gave none at all.
  String? entryThumb(Map<String, dynamic> e) => null;
}
