import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/core/theme/app_colors.dart';
import 'package:nexbyte/data/engine/engine_channel.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/features/format/format_screen.dart';
import 'package:nexbyte/features/format/media_info_provider.dart';
import 'package:nexbyte/features/player/open_media.dart';
import 'package:nexbyte/features/player/player_screen.dart';
import 'package:nexbyte/shared/widgets/nx_glass.dart';
import 'package:nexbyte/shared/widgets/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// UI/UX checklist, first batch: H-01, H-03 and H-04.

void main() {
  testWidgets('H-01: in the light theme the player buttons still use the dark palette', (tester) async {
    AppColors.use(Brightness.light);
    addTearDown(() => AppColors.use(Brightness.dark));
    final engine = FakeEngine();
    addTearDown(engine.close);
    const args = PlayerArgs(uri: '/no/such/file.mp4', mime: 'video/mp4', title: 'Clip', kind: MediaKind.video);

    await tester.pumpWidget(ProviderScope(
      overrides: [engineProvider.overrideWithValue(engine)],
      child: const MaterialApp(home: PlayerScreen(args: args)),
    ));
    // There is no video plugin in a test, so the file fails to open and the error view shows.
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    final open = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(open.style!.backgroundColor!.resolve(<WidgetState>{}), AppPalette.dark.lime);
    final back = tester.widget<TextButton>(find.widgetWithText(TextButton, 'Back to Library'));
    expect(back.style!.foregroundColor!.resolve(<WidgetState>{}), AppPalette.dark.lime);
  });

  testWidgets('H-03: a popup stays above the keyboard', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showTemplateDialog(context, current: '{title}'),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();

    expect(tester.getRect(find.byType(NxGlass)).bottom, lessThanOrEqualTo(600));
    await tester.ensureVisible(find.text('Save'));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('Save')).bottom, lessThanOrEqualTo(600));
  });

  testWidgets('H-04: an audio playlist talks about tracks, never videos', (tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final engine = FakeEngine();
    addTearDown(engine.close);
    const url = 'https://soundcloud.com/someone/sets/mix';
    const info = MediaInfo(
      id: '1',
      sourceUrl: url,
      platformId: 'soundcloud',
      platformName: 'SoundCloud',
      title: 'Mix',
      author: 'Someone',
      audioOnly: true,
      playlist: [
        PlaylistEntry(title: 'One', url: 'https://soundcloud.com/someone/one'),
        PlaylistEntry(title: 'Two', url: 'https://soundcloud.com/someone/two'),
        PlaylistEntry(title: 'Three', url: 'https://soundcloud.com/someone/three'),
      ],
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        engineProvider.overrideWithValue(engine),
        mediaInfoProvider(url).overrideWith((ref) async => info),
      ],
      child: const MaterialApp(home: FormatScreen(url: url)),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));

    final video = RegExp('video', caseSensitive: false);
    expect(find.text('TRACKS'), findsOneWidget);
    expect(find.text('AUDIO FORMAT FOR EVERY TRACK'), findsOneWidget);
    expect(find.text('Search 3 loaded tracks'), findsOneWidget);
    expect(find.textContaining(video), findsNothing);

    await tester.tap(find.text('Range'));
    await tester.pumpAndSettle();
    expect(find.textContaining('shown on the tracks'), findsOneWidget);
    expect(find.textContaining('Select 3 tracks'), findsOneWidget);
    expect(find.textContaining(video), findsNothing);
  });
}
