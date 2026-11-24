import '../engine/engine_channel.dart';
import '../engine/info_parser.dart';
import '../models/media_models.dart';

/// One supported website. To add a new site:
///   1. create `<site>_handler.dart` extending this class,
///   2. add it to the list in `platform_registry.dart`,
///   3. set `enabled => true`.
/// No UI changes are needed.
abstract class PlatformHandler {
  const PlatformHandler();

  String get id; // 'youtube'
  String get displayName; // 'YouTube'

  /// false = shown as "Soon" on the Home screen.
  bool get enabled;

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
    return parseMediaInfo(
      json,
      sourceUrl: uri.toString(),
      platformId: id,
      platformName: displayName,
      entryUrl: entryUrl,
      entryThumb: entryThumb,
    );
  }

  /// True when this link points at a list of videos (playlist, channel, search).
  bool isPlaylist(Uri uri) => false;

  /// Extra yt-dlp arguments used when reading the metadata of a list.
  List<String> get playlistInfoArgs => infoArgs;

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
