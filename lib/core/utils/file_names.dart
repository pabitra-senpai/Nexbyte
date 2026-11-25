import '../../data/models/media_models.dart';

/// Makes a title safe to use as a file name.
String safeFileName(String input, {int max = 80}) {
  var s = input
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (s.isEmpty) s = 'nexbyte';
  if (s.length > max) s = s.substring(0, max).trim();
  return s;
}

/// What a file is called when the user did not choose a template.
const String kDefaultNameTemplate = '{title}';

/// The words a template can contain.
const List<String> kNameTokens = ['{title}', '{quality}', '{date}', '{platform}'];

String _quality(DownloadRequest r) {
  if (r.subtitlesOnly) return 'subtitles';
  switch (r.kind) {
    case MediaKind.video:
      final h = r.height;
      return h == null ? 'best' : '${h}p';
    case MediaKind.audio:
      return r.audioFormat == 'mp3' ? 'mp3-${(r.audioQuality ?? '192K').toLowerCase()}' : 'm4a';
    case MediaKind.image:
      return r.isThumbnail ? 'thumbnail' : 'image';
  }
}

String _date(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The file name (without extension) for a download, from the user's template, for example
/// "{title}_{quality}_{date}" -> "My video_720p_2026-11-25". Always a safe, non-empty name.
String fileBaseName(DownloadRequest r, String template, {DateTime? now}) {
  final t = template.trim().isEmpty ? kDefaultNameTemplate : template.trim();
  if (t == kDefaultNameTemplate) return safeFileName(r.title); // exactly as before the templates existed
  final platform = r.platformName.trim().isEmpty ? '' : safeFileName(r.platformName, max: 30);
  var name = t
      .replaceAll('{title}', safeFileName(r.title, max: 80))
      .replaceAll('{quality}', _quality(r))
      .replaceAll('{date}', _date(now ?? DateTime.now()))
      .replaceAll('{platform}', platform);
  name = name
      .replaceAllMapped(RegExp(r'([_\- .])\1+'), (m) => m[1]!) // an empty word must not leave "__"
      .replaceAll(RegExp(r'^[_\- .]+|[_\- .]+$'), '');
  return safeFileName(name, max: 140);
}

/// A sample for the live preview in Settings.
String fileNamePreview(String template, {DateTime? now}) {
  const sample = DownloadRequest(
    url: 'https://example.com',
    title: 'My holiday video',
    platformId: 'youtube',
    platformName: 'YouTube',
    kind: MediaKind.video,
    optionLabel: '720p · MP4',
    height: 720,
  );
  return '${fileBaseName(sample, template, now: now)}.mp4';
}
