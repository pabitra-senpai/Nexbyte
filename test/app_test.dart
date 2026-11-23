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
    kSupportedAutoScroll = false; // keep pumpAndSettle finite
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
    expect(find.text('Soon'), findsWidgets); // Facebook and the other upcoming sites
    // Empty field: the button pastes from the clipboard, so it is enabled
    expect(find.text('Paste & fetch'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);

    await tester.enterText(find.byType(TextField), 'hello');
    await tester.pump();
    expect(find.text("That doesn't look like a link"), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'https://www.facebook.com/watch/?v=1');
    await tester.pump();
    expect(find.text('Facebook support is coming soon'), findsOneWidget);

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
