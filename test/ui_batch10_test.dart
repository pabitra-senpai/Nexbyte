import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/core/theme/app_radius.dart';
import 'package:nexbyte/core/theme/app_text.dart';
import 'package:nexbyte/shared/widgets/widgets.dart';

/// UI/UX checklist M-13 (every tab of the bottom bar shows its name), M-11 (type scale),
/// M-12 (radius scale).

Future<void> _pumpNav(WidgetTester tester, {required double width, double textScale = 1}) async {
  tester.view.physicalSize = Size(width, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: Scaffold(bottomNavigationBar: NxBottomNav(currentIndex: 1, onTap: (_) {})),
  ));
}

void main() {
  const labels = ['Home', 'Downloads', 'Library', 'Settings'];

  testWidgets('M-13: all four tabs show their name, selected or not', (tester) async {
    await _pumpNav(tester, width: 360);
    for (final label in labels) {
      expect(find.text(label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('M-13: a narrow phone with a huge font still has no overflow', (tester) async {
    await _pumpNav(tester, width: 320, textScale: 2);
    for (final label in labels) {
      expect(find.text(label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('M-13: the bottom bar names use the same size as the side bar (the nav token)', (tester) async {
    await _pumpNav(tester, width: 360);
    final text = tester.widget<Text>(find.text('Home'));
    expect(text.style?.fontSize, AppText.nav.fontSize);
    expect(AppText.nav.fontSize, AppText.caption);
  });

  test('M-11: the text styles are built from the scale', () {
    expect(AppText.body.fontSize, AppText.bodySize);
    expect(AppText.meta.fontSize, AppText.base);
    expect(AppText.metaSmall.fontSize, AppText.compact);
    expect(AppText.sectionLabel.fontSize, AppText.small);
    expect(AppText.title.fontSize, AppText.titleSize);
  });

  test('M-12: the radius scale is ordered', () {
    expect(AppRadius.card, lessThan(AppRadius.sheet));
    expect(AppRadius.sheet, lessThan(AppRadius.pill));
  });
}
