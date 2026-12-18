import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/shared/widgets/nx_appear.dart';
import 'package:nexbyte/shared/widgets/nx_backdrop.dart';
import 'package:nexbyte/shared/widgets/nx_card.dart';
import 'package:nexbyte/shared/widgets/nx_glass.dart';

Widget host(Widget child) => MaterialApp(home: Scaffold(body: Center(child: child)));

void main() {
  group('frosted cards', () {
    testWidgets('a normal card has no blur pass of its own', (tester) async {
      await tester.pumpWidget(host(const NxCard(child: Text('card'))));
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('card'), findsOneWidget);
    });

    testWidgets('a card that floats over scrolling content can ask for the blur (liquid look)', (tester) async {
      NxGlass.liquid = true;
      addTearDown(() => NxGlass.liquid = false);
      await tester.pumpWidget(host(const NxCard(blur: 14, child: Text('bar'))));
      expect(find.byType(BackdropFilter), findsOneWidget);
    });

    testWidgets('solid cards never blur, even when a blur is asked for', (tester) async {
      await tester.pumpWidget(host(const NxCard(blur: 14, child: Text('bar'))));
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('many cards on one page add no blur passes', (tester) async {
      await tester.pumpWidget(host(Column(children: [for (var i = 0; i < 12; i++) NxCard(child: Text('c$i'))])));
      expect(find.byType(BackdropFilter), findsNothing);
    });
  });

  group('NxAppear', () {
    testWidgets('the first rows fade in', (tester) async {
      await tester.pumpWidget(host(const NxAppear(index: 0, child: Text('first'))));
      expect(find.byType(TweenAnimationBuilder<double>), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('first'), findsOneWidget);
    });

    testWidgets('rows built later (while scrolling) appear at once, without an off-screen layer', (tester) async {
      await tester.pumpWidget(host(const NxAppear(index: NxAppear.maxAnimated, child: Text('late'))));
      expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
      expect(find.text('late'), findsOneWidget);
    });
  });

  group('BackdropMotion', () {
    test('does nothing under test, so no timer is left behind', () {
      BackdropMotion.pauseFor(const Duration(milliseconds: 200));
      expect(BackdropMotion.paused.value, isFalse);
    });

    testWidgets('the backdrop asks for no frame of its own while nothing moves', (t) async {
      await t.pumpWidget(host(const NxBackdrop()));
      await t.pumpAndSettle();
      expect(t.binding.hasScheduledFrame, isFalse);
      expect(find.byType(BackdropFilter), findsNothing);
    });
  });
}
