enum MediaKind { video, audio, image }

enum DownloadStatus { queued, downloading, paused, completed, failed }

/// Videos read per request from one playlist, channel or search link (one "page").
/// The Format screen's "Load more" reads the next page of this size.
const int kPlaylistLimit = 200;

enum ImageQuality { original, hd, standard }

/// One selectable row on the Format screen.
class FormatOption {
  const FormatOption(
    this.label, {
    this.tag,
    this.height,
    this.audioFormat,
    this.audioQuality,
    this.imageQuality,
    this.sizeBytes,
  });

  final String label;
  final String? tag;
  final int? height; // video
  final String? audioFormat; // 'mp3' | 'm4a'
  final String? audioQuality; // '192K'
  final ImageQuality? imageQuality; // image

  /// Approximate download size (video stream + audio stream), when the site reports it.
  final int? sizeBytes;
}

/// One video inside a playlist, channel or search list.
class PlaylistEntry {
  const PlaylistEntry({required this.title, required this.url, this.thumbnailUrl, this.duration});

  final String title;
  final String url;
  final String? thumbnailUrl;
  final Duration? duration;
}

/// One extra page of a playlist, channel or search list ("Load more").
class PlaylistPage {
  const PlaylistPage(this.entries, {required this.hasMore});

  final List<PlaylistEntry> entries;

  /// True when the site probably has more videos after this page.
  final bool hasMore;
}

/// The videos of [page] that are not in [existing] yet (same link = same video).
List<PlaylistEntry> newPlaylistEntries(List<PlaylistEntry> existing, List<PlaylistEntry> page) {
  final seen = {for (final e in existing) e.url};
  final out = <PlaylistEntry>[];
  for (final e in page) {
    if (seen.add(e.url)) out.add(e);
  }
  return out;
}

class ImageAsset {
  const ImageAsset({required this.original, this.hd, this.standard});

  final String original;
  final String? hd;
  final String? standard;

  String urlFor(ImageQuality q) => switch (q) {
        ImageQuality.original => original,
        ImageQuality.hd => hd ?? original,
        ImageQuality.standard => standard ?? hd ?? original,
      };

  /// Used for the preview. Prefers the HD one: YouTube's 4:3 "standard" thumbnail has black bars baked in.
  String get preview => hd ?? standard ?? original;
}

/// One subtitle language a link offers.
class SubtitleLang {
  const SubtitleLang(this.code, this.name, {this.auto = false});

  /// The key yt-dlp uses: "en", "bn", "pt-BR", "en-orig" (machine captions in the spoken language).
  final String code;
  final String name;

  /// Made by speech recognition, not written by people.
  final bool auto;

  /// The language without region or "-orig": "pt-BR" -> "pt".
  String get base => code.split('-').first.toLowerCase();

  String get label => auto ? '$name (auto)' : name;
}

/// Everything the Format screen needs to know about a link.
class MediaInfo {
  const MediaInfo({
    required this.id,
    required this.sourceUrl,
    required this.platformId,
    required this.platformName,
    required this.title,
    required this.author,
    this.duration,
    this.thumbnailUrl,
    this.videoHeights = const [],
    this.images = const [],
    this.playlist = const [],
    this.videoSizes = const {},
    this.hasSubtitles = false,
    this.subtitleLangs = const [],
    this.hasMore = false,
    this.playlistTotal,
    this.audioOnly = false,
    this.audioBytes,
  });

  final String id;
  final String sourceUrl;
  final String platformId;
  final String platformName;
  final String title;
  final String author;
  final Duration? duration;
  final String? thumbnailUrl;
  final List<int> videoHeights; // sorted, highest first
  final List<ImageAsset> images;

  /// Videos of a playlist, channel or search list. Empty for a single video.
  final List<PlaylistEntry> playlist;

  /// Approximate download size per height (video + audio stream), when the site reports it.
  final Map<int, int> videoSizes;

  /// True when captions are available for this link.
  final bool hasSubtitles;

  /// The languages to choose from (written subtitles first, then machine captions).
  final List<SubtitleLang> subtitleLangs;

  /// Playlist, channel or search list: more videos can be read after the first page.
  final bool hasMore;

