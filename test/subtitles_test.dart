import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/engine/info_parser.dart';
import 'package:nexbyte/data/models/media_models.dart';

DownloadRequest request({bool subs = false, List<String> langs = const [], bool only = false}) => DownloadRequest(
      url: 'https://example.com/v',
      title: 'Clip',
      platformId: 'youtube',
      platformName: 'YouTube',
      kind: MediaKind.video,
      optionLabel: '720p · MP4',
      height: 720,
      subtitles: subs,
      subtitleLangs: langs,
      subtitlesOnly: only,
    );

void main() {
  group('parseSubtitleLangs', () {
    test('a written subtitle wins over the machine caption of the same language', () {
      final langs = parseSubtitleLangs({
        'subtitles': {
          'en': [
            {'name': 'English'},
          ],
          'bn': [
            {'name': 'Bengali'},
          ],
          'live_chat': [
            {'name': 'Live chat'},
          ],
        },
        'automatic_captions': {
          'en-orig': [
            {'name': 'English (Original)'},
          ],
          for (final c in ['fr', 'de', 'es', 'pt', 'it', 'ru'])
            c: [
              {'name': c},
            ],
        },
      });
      expect([for (final l in langs) l.code], ['bn', 'en']);
      expect([for (final l in langs) l.label], ['Bengali', 'English']);
      expect(langs.any((l) => l.auto), isFalse);
    });

    test('the machine caption is still offered when no written subtitle covers that language', () {
      final langs = parseSubtitleLangs({
        'subtitles': {
          'bn': [
            {'name': 'Bengali'},
          ],
        },
        'automatic_captions': {
          'en-orig': [
            {'name': 'English (Original)'},
          ],
          'fr': [
            {'name': 'French'},
          ],
          'de': [
            {'name': 'German'},
          ],
        },
      });
      expect([for (final l in langs) l.code], ['bn', 'en-orig']);
      expect(langs.last.auto, isTrue);
      expect(langs.last.base, 'en');
    });

    test('a site with only a few machine captions and no "-orig" offers them all', () {
      final langs = parseSubtitleLangs({
        'automatic_captions': {
          'hi': [
            {'name': 'Hindi'},
          ],
          'ur': [
            {'name': 'Urdu'},
          ],
        },
      });
      expect([for (final l in langs) l.code], ['hi', 'ur']);
      expect(langs.every((l) => l.auto), isTrue);
    });

    test('hundreds of translated machine captions are not offered', () {
      final langs = parseSubtitleLangs({
        'automatic_captions': {
          for (final c in ['a', 'b', 'c', 'd', 'e', 'f', 'g'])
            c: [
              {'name': c},
            ],
        },
      });
      expect(langs, isEmpty);
    });

    test('a name missing from the link falls back to the language list, then to the code', () {
      final langs = parseSubtitleLangs({
        'subtitles': {'pt-BR': <Object>[], 'xx': <Object>[]},
      });
      expect([for (final l in langs) l.label], containsAll(['Portuguese', 'xx']));
    });

    test('no subtitles at all gives an empty list', () {
      expect(parseSubtitleLangs({}), isEmpty);
    });
  });

  group('buildYtDlpArgs and subtitles', () {
    test('embeds the chosen languages', () {
      final a = buildYtDlpArgs(request(subs: true, langs: ['en', 'bn']));
      expect(a, containsAllInOrder(['--write-subs', '--write-auto-subs', '--sub-langs', 'en,bn', '--embed-subs']));
      expect(a, contains('-f'));
    });

    test('a request saved before the chooser existed keeps English and Bengali', () {
      final a = buildYtDlpArgs(request(subs: true));
      expect(a, containsAllInOrder(['--sub-langs', 'en.*,bn.*']));
    });

    test('a request saved before the chooser existed uses the languages from Settings', () {
      final a = buildYtDlpArgs(request(subs: true), defaultSubLangs: ['fr', 'pt-BR']);
      expect(a, containsAllInOrder(['--sub-langs', 'fr.*,pt-BR.*']));
    });

    test('chosen languages win over the Settings languages', () {
      final a = buildYtDlpArgs(request(subs: true, langs: ['bn']), defaultSubLangs: ['fr']);
      expect(a, containsAllInOrder(['--sub-langs', 'bn']));
    });

    test('no subtitles asked for means no subtitle options', () {
      expect(buildYtDlpArgs(request()), isNot(contains('--sub-langs')));
    });

    test('"subtitles only" skips the video and converts the captions to .srt', () {
      final a = buildYtDlpArgs(request(subs: true, langs: ['bn'], only: true));
      expect(a, containsAllInOrder(['--skip-download', '--write-subs', '--sub-langs', 'bn', '--convert-subs', 'srt']));
      expect(a, isNot(contains('-f')));
      expect(a, isNot(contains('--embed-subs')));
      expect(a, isNot(contains('--merge-output-format')));
    });
  });

  test('a request keeps its subtitle choices when saved and restored', () {
    final back = DownloadRequest.fromJson(request(subs: true, langs: ['en', 'bn'], only: true).toJson());
    expect(back.subtitleLangs, ['en', 'bn']);
    expect(back.subtitlesOnly, isTrue);
    expect(back.subtitles, isTrue);
    // An older saved request has none of these fields.
    final old = DownloadRequest.fromJson(
      (request(subs: true).toJson()
        ..remove('subtitleLangs')
        ..remove('subtitlesOnly')),
    );
    expect(old.subtitleLangs, isEmpty);
    expect(old.subtitlesOnly, isFalse);
  });
}
