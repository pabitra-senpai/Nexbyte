import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/features/format/download_request_builder.dart';
import 'package:nexbyte/features/format/format_screen.dart';
import 'package:nexbyte/features/format/media_info_provider.dart';

const _qualities = [
  FormatOption('Best', tag: 'Best'),
  FormatOption('1080p', height: 1080),
  FormatOption('720p', height: 720),
  FormatOption('480p', height: 480),
  FormatOption('360p', height: 360),
];

Widget _screen(String url, {Future<MediaInfo>? result}) => ProviderScope(
      overrides: [
        mediaInfoProvider(url).overrideWith((ref) => result ?? Completer<MediaInfo>().future),
      ],
      child: MaterialApp(home: FormatScreen(url: url)),
    );

void main() {
  group('defaultQualityIndex', () {
    test('"Best" and unknown values pick the first option', () {
      expect(defaultQualityIndex(_qualities, 'Best'), 0);
      expect(defaultQualityIndex(_qualities, 'nonsense'), 0);
    });

    test('a height picks the first option that is not taller', () {
      expect(defaultQualityIndex(_qualities, '720p'), 2);
      expect(defaultQualityIndex(_qualities, '1080p'), 1);
      // Between two options: the next lower one.
      expect(defaultQualityIndex(_qualities, '600p'), 3);
      // Taller than everything on offer: the first option with a height.
      expect(defaultQualityIndex(_qualities, '2160p'), 1);
    });

    test('nothing small enough gives the first option', () {
      expect(defaultQualityIndex(_qualities, '144p'), 0);
    });
  });

  group('loading', () {
    testWidgets('near the end of the wait it says the 2 minute limit is close', (tester) async {
      await tester.pumpWidget(_screen('https://www.instagram.com/reel/DgZOabc/'));
      await tester.pump(const Duration(seconds: 40));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('taking longer than usual'), findsOneWidget);

      await tester.pump(const Duration(seconds: 55));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('2 minute limit'), findsOneWidget);
    });
  });

  group('nothing to download', () {
    testWidgets('says why and offers another link', (tester) async {
      const url = 'https://example.com/page';
      const empty = MediaInfo(
        id: 'x',
        sourceUrl: url,
        platformId: 'generic',
        platformName: 'Example',
        title: 'A page',
        author: '',
      );
      await tester.pumpWidget(_screen(url, result: Future.value(empty)));
      await tester.pumpAndSettle();

      expect(find.text('Nothing to download from this link'), findsOneWidget);
      expect(find.textContaining('found no video, audio or picture'), findsOneWidget);
      expect(find.text('Try another link'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    });
  });

  group('rangeInputError', () {
    test('two numbers inside the list are fine, in either order', () {
      expect(rangeInputError('1', '40', 40), isNull);
      expect(rangeInputError(' 5 ', '3', 40), isNull);
    });

    test('empty fields ask for both numbers', () {
      expect(rangeInputError('', '10', 40), 'Enter both numbers.');
      expect(rangeInputError('3', '', 40), 'Enter both numbers.');
    });

    test('zero or a number past the list says the allowed range', () {
      expect(rangeInputError('0', '10', 40), 'Use numbers from 1 to 40.');
      expect(rangeInputError('1', '41', 40), 'Use numbers from 1 to 40.');
    });
  });
}
