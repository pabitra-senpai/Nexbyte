import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/app.dart';
import 'package:nexbyte/core/router.dart';
import 'package:nexbyte/core/layout.dart';
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/features/home/home_screen.dart';
import 'package:nexbyte/features/onboarding/welcome_screen.dart';
import 'package:nexbyte/features/player/open_media.dart';
import 'package:nexbyte/shared/widgets/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> start(
  WidgetTester tester, {
  Size size = const Size(400, 900),
  Map<String, Object> saved = const {},
  String? clipboard,
}) async {
  kSupportedAutoScroll = false; // keep pumpAndSettle finite
  SharedPreferences.setMockInitialValues({'auto_update_engine': false, ...saved});
  final prefs = await SharedPreferences.getInstance();
  firstRunAccepted.value = true; // go straight to Home
  appRouter.go('/'); // the router is a global: an earlier test may have left it on another tab

  // The clipboard is a platform call; answer it from the test.
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.getData') return clipboard == null ? null : <String, dynamic>{'text': clipboard};
    return null;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const NexbyteApp()));
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

void main() {
  test('only video and audio play in the built-in player', () {
    expect(isPlayableMedia('video/mp4'), isTrue);
    expect(isPlayableMedia('VIDEO/webm'), isTrue);
    expect(isPlayableMedia('audio/mpeg'), isTrue);
    expect(isPlayableMedia('image/jpeg'), isFalse);
    expect(isPlayableMedia('application/x-subrip'), isFalse);
    expect(isPlayableMedia('*/*'), isFalse);
  });

  testWidgets('NxContentFrame limits the width on a wide screen and does nothing on a narrow one', (tester) async {
    const key = Key('content');
    Future<void> pumpAt(double width) async {
      tester.view.physicalSize = Size(width, 600);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(const MaterialApp(home: NxContentFrame(child: SizedBox.expand(key: key))));
    }

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpAt(1000);
    expect(tester.getSize(find.byKey(key)).width, kContentMaxWidth);

    await pumpAt(400);
    expect(tester.getSize(find.byKey(key)).width, 400);
  });

  testWidgets('a phone shows the bottom bar, a tablet or landscape phone shows the side bar', (tester) async {
    await start(tester, size: const Size(400, 900));
    expect(find.byType(NxBottomNav), findsOneWidget);
    expect(find.byType(NxSideNav), findsNothing);

    await start(tester, size: const Size(900, 700));
    expect(find.byType(NxSideNav), findsOneWidget);
    expect(find.byType(NxBottomNav), findsNothing);
    // The tabs are still reachable.
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Download folder'), findsOneWidget);
  });

  testWidgets('on a phone the page runs behind the rounded glass navigation bar', (tester) async {
    await start(tester, size: const Size(400, 900));
    final scaffold = tester.widget<Scaffold>(
      find.byWidgetPredicate((w) => w is Scaffold && w.bottomNavigationBar is NxBottomNav),
    );
    expect(scaffold.extendBody, isTrue);
  });

  testWidgets('Home offers a supported link from the clipboard', (tester) async {
    await start(tester, clipboard: 'https://youtu.be/dQw4w9WgXcQ');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Link copied'), findsOneWidget);
    expect(find.text('Paste & Download'), findsOneWidget);

    // Dismissing hides it.
    await tester.tap(find.byTooltip('Dismiss'));
    await tester.pumpAndSettle();
    expect(find.text('Link copied'), findsNothing);
  });

  testWidgets('Home ignores the clipboard when it holds no supported link or the setting is off', (tester) async {
    await start(tester, clipboard: 'just some text');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Link copied'), findsNothing);

    await start(tester, clipboard: 'https://youtu.be/dQw4w9WgXcQ', saved: {'clipboard_suggest': false});
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Link copied'), findsNothing);
  });
}
