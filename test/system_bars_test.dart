import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/app.dart';
import 'package:nexbyte/core/router.dart';
import 'package:nexbyte/core/theme/system_bars.dart';
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/features/onboarding/welcome_screen.dart';
import 'package:nexbyte/shared/widgets/nx_top_glass.dart';
import 'package:nexbyte/shared/widgets/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _start(WidgetTester tester, Size size, FakeViewPadding insets) async {
  SharedPreferences.setMockInitialValues({'auto_update_engine': false});
  final prefs = await SharedPreferences.getInstance();
  firstRunAccepted.value = true;
  appRouter.go('/');
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  tester.view.padding = insets;
  tester.view.viewPadding = insets;
  addTearDown(tester.view.reset);

  final container = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const NexbyteApp()));
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

void main() {
  test('the navigation bar is see-through only when the app is drawn behind it', () {
    expect(systemBarsStyle(Brightness.dark, const EdgeInsets.only(bottom: 24)).systemNavigationBarColor,
        Colors.transparent);
    expect(systemBarsStyle(Brightness.dark, EdgeInsets.zero).systemNavigationBarColor,
        isNot(Colors.transparent));
    // Behind the bar the system keeps its contrast scrim (three-button bar); no status bar scrim.
    expect(systemBarsStyle(Brightness.dark, const EdgeInsets.only(bottom: 24)).systemNavigationBarContrastEnforced,
        isTrue);
    expect(systemBarsStyle(Brightness.dark, const EdgeInsets.only(left: 48)).systemNavigationBarContrastEnforced,
        isTrue);
    expect(systemBarsStyle(Brightness.dark, EdgeInsets.zero).systemNavigationBarContrastEnforced, isFalse);
    expect(systemBarsStyle(Brightness.dark, const EdgeInsets.only(bottom: 24)).systemStatusBarContrastEnforced,
        isFalse);
    expect(systemBarsStyle(Brightness.light, EdgeInsets.zero).statusBarIconBrightness, Brightness.dark);
    expect(systemBarsStyle(Brightness.dark, EdgeInsets.zero).statusBarColor, Colors.transparent);
  });

  testWidgets('landscape: the left inset is left free once, by the side bar only', (tester) async {
    await _start(tester, const Size(800, 360), const FakeViewPadding(left: 40, top: 24));
    final rail = tester.getRect(find.byType(NxSideNav));
    final brand = tester.getTopLeft(find.byType(NxBrandMark));
    expect(brand.dx, closeTo(rail.right + 24, 0.5)); // 24 = the page's own side padding
  });

  testWidgets('landscape: the status bar veil runs the whole width, under the side bar', (tester) async {
    await _start(tester, const Size(800, 360), const FakeViewPadding(left: 40, top: 24));
    await tester.drag(find.byType(NxBrandMark), const Offset(0, -200));
    await tester.pumpAndSettle();
    final veil = tester.getRect(find.byKey(const ValueKey('nx-top-glass-veil')));
    expect(veil.left, lessThanOrEqualTo(0));
    expect(veil.right, 800);
    expect(veil.top, 0);

    // Turning the phone keeps the same veil object instead of building a new one.
    final before = tester.state(find.byType(NxTopGlass));
    tester.view.physicalSize = const Size(360, 800);
    tester.view.padding = const FakeViewPadding(top: 24);
    tester.view.viewPadding = const FakeViewPadding(top: 24);
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(NxTopGlass)), same(before));
    expect(find.byType(NxBottomNav), findsOneWidget);
  });

  testWidgets('a bottom system inset gets the same veil, in both orientations', (tester) async {
    final veil = find.byKey(const ValueKey('nx-bottom-glass-veil'));
    await _start(tester, const Size(400, 900), const FakeViewPadding(top: 24, bottom: 32));
    expect(tester.getSize(veil), const Size(400, 32));

    tester.view.physicalSize = const Size(900, 400);
    await tester.pumpAndSettle();
    expect(tester.getSize(veil), const Size(900, 32));
    expect(find.byType(NxSideNav), findsOneWidget);
  });

  testWidgets('the side bar draws the same four icons as the bottom bar', (tester) async {
    int glyphs() => find
        .byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_GlyphPainter')
        .evaluate()
        .length;

    await _start(tester, const Size(400, 900), const FakeViewPadding(top: 24, bottom: 32));
    expect(find.byType(NxBottomNav), findsOneWidget);
    expect(glyphs(), 4);

    tester.view.physicalSize = const Size(900, 400);
    await tester.pumpAndSettle();
    expect(find.byType(NxSideNav), findsOneWidget);
    expect(glyphs(), 4);
    expect(find.descendant(of: find.byType(NxSideNav), matching: find.byType(Icon)), findsNothing);
  });
}
