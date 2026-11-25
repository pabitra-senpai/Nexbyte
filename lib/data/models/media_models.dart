enum MediaKind { video, audio, image }

enum DownloadStatus { queued, downloading, paused, completed, failed }

/// Most videos read from one playlist, channel or search link.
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

  bool get hasVideo => videoHeights.isNotEmpty || duration != null;

  bool get isPlaylist => playlist.isNotEmpty;

  /// Tabs to show on the Format screen.
  List<MediaKind> get kinds => isPlaylist
      ? const <MediaKind>[]
      : [
          if (hasVideo) MediaKind.video,
          if (hasVideo) MediaKind.audio,
          if (images.isNotEmpty) MediaKind.image,
        ];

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
        MediaKind.audio => const [
            FormatOption('M4A', tag: 'Best', audioFormat: 'm4a'),
            FormatOption('MP3 · 192 kbps', audioFormat: 'mp3', audioQuality: '192K'),
            FormatOption('MP3 · 128 kbps', audioFormat: 'mp3', audioQuality: '128K'),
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
