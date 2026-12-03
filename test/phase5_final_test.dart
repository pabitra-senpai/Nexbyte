import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/features/format/download_request_builder.dart';
import 'package:nexbyte/shared/widgets/widgets.dart';

/// Phase 5, second part: one haptic place, one accessibility contract for rows, buttons that grow
/// with a large font, and a picture grid that follows the screen width.

void main() {
  group('haptics come from one place', () {
    late List<String> calls;

    void listenForHaptics(WidgetTester tester) {
      calls = [];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') calls.add('${call.arguments}');
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    }

    testWidgets('nxHaptic: none is silent, light and selection tick', (tester) async {
      listenForHaptics(tester);
      nxHaptic(NxHaptic.none);
      expect(calls, isEmpty);
      nxHaptic(NxHaptic.light);
      nxHaptic(NxHaptic.selection);
      expect(calls.length, 2);
      expect(calls.first, contains('lightImpact'));
      expect(calls.last, contains('selectionClick'));
    });

    testWidgets('NxPressable with haptic ticks once after a normal tap', (tester) async {
      listenForHaptics(tester);
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Center(
            child: NxPressable(haptic: NxHaptic.light, child: ColoredBox(key: Key('target'), color: Colors.red, child: SizedBox(width: 120, height: 60))),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('target')));
      await tester.pump();
      expect(calls.length, 1);
      expect(calls.single, contains('lightImpact'));
    });

    testWidgets('NxPressable without haptic stays silent', (tester) async {
      listenForHaptics(tester);
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Center(child: NxPressable(child: ColoredBox(key: Key('target'), color: Colors.red, child: SizedBox(width: 120, height: 60)))),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('target')));
      await tester.pump();
      expect(calls, isEmpty);
    });

    testWidgets('NxPressable: a finger that slides away does not tick', (tester) async {
      listenForHaptics(tester);
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Center(
            child: NxPressable(haptic: NxHaptic.selection, child: ColoredBox(key: Key('target'), color: Colors.red, child: SizedBox(width: 120, height: 60))),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(tester.getCenter(find.byKey(const Key('target'))));
      await gesture.moveBy(const Offset(90, 0));
      await gesture.up();
      await tester.pump();
      expect(calls, isEmpty);
    });
  });

  group('NxRowSemantics: one label for the whole row', () {
    testWidgets('a labelled row is read once, its inner words are hidden', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: NxRowSemantics(
            label: 'Video 1: Clip',
            selected: true,
            onTap: () {},
            child: const Text('inner words'),
          ),
        ),
      ));
      expect(find.bySemanticsLabel('Video 1: Clip'), findsOneWidget);
      expect(find.bySemanticsLabel('inner words'), findsNothing);
      handle.dispose();
    });

    testWidgets('without a label the words inside are still read', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: NxRowSemantics(child: Text('visible words'))),
      ));
      expect(find.bySemanticsLabel('visible words'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('explicit excludeSemantics: false keeps the inner words next to the label', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: NxRowSemantics(label: 'Checking', excludeSemantics: false, child: Text('Check now')),
        ),
      ));
      expect(find.bySemanticsLabel(RegExp('Check now')), findsWidgets);
      handle.dispose();
    });
  });

  group('a button grows with a large font instead of cutting its label', () {
    testWidgets('NxButton is at least 52 high and taller when the label wraps', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Future<double> heightAt(double scale) async {
        await tester.pumpWidget(MaterialApp(
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 180,
                    child: NxButton(label: 'Download all selected videos now', onPressed: () {}),
                  ),
                ),
              ),
            ),
          ),
        ));
        await tester.pump();
        return tester.getSize(find.byType(FilledButton)).height;
      }

      final normal = await heightAt(1.0);
      expect(normal, greaterThanOrEqualTo(52));
      final large = await heightAt(2.0);
      expect(large, greaterThan(normal));
      expect(tester.takeException(), isNull);
    });
  });

  group('picture grid follows the screen width', () {
    test('a phone keeps 3 across', () {
      expect(imageGridColumns(312), 3); // 360 wide phone, 24 px each side
      expect(imageGridColumns(363), 3); // 411 wide phone
    });

    test('a wider screen gets more columns, so tiles keep their size', () {
      expect(imageGridColumns(552), 4); // 600 wide
      expect(imageGridColumns(752), 6); // 800 wide
      expect(imageGridColumns(552) > imageGridColumns(312), isTrue);
    });

    test('never fewer than one column', () {
      expect(imageGridColumns(0), 1);
      expect(imageGridColumns(40), 1);
    });
  });
}
