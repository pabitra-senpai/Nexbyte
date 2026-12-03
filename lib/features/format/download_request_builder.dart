import '../../data/models/media_models.dart';
import '../../data/platforms/platform_handler.dart';

/// One place that turns "what the person chose" into a [DownloadRequest], used by both the
/// single-link screen and the playlist screen so they can never drift apart again
/// (site arguments, headers, User-Agent and captions are all added here).
DownloadRequest buildDownloadRequest({
  required MediaInfo info,
  required PlatformHandler? handler,
  required MediaKind kind,
  required String optionLabel,
  String? url,
  String? title,
  String? thumbnailUrl,
  int? height,
  String? audioFormat,
  String? audioQuality,
  List<String> imageUrls = const [],
  bool isThumbnail = false,
  List<String> subtitleLangs = const [],
  bool subtitlesOnly = false,
  String? batchId,
  String? batchTitle,
}) {
  return DownloadRequest(
    url: url ?? info.sourceUrl,
    title: title ?? info.title,
    platformId: info.platformId,
    platformName: info.platformName,
    kind: kind,
    optionLabel: optionLabel,
    thumbnailUrl: thumbnailUrl ?? info.thumbnailUrl,
    height: height,
    audioFormat: audioFormat,
    audioQuality: audioQuality,
    imageUrls: imageUrls,
    isThumbnail: isThumbnail,
    extraArgs: handler?.downloadArgs ?? const [],
    httpHeaders: handler?.requestHeaders ?? const {},
    userAgent: handler?.userAgent,
    subtitles: subtitleLangs.isNotEmpty,
    subtitleLangs: subtitleLangs,
    subtitlesOnly: subtitlesOnly,
    batchId: batchId,
    batchTitle: batchTitle,
  );
}

/// A single download over mobile data asks first from this size on.
const int kBigOnMobileBytes = 500 * 1024 * 1024;

/// A playlist over mobile data asks first from this many videos on. The total size of a
/// playlist is not known up front (a flat list carries no sizes), so the 500 MB rule of a
/// single download cannot work there: 200 videos would otherwise start on mobile data
/// without a word.
const int kPlaylistMobileConfirmCount = 20;

/// Rough room one playlist item needs, used only because the real size is not known.
/// Deliberately low: the aim is to catch "clearly not enough room", not to nag.
const int kPlaylistVideoEstimateBytes = 50 * 1024 * 1024;
const int kPlaylistAudioEstimateBytes = 8 * 1024 * 1024;

/// A playlist download of this many videos or more asks once how much is about to be added,
/// before that many tasks are queued (on top of the mobile-data and low-storage questions,
/// which replace it when they apply).
const int kPlaylistBulkConfirmCount = 20;

bool playlistNeedsBulkConfirm({required int count}) => count >= kPlaylistBulkConfirmCount;

/// A picture tile in the Format screen is at most this wide. On a phone that gives 3 across;
/// a wider screen gets more columns so the tiles keep about the same size.
const double kImageTileMaxExtent = 130;

/// How many tiles fit across [width] (the same rule the grid uses).
int imageGridColumns(double width, {double spacing = 8}) {
  final n = (width / (kImageTileMaxExtent + spacing)).ceil();
  return n < 1 ? 1 : n;
}

/// Ask before a playlist download over mobile data.
bool playlistNeedsMobileConfirm({required int count, required bool onWifi}) =>
    !onWifi && count >= kPlaylistMobileConfirmCount;

/// Rough size of a playlist download (null = nothing selected).
int? playlistEstimateBytes({required int count, required bool audio}) =>
    count <= 0 ? null : count * (audio ? kPlaylistAudioEstimateBytes : kPlaylistVideoEstimateBytes);

/// Same rule as a single download: the file needs room twice while it is made
/// (a temporary copy, then the saved file). Unknown free space never warns.
bool playlistLowSpace({required int? freeBytes, required int? estimateBytes}) =>
    freeBytes != null && estimateBytes != null && estimateBytes * 2 > freeBytes;

/// Which of [options] the default quality from Settings ("Best", "1080p", "720p"...) picks: the
/// first one that is not taller than it. "Best", an unknown value, or nothing small enough all give
/// the first option. One rule for a single video and for a playlist.
int defaultQualityIndex(List<FormatOption> options, String quality) {
  if (quality == 'Best') return 0;
  final target = int.tryParse(quality.replaceAll('p', ''));
  if (target == null) return 0;
  final i = options.indexWhere((o) => o.height != null && o.height! <= target);
  return i < 0 ? 0 : i;
}