  /// How many videos the whole list has, when the site says so.
  final int? playlistTotal;

  /// The site only has audio (SoundCloud): the Format screen shows Audio (and the cover), no Video.
  final bool audioOnly;

  /// Size of the best audio stream, when the site reports it (or it can be worked out).
  final int? audioBytes;

  /// The same details, with the paging facts of a list filled in.
  MediaInfo withPaging({required bool hasMore, int? total}) => MediaInfo(
        id: id,
        sourceUrl: sourceUrl,
        platformId: platformId,
        platformName: platformName,
        title: title,
        author: author,
        duration: duration,
        thumbnailUrl: thumbnailUrl,
        videoHeights: videoHeights,
        images: images,
        playlist: playlist,
        videoSizes: videoSizes,
        hasSubtitles: hasSubtitles,
        subtitleLangs: subtitleLangs,
        hasMore: hasMore,
        playlistTotal: total,
        audioOnly: audioOnly,
        audioBytes: audioBytes,
      );

  /// The same details with a new list of videos (e.g. after missing titles were filled in).
  /// A list without a cover of its own takes the cover of its first video that has one.
  MediaInfo withPlaylist(List<PlaylistEntry> entries) => MediaInfo(
        id: id,
        sourceUrl: sourceUrl,
        platformId: platformId,
        platformName: platformName,
        title: title,
        author: author,
        duration: duration,
        thumbnailUrl: thumbnailUrl ??
            [for (final e in entries) if (e.thumbnailUrl != null) e.thumbnailUrl].firstOrNull,
        videoHeights: videoHeights,
        images: images,
        playlist: entries,
        videoSizes: videoSizes,
        hasSubtitles: hasSubtitles,
        subtitleLangs: subtitleLangs,
        hasMore: hasMore,
        playlistTotal: playlistTotal,
        audioOnly: audioOnly,
        audioBytes: audioBytes,
      );

  /// The same details for a site that only has audio: no Video tab.
  MediaInfo withAudioOnly() => MediaInfo(
        id: id,
        sourceUrl: sourceUrl,
        platformId: platformId,
        platformName: platformName,
        title: title,
        author: author,
        duration: duration,
        thumbnailUrl: thumbnailUrl,
        videoHeights: videoHeights,
        images: images,
        playlist: playlist,
        videoSizes: videoSizes,
        hasSubtitles: hasSubtitles,
        subtitleLangs: subtitleLangs,
        hasMore: hasMore,
        playlistTotal: playlistTotal,
        audioOnly: true,
        audioBytes: audioBytes,
      );

  bool get hasVideo => videoHeights.isNotEmpty || duration != null;

  bool get isPlaylist => playlist.isNotEmpty;

  /// Tabs to show on the Format screen.
  List<MediaKind> get kinds => isPlaylist
      ? const <MediaKind>[]
      : [
          if (hasVideo && !audioOnly) MediaKind.video,
          // An audio-only site may not report a duration: its audio formats are still playable.
          if (hasVideo || audioOnly || audioBytes != null) MediaKind.audio,
          if (images.isNotEmpty) MediaKind.image,
        ];

  int? _mp3Bytes(int kbps) {
    final seconds = duration?.inSeconds ?? 0;
    return seconds <= 0 ? null : seconds * kbps * 1000 ~/ 8;
  }

  List<FormatOption> optionsFor(MediaKind kind) => switch (kind) {
        MediaKind.video => videoHeights.isEmpty
            ? const [FormatOption('Best available · MP4', tag: 'Best')]
            : [
                for (var i = 0; i < videoHeights.length; i++)
                  FormatOption(
                    '${videoHeights[i]}p · MP4',
                    tag: i == 0 ? 'Best' : null,
                    height: videoHeights[i],
                    sizeBytes: videoSizes[videoHeights[i]],
                  ),
              ],
        MediaKind.audio => [
            // M4A keeps the site's own audio; MP3 has a fixed bitrate, so its size is bitrate x length.
            FormatOption('M4A', tag: 'Best', audioFormat: 'm4a', sizeBytes: audioBytes ?? _mp3Bytes(128)),
            FormatOption('MP3 · 192 kbps', audioFormat: 'mp3', audioQuality: '192K', sizeBytes: _mp3Bytes(192)),
            FormatOption('MP3 · 128 kbps', audioFormat: 'mp3', audioQuality: '128K', sizeBytes: _mp3Bytes(128)),
          ],
        MediaKind.image => images.length > 1
            ? const [FormatOption('Original · JPG', tag: 'Best', imageQuality: ImageQuality.original)]
            : const [
                FormatOption('Original · JPG', tag: 'Best', imageQuality: ImageQuality.original),
                FormatOption('Thumbnail · HD', imageQuality: ImageQuality.hd),
                FormatOption('Thumbnail · Standard', imageQuality: ImageQuality.standard),
              ],
      };
}

