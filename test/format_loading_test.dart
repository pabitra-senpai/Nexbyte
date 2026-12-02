import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/features/format/format_screen.dart';
import 'package:nexbyte/features/format/media_info_provider.dart';

/// The screen that shows while a link is being read: it never finishes here, so the loading
/// look stays on screen.
Widget _loading(String url) => ProviderScope(
      overrides: [
        mediaInfoProvider(url).overrideWith((ref) => Completer<MediaInfo>().future),
      ],
      child: MaterialApp(home: FormatScreen(url: url)),
    );

void main() {
  testWidgets('a known site shows its name, the address and a Cancel button', (tester) async {
    const url = 'https://www.instagram.com/reel/DgZOabc/';
    await tester.pumpWidget(_loading(url));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Reading Instagram link'), findsOneWidget);
    expect(find.text('This usually takes a few seconds.'), findsOneWidget);
    expect(find.text('instagram.com/reel/DgZOabc/'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    // The grey placeholder look is gone.
    expect(find.text('Formats'), findsNothing);
    expect(find.text('FORMATS'), findsNothing);
  });

  testWidgets('any other site is just "Reading link"', (tester) async {
    const url = 'https://example.com/some/video';
    await tester.pumpWidget(_loading(url));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Reading link'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
  });

  testWidgets('a long wait changes the line under the title', (tester) async {
    const url = 'https://www.instagram.com/reel/DgZOabc/';
    await tester.pumpWidget(_loading(url));
    await tester.pump(const Duration(seconds: 12));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('This usually takes a few seconds.'), findsNothing);
    expect(find.textContaining('Still working'), findsOneWidget);
  });
}
