import 'dart:ui' show AccessibilityFeatures;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/core/motion.dart';
import 'package:nexbyte/shared/widgets/nx_appear.dart';
import 'package:nexbyte/shared/widgets/nx_radio_row.dart';

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: ListView(children: [child])));

void _reduceMotion(WidgetTester tester, bool on) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: on);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

class FakeAccessibilityFeatures implements AccessibilityFeatures {
  const FakeAccessibilityFeatures({this.disableAnimations = false});

  @override
  final bool disableAnimations;
  @override
  bool get accessibleNavigation => false;
  @override
  bool get invertColors => false;
  @override
  bool get boldText => false;
  @override
  bool get reduceMotion => disableAnimations;
  @override
  bool get highContrast => false;
  @override
  bool get onOffSwitchLabels => false;
  @override
  bool get supportsAnnounce => true;
  @override
  bool get autoPlayAnimatedImages => true;
  @override
  bool get autoPlayVideos => true;
  @override
  bool get deterministicCursor => false;
}

void main() {
  testWidgets('NxAppear animates normally', (tester) async {
    await tester.pumpWidget(_host(const NxAppear(child: Text('row'))));
    expect(find.descendant(of: find.byType(NxAppear), matching: find.byType(Opacity)), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('row'), findsOneWidget);
  });

  testWidgets('NxAppear shows its child at once when animations are removed', (tester) async {
    _reduceMotion(tester, true);
    await tester.pumpWidget(_host(const NxAppear(child: Text('row'))));
    expect(find.descendant(of: find.byType(NxAppear), matching: find.byType(Opacity)), findsNothing);
    expect(find.text('row'), findsOneWidget);
  });

  testWidgets('nxMotion is zero when animations are removed', (tester) async {
    _reduceMotion(tester, true);
    late Duration d;
    await tester.pumpWidget(_host(Builder(builder: (context) {
      d = nxMotion(context, NxMotion.quick);
      return const SizedBox();
    })));
    expect(d, Duration.zero);
  });

  testWidgets('NxRadioRow still calls onTap once and keeps its selected state', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(NxRadioRow(label: '720p', selected: false, onTap: () => taps++)));
    await tester.tap(find.text('720p'));
    await tester.pump();
    expect(taps, 1);
    await tester.pumpWidget(_host(NxRadioRow(label: '720p', selected: true, onTap: () => taps++)));
    await tester.pumpAndSettle();
    expect(find.text('720p'), findsOneWidget);
  });
}