/// What the user asked to download. Stored with the task so it can be retried.
class DownloadRequest {
  const DownloadRequest({
    required this.url,
    required this.title,
    required this.platformId,
    required this.platformName,
    required this.kind,
    required this.optionLabel,
    this.thumbnailUrl,
    this.height,
    this.audioFormat,
    this.audioQuality,
    this.imageUrls = const [],
    this.isThumbnail = false,
    this.extraArgs = const [],
    this.subtitles = false,
    this.subtitleLangs = const [],
    this.subtitlesOnly = false,
    this.httpHeaders = const {},
    this.userAgent,
    this.batchId,
    this.batchTitle,
  });

  final String url;
  final String title;
  final String platformId;
  final String platformName;
  final MediaKind kind;
  final String optionLabel;
  final String? thumbnailUrl;
  final int? height;
  final String? audioFormat;
  final String? audioQuality;
  final List<String> imageUrls;
  final bool isThumbnail;
  final List<String> extraArgs;

  /// Also download and embed the captions (video only).
  final bool subtitles;

  /// yt-dlp language codes to fetch. Empty means the old default (English and Bengali).
  final List<String> subtitleLangs;

  /// Save only the caption file (.srt) of [subtitleLangs], no video.
  final bool subtitlesOnly;

  /// Headers and User-Agent for images the app downloads itself (yt-dlp uses [extraArgs]).
  final Map<String, String> httpHeaders;
  final String? userAgent;

  /// Videos added together from one playlist / channel share a [batchId]
  /// (the Downloads screen shows one progress summary for them). null = a single download.
  final String? batchId;
  final String? batchTitle;

  Map<String, dynamic> toJson() => {
        'url': url,
        'title': title,
        'platformId': platformId,
        'platformName': platformName,
        'kind': kind.name,
        'optionLabel': optionLabel,
        'thumbnailUrl': thumbnailUrl,
        'height': height,
        'audioFormat': audioFormat,
        'audioQuality': audioQuality,
        'imageUrls': imageUrls,
        'isThumbnail': isThumbnail,
        'extraArgs': extraArgs,
        'subtitles': subtitles,
        'subtitleLangs': subtitleLangs,
        'subtitlesOnly': subtitlesOnly,
        'httpHeaders': httpHeaders,
        'userAgent': userAgent,
        'batchId': batchId,
        'batchTitle': batchTitle,
      };

  factory DownloadRequest.fromJson(Map<String, dynamic> j) => DownloadRequest(
        url: j['url'] as String,
        title: j['title'] as String,
        platformId: j['platformId'] as String,
        platformName: j['platformName'] as String,
        kind: MediaKind.values.byName(j['kind'] as String),
        optionLabel: j['optionLabel'] as String,
        thumbnailUrl: j['thumbnailUrl'] as String?,
        height: j['height'] as int?,
        audioFormat: j['audioFormat'] as String?,
        audioQuality: j['audioQuality'] as String?,
        imageUrls: List<String>.from(j['imageUrls'] as List? ?? const []),
        isThumbnail: j['isThumbnail'] as bool? ?? false,
        extraArgs: List<String>.from(j['extraArgs'] as List? ?? const []),
        subtitles: j['subtitles'] as bool? ?? false,
        subtitleLangs: List<String>.from(j['subtitleLangs'] as List? ?? const []),
        subtitlesOnly: j['subtitlesOnly'] as bool? ?? false,
        httpHeaders: {
          for (final e in ((j['httpHeaders'] as Map?) ?? const {}).entries) e.key.toString(): e.value.toString(),
        },
        userAgent: j['userAgent'] as String?,
        batchId: j['batchId'] as String?,
        batchTitle: j['batchTitle'] as String?,
      );
}

