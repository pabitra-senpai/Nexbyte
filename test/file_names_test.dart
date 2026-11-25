import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/core/utils/file_names.dart';
import 'package:nexbyte/data/models/media_models.dart';

DownloadRequest req({
  String title = 'My video',
  MediaKind kind = MediaKind.video,
  int? height = 720,
  String? audioFormat,
  String? audioQuality,
  bool thumb = false,
  bool subsOnly = false,
  String platform = 'YouTube',
}) =>
    DownloadRequest(
      url: 'https://example.com',
      title: title,
      platformId: 'x',
      platformName: platform,
      kind: kind,
      optionLabel: 'x',
      height: height,
      audioFormat: audioFormat,
      audioQuality: audioQuality,
      isThumbnail: thumb,
      subtitlesOnly: subsOnly,
    );

void main() {
  final day = DateTime(2026, 11, 25, 8, 30);

  test('the default template gives the title, exactly as before templates existed', () {
    expect(fileBaseName(req(title: 'A/B: C'), kDefaultNameTemplate, now: day), safeFileName('A/B: C'));
    expect(fileBaseName(req(), '', now: day), 'My video');
    expect(fileBaseName(req(), '   ', now: day), 'My video');
  });

  test('{title}_{quality}_{date}', () {
    expect(fileBaseName(req(), '{title}_{quality}_{date}', now: day), 'My video_720p_2026-11-25');
  });

  test('the quality word fits each kind of download', () {
    String q(DownloadRequest r) => fileBaseName(r, '{quality}', now: day);
    expect(q(req(height: null)), 'best');
    expect(q(req(kind: MediaKind.audio, audioFormat: 'mp3', audioQuality: '192K')), 'mp3-192k');
    expect(q(req(kind: MediaKind.audio, audioFormat: 'm4a')), 'm4a');
    expect(q(req(kind: MediaKind.image, thumb: true)), 'thumbnail');
    expect(q(req(kind: MediaKind.image)), 'image');
    expect(q(req(subsOnly: true)), 'subtitles');
  });

  test('an empty word does not leave stray separators', () {
    expect(fileBaseName(req(platform: ''), '{title} - {platform}', now: day), 'My video');
    expect(fileBaseName(req(platform: ''), '{platform}_{title}', now: day), 'My video');
  });

  test('characters a file cannot have are replaced, and the name is never empty', () {
    expect(fileBaseName(req(title: 'a/b*c'), '{title}_{quality}', now: day), 'a_b_c_720p');
    expect(fileBaseName(req(title: ''), '{date}', now: day), '2026-11-25');
    expect(fileBaseName(req(), '{platform}', now: day), 'YouTube');
  });

  test('a very long title is cut, so the whole name stays reasonable', () {
    final name = fileBaseName(req(title: 'x' * 300), '{title}_{quality}_{date}', now: day);
    expect(name.length, lessThanOrEqualTo(140));
    expect(name, endsWith('_720p_2026-11-25'));
  });

  test('a template without any word is used as it is', () {
    expect(fileBaseName(req(), 'video', now: day), 'video');
  });

  test('the preview in Settings shows a sample name with the extension', () {
    expect(fileNamePreview('{title}_{quality}', now: day), 'My holiday video_720p.mp4');
    expect(fileNamePreview(kDefaultNameTemplate, now: day), 'My holiday video.mp4');
  });
}
