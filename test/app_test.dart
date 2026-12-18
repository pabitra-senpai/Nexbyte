import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/app.dart';
import 'package:nexbyte/core/router.dart';
import 'package:nexbyte/data/engine/engine_channel.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/features/downloads/downloads_provider.dart';
import 'package:nexbyte/features/home/home_screen.dart';
import 'package:nexbyte/features/onboarding/welcome_screen.dart';
import 'package:nexbyte/features/settings/update_provider.dart';
import 'package:nexbyte/shared/widgets/app_shell.dart';
import 'package:nexbyte/shared/widgets/nx_backdrop.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

void main() {
  testWidgets('Welcome -> Home link validation -> tabs', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    firstRunAccepted.value = false;

    // Tall surface: Home is a lazy ListView, so lower items (SUPPORTED chips)
    // must fit on screen to be built in the test.
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      child: const NexbyteApp(),
    ));
    await tester.pumpAndSettle();

    // First-run notice
    expect(find.text('I understand'), findsOneWidget);
    await tester.tap(find.text('I understand'));
    await tester.pumpAndSettle();

    // Let any page transition finish before looking at Home.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    // Left the welcome screen and reached Home (separate checks make a failure easy to read)
    expect(find.text('Before you start'), findsNothing, reason: 'still on the welcome screen');
    const homeLine = 'SUPPORTED'; // a plain Text that only Home shows
    if (find.text(homeLine).evaluate().isEmpty) {
      String safe(String Function() f) {
        try {
          return f();
        } catch (e) {
          return 'n/a($e)';
        }
      }

      final all = find.text(homeLine, skipOffstage: false);
      final offstageFlags = <bool>[];
      final tickerFlags = <bool>[];
      if (all.evaluate().isNotEmpty) {
        all.evaluate().first.visitAncestorElements((a) {
          final w = a.widget;
          if (w is Offstage) offstageFlags.add(w.offstage);
          if (w is TickerMode) tickerFlags.add(w.enabled);
          return true;
        });
      }
      fail(
        'Home text not onstage. '
        'found(offstage included)=${all.evaluate().length} '
        'offstageAncestors=$offstageFlags tickerModeAncestors=$tickerFlags '
        'view=${tester.view.physicalSize}@${tester.view.devicePixelRatio} '
        'listView=${safe(() => tester.getSize(find.byType(ListView, skipOffstage: false)).toString())} '
        'homeScreen=${safe(() => tester.getSize(find.byType(HomeScreen, skipOffstage: false)).toString())} '
        'appShell=${safe(() => tester.getSize(find.byType(AppShell, skipOffstage: false)).toString())} '
        'scaffolds=${safe(() => find.byType(Scaffold, skipOffstage: false).evaluate().map((e) => tester.getSize(find.byWidget(e.widget, skipOffstage: false))).toList().toString())} '
        'pendingException=${tester.takeException()}',
      );
    }

    // Home: supported sites come from the registry
    expect(find.text('SUPPORTED'), findsOneWidget);
    expect(find.text('YouTube'), findsOneWidget);
    expect(find.text('Instagram'), findsOneWidget);
    expect(find.byKey(const ValueKey('site-ready')), findsWidgets); // YouTube, Instagram and Facebook are on
    // Empty field: the button pastes from the clipboard, so it is enabled
    expect(find.byTooltip('Paste & fetch'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);

    await tester.enterText(find.byType(TextField), 'hello');
    await tester.pump();
    expect(find.text("That doesn't look like a link"), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'https://example.com/a/b');
    await tester.pump();
    // Any other site is accepted too (yt-dlp decides): no error text, the button is enabled.
    expect(find.text('Site not supported yet'), findsNothing);
    expect(find.text("That doesn't look like a link"), findsNothing);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);

    await tester.enterText(find.byType(TextField), 'https://www.facebook.com/watch/?v=1');
    await tester.pump();
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);

    await tester.enterText(find.byType(TextField), 'https://youtu.be/dQw4w9WgXcQ');
    await tester.pump();
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);

    // Tabs
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing saved yet'), findsOneWidget);

    await tester.tap(find.text('Downloads'));
    await tester.pumpAndSettle();
    expect(find.text('No downloads yet'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Download folder'), findsOneWidget);
  });

  // The whole app on a fake engine: screen -> DownloadsNotifier -> (fake) native side.
  testWidgets('Downloads tab: pause, resume, cancel and undo reach the engine', (tester) async {
    SharedPreferences.setMockInitialValues({'auto_update_engine': false}); // no 8 s yt-dlp update timer
    final prefs = await SharedPreferences.getInstance();
    firstRunAccepted.value = true; // skip the welcome notice

    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final engine = FakeEngine();
    final container = ProviderContainer(overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      engineProvider.overrideWithValue(engine),
      updateRepositoryProvider.overrideWithValue(FakeUpdateRepository()), // no call to GitHub
    ]);
    addTearDown(() async {
      container.dispose();
      await engine.close();
    });

    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const NexbyteApp()));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final notifier = container.read(downloadsProvider.notifier);
    expect(
      notifier.add(const DownloadRequest(
        url: 'https://www.youtube.com/watch?v=abc',
        title: 'Widget test clip',
        platformId: 'youtube',
        platformName: 'YouTube',
        kind: MediaKind.video,
        optionLabel: '720p · MP4',
      )),
      isTrue,
    );
    // The router is a global that earlier tests in this file left on another tab.
    appRouter.go('/downloads');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    // It started: the engine got the download and the row shows it.
    expect(engine.started.length, 1);
    expect(find.text('IN PROGRESS · 1'), findsOneWidget);
    expect(find.text('Widget test clip'), findsOneWidget);

    // Pause
    await tester.tap(find.byTooltip('Pause'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(container.read(downloadsProvider).single.status, DownloadStatus.paused);
    expect(engine.cancels.last.deleteTemp, isFalse); // partial files stay
    expect(find.textContaining('Paused'), findsOneWidget);

    // Resume: a second start for the same task
    await tester.tap(find.byTooltip('Resume'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(container.read(downloadsProvider).single.status, DownloadStatus.downloading);
    expect(engine.started.length, 2);

    // Cancel: the row goes at once, the snackbar offers Undo
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pump(const Duration(seconds: 1));
    expect(container.read(downloadsProvider), isEmpty);
    expect(find.text('No downloads yet'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);

    // Undo: back in the list and resumed from the partial files.
    // In the tall test view the SnackBar action can be off-screen, so a tap on
    // its center misses hit testing; call the action's callback directly.
    tester.widget<SnackBarAction>(
      find.ancestor(of: find.text('Undo'), matching: find.byType(SnackBarAction)),
    ).onPressed();
    await tester.pump(const Duration(seconds: 1));
    expect(container.read(downloadsProvider).single.status, DownloadStatus.downloading);
    expect(engine.started.length, 3);
    expect(engine.cancels.where((c) => c.deleteTemp), isEmpty);

    // Leave nothing running: take the app down before the test ends.
    appRouter.go('/');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the shell backdrop rests while a full-screen page covers it', (tester) async {
    SharedPreferences.setMockInitialValues({'auto_update_engine': false});
    final prefs = await SharedPreferences.getInstance();
    firstRunAccepted.value = true;
    addTearDown(() {
      appRouter.go('/');
    });

    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      child: const NexbyteApp(),
    ));
    await tester.pumpAndSettle();
    appRouter.go('/');
    await tester.pumpAndSettle();

    // On a tab the shell's own backdrop is the one drifting.
    expect(tester.widgetList<NxBackdrop>(find.byType(NxBackdrop)).every((b) => b.active), isTrue);

    // A pushed page (About) draws its own backdrop: the shell's one under it holds still.
    appRouter.push('/about/privacy');
    await tester.pumpAndSettle();
    expect(tester.widgetList<NxBackdrop>(find.byType(NxBackdrop)).any((b) => !b.active), isTrue);

    appRouter.pop();
    await tester.pumpAndSettle();
    expect(tester.widgetList<NxBackdrop>(find.byType(NxBackdrop)).every((b) => b.active), isTrue);

    // Leave nothing running for the next test.
    await tester.pumpWidget(const SizedBox.shrink());
  });

}