class DownloadTask {
  const DownloadTask({
    required this.id,
    required this.request,
    required this.status,
    this.progress = 0,
    this.speed,
    this.etaSeconds,
    this.message,
    this.error,
    this.outputUri,
    this.outputMime,
  });

  final String id;
  final DownloadRequest request;
  final DownloadStatus status;
  final double progress;
  final String? speed;

  /// Seconds left, when the engine reports one. `-1` means "unknown".
  final int? etaSeconds;

  final String? message;
  final String? error;
  final String? outputUri;
  final String? outputMime;

  String get title => request.title;
  MediaKind get kind => request.kind;
  String get formatLabel => request.optionLabel;

  /// A fresh queued copy for retry / resume / undo: progress, speed, time left, message, error
  /// and the saved-file link are all cleared, so nothing from the previous run is shown.
  DownloadTask requeued() => DownloadTask(id: id, request: request, status: DownloadStatus.queued);

  /// With [clearInfo], speed, etaSeconds, message and error take exactly the values passed
  /// (null when omitted) instead of keeping the old ones. Without it, a null keeps the old value.
  /// For a full reset before a new run use [requeued].
  DownloadTask copyWith({
    DownloadStatus? status,
    double? progress,
    String? speed,
    int? etaSeconds,
    String? message,
    String? error,
    String? outputUri,
    String? outputMime,
    bool clearInfo = false,
  }) =>
      DownloadTask(
        id: id,
        request: request,
        status: status ?? this.status,
        progress: progress ?? this.progress,
        speed: clearInfo ? speed : (speed ?? this.speed),
        etaSeconds: clearInfo ? etaSeconds : (etaSeconds ?? this.etaSeconds),
        message: clearInfo ? message : (message ?? this.message),
        error: clearInfo ? error : (error ?? this.error),
        outputUri: outputUri ?? this.outputUri,
        outputMime: outputMime ?? this.outputMime,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'request': request.toJson(),
        'status': status.name,
        'progress': progress,
        'error': error,
        'outputUri': outputUri,
        'outputMime': outputMime,
      };

  factory DownloadTask.fromJson(Map<String, dynamic> j) => DownloadTask(
        id: j['id'] as String,
        request: DownloadRequest.fromJson(Map<String, dynamic>.from(j['request'] as Map)),
        status: DownloadStatus.values.byName(j['status'] as String),
        progress: (j['progress'] as num?)?.toDouble() ?? 0,
        error: j['error'] as String?,
        outputUri: j['outputUri'] as String?,
        outputMime: j['outputMime'] as String?,
      );
}

/// Progress of one playlist / channel download (all videos added together).
class BatchSummary {
  const BatchSummary({
    required this.id,
    required this.title,
    required this.total,
    required this.completed,
    required this.failed,
    required this.downloading,
    required this.paused,
    required this.queued,
    required this.progress,
    required this.failedIds,
    required this.downloadingIds,
    required this.queuedIds,
    required this.pausedIds,
  });

  final String id;
  final String title;
  final int total;
  final int completed;
  final int failed;
  final int downloading;
  final int paused;
  final int queued;

  /// 0.0 - 1.0 over all videos of the batch (a finished video counts as 1).
  final double progress;

  /// Ids of the failed tasks, so "Retry failed" can re-queue exactly these.
  final List<String> failedIds;

  /// Ids per state, so Pause all / Resume all / Cancel all act on this playlist only.
  final List<String> downloadingIds;
  final List<String> queuedIds;
  final List<String> pausedIds;

  bool get isFinished => completed == total;

  /// Running or waiting: what "Pause all" stops.
  bool get hasActive => downloading + queued > 0;

  /// What "Cancel all" removes: running, waiting and paused downloads. Finished
  /// downloads (and their files) and failed ones are never touched.
  List<String> get cancelableIds => [...downloadingIds, ...queuedIds, ...pausedIds];

