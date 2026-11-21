import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/app.dart';
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/features/home/home_screen.dart';
import 'package:nexbyte/features/onboarding/welcome_screen.dart';
import 'package:nexbyte/shared/widgets/app_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

    // Left the welcome screen and reached Home (separate checks make a failure easy to read)
    expect(find.text('Before you start'), findsNothing, reason: 'still on the welcome screen');
    const homeLine = 'Videos, audio, images and thumbnails from a share link, saved to your phone.';
    if (find.text(homeLine).evaluate().isEmpty) {
      String count(Finder f) => f.evaluate().length.toString();
      final texts = find
          .byType(Text, skipOffstage: false)
          .evaluate()
          .map((e) => (e.widget as Text).data ?? (e.widget as Text).textSpan?.toPlainText() ?? '?')
          .toList();
      fail(
        'Home did not render. '
        'AppShell=${count(find.byType(AppShell, skipOffstage: false))} '
        'HomeScreen=${count(find.byType(HomeScreen, skipOffstage: false))} '
        'WelcomeScreen=${count(find.byType(WelcomeScreen, skipOffstage: false))} '
        'ListView=${count(find.byType(ListView, skipOffstage: false))} '
        'ErrorWidget=${count(find.byType(ErrorWidget, skipOffstage: false))} '
        'pendingException=${tester.takeException()} '
        'texts=$texts',
      );
    }

    // Home: supported chips come from the registry
    expect(find.text('SUPPORTED'), findsOneWidget);
    expect(find.text('YouTube'), findsOneWidget);
    expect(find.text('Instagram · Soon'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'hello');
    await tester.pump();
    expect(find.text("That doesn't look like a link"), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'https://www.instagram.com/p/abc/');
    await tester.pump();
    expect(find.text('Instagram support is coming soon'), findsOneWidget);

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
}
