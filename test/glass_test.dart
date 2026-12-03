import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/core/messenger.dart';
import 'package:nexbyte/shared/widgets/nx_confirm_dialog.dart';
import 'package:nexbyte/shared/widgets/nx_glass.dart';

Widget _host(Widget child) =>
    MaterialApp(scaffoldMessengerKey: rootMessengerKey, home: Scaffold(body: Center(child: child)));

void main() {
  // The default look is solid. The tests of the glass look switch it on for their own duration.
  void useLiquid(WidgetTester t) {
    NxGlass.liquid = true;
    addTearDown(() => NxGlass.liquid = false);
  }

  group('NxGlass solid (the default)', () {
    testWidgets('has no blur pass and no see-through gradient, also when lifted', (t) async {
      await t.pumpWidget(_host(const NxGlass(blur: 14, lifted: true, child: Text('bar'))));
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('bar'), findsOneWidget);
      final boxes = t
          .widgetList<Container>(find.descendant(of: find.byType(NxGlass), matching: find.byType(Container)))
          .map((c) => c.decoration)
          .whereType<BoxDecoration>();
      expect(boxes.any((d) => d.gradient != null), isFalse);
    });

    testWidgets('a surface over media is an opaque dark one', (t) async {
      await t.pumpWidget(_host(const NxGlass(tint: NxGlass.overMedia, child: Text('x'))));
      final d = t
          .widgetList<Container>(find.descendant(of: find.byType(NxGlass), matching: find.byType(Container)))
          .map((c) => c.decoration)
          .whereType<BoxDecoration>()
          .first;
      expect(d.color, const Color(0xFF0D0D0F));
    });
  });

  group('NxGlass lifted', () {
    testWidgets('a lifted surface still has exactly one blur pass (liquid look)', (t) async {
      useLiquid(t);
      await t.pumpWidget(_host(const NxGlass(blur: 14, lifted: true, child: Text('bar'))));
      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(find.text('bar'), findsOneWidget);
    });

    testWidgets('lifted without blur adds no blur pass, and a dark tint can be set', (t) async {
      useLiquid(t);
      await t.pumpWidget(_host(const NxGlass(blur: 0, lifted: true, tint: NxGlass.overMedia, child: Text('x'))));
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('x'), findsOneWidget);
    });
  });

  group('toasts are liquid glass', () {
    testWidgets('showToast shows its text on one glass pill', (t) async {
      await t.pumpWidget(_host(const SizedBox()));
      showToast('Saved');
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Saved'), findsOneWidget);
      expect(find.byType(NxGlass), findsOneWidget);
      await t.pumpWidget(const SizedBox()); // removes the snackbar and its timer
    });

    testWidgets('the Undo toast keeps a tappable Undo action inside the glass', (t) async {
      var undone = false;
      await t.pumpWidget(_host(const SizedBox()));
      showUndoToast('Canceled', () => undone = true, undoWindow: const Duration(seconds: 6));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Undo'), findsOneWidget);
      expect(find.ancestor(of: find.text('Undo'), matching: find.byType(NxGlass)), findsOneWidget);
      await t.tap(find.text('Undo'));
      expect(undone, isTrue);
      await t.pumpWidget(const SizedBox());
    });
  });

  group('confirm popup', () {
    testWidgets('is a popup, and answers true on confirm and false on cancel', (t) async {
      bool? result;
      await t.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  result = await showNxConfirm(context,
                      title: 'Remove it?', message: 'This cannot be undone.', confirmLabel: 'Remove', destructive: true);
                },
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ));

      await t.tap(find.text('go'));
      await t.pumpAndSettle();
      expect(find.text('Remove it?'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
      await t.tap(find.text('Remove'));
      await t.pumpAndSettle();
      expect(result, isTrue);

      await t.tap(find.text('go'));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(result, isFalse);
    });
  });
}