  /// One entry per batch that still has two or more videos in [tasks], newest first.
  static List<BatchSummary> from(List<DownloadTask> tasks) {
    final groups = <String, List<DownloadTask>>{};
    for (final t in tasks) {
      final id = t.request.batchId;
      if (id == null || id.isEmpty) continue;
      (groups[id] ??= <DownloadTask>[]).add(t);
    }
    final out = <BatchSummary>[];
    for (final e in groups.entries) {
      final list = e.value;
      if (list.length < 2) continue;
      var completed = 0, failed = 0, downloading = 0, paused = 0, queued = 0;
      var sum = 0.0;
      final failedIds = <String>[];
      final downloadingIds = <String>[], queuedIds = <String>[], pausedIds = <String>[];
      for (final t in list) {
        switch (t.status) {
          case DownloadStatus.completed:
            completed++;
            sum += 1;
          case DownloadStatus.failed:
            failed++;
            failedIds.add(t.id);
            sum += t.progress.clamp(0.0, 1.0);
          case DownloadStatus.downloading:
            downloading++;
            downloadingIds.add(t.id);
            sum += t.progress.clamp(0.0, 1.0);
          case DownloadStatus.paused:
            paused++;
            pausedIds.add(t.id);
            sum += t.progress.clamp(0.0, 1.0);
          case DownloadStatus.queued:
            queued++;
            queuedIds.add(t.id);
        }
      }
      final title = list.first.request.batchTitle;
      out.add(BatchSummary(
        id: e.key,
        title: (title == null || title.trim().isEmpty) ? 'Playlist' : title.trim(),
        total: list.length,
        completed: completed,
        failed: failed,
        downloading: downloading,
        paused: paused,
        queued: queued,
        progress: sum / list.length,
        failedIds: failedIds,
        downloadingIds: downloadingIds,
        queuedIds: queuedIds,
        pausedIds: pausedIds,
      ));
    }
    return out;
  }
}

class LibraryItem {
  const LibraryItem({
    required this.id,
    required this.title,
    required this.kind,
    required this.meta,
    required this.uri,
    required this.path,
    required this.mime,
    required this.createdAt,
    this.thumbnailUrl,
    this.sizeBytes,
    this.missing = false,
  });

  final String id;
  final String title;
  final MediaKind kind;

  /// e.g. "MP4 · YouTube"
  final String meta;
  final String uri; // content:// URI of the saved file
  final String path; // absolute path (only on Android 9 and below)
  final String mime;
  final DateTime createdAt;
  final String? thumbnailUrl;
  final int? sizeBytes;
  final bool missing;

  /// A caption file (.srt / .vtt) saved with "Subtitles only". It is listed under the
  /// Library's Subtitle filter, also when it was saved before that filter existed.
  bool get isSubtitle {
    final m = mime.toLowerCase();
    if (m == 'application/x-subrip' || m == 'text/vtt') return true;
    final up = meta.toUpperCase();
    return up.startsWith('SRT') || up.startsWith('VTT');
  }

  LibraryItem copyWith({bool? missing}) => LibraryItem(
        id: id,
        title: title,
        kind: kind,
        meta: meta,
        uri: uri,
        path: path,
        mime: mime,
        createdAt: createdAt,
        thumbnailUrl: thumbnailUrl,
        sizeBytes: sizeBytes,
        missing: missing ?? this.missing,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'kind': kind.name,
        'meta': meta,
        'uri': uri,
        'path': path,
        'mime': mime,
        'createdAt': createdAt.millisecondsSinceEpoch,
        'thumbnailUrl': thumbnailUrl,
        'sizeBytes': sizeBytes,
      };

  factory LibraryItem.fromJson(Map<String, dynamic> j) => LibraryItem(
        id: j['id'] as String,
        title: j['title'] as String,
        kind: MediaKind.values.byName(j['kind'] as String),
        meta: j['meta'] as String,
        uri: j['uri'] as String,
        path: (j['path'] as String?) ?? '',
        mime: (j['mime'] as String?) ?? '*/*',
        createdAt: DateTime.fromMillisecondsSinceEpoch(j['createdAt'] as int),
        thumbnailUrl: j['thumbnailUrl'] as String?,
        sizeBytes: j['sizeBytes'] as int?,
      );
}
