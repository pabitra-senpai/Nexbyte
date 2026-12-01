import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/shared/widgets/nx_glass.dart';
import 'package:nexbyte/shared/widgets/nx_top_glass.dart';

Widget _host(int index, {ScrollController? controller, Axis axis = Axis.vertical}) => MaterialApp(
      home: Scaffold(
        body: NxTopGlass(
          index: index,
          child: ListView(
            controller: controller,
            scrollDirection: axis,
            children: [for (var i = 0; i < 40; i++) SizedBox(width: 200, height: 80, child: Text('row $i'))],
          ),
        ),
      ),
    );

final _veil = find.byKey(const ValueKey('nx-top-glass-veil'));

void main() {
  testWidgets('nothing is drawn while the page is at the top', (t) async {
    await t.pumpWidget(_host(0));
    expect(_veil, findsNothing);
  });

  testWidgets('scrolling up fades the glass in, and back at the top it is gone', (t) async {
    final c = ScrollController();
    await t.pumpWidget(_host(0, controller: c));
    c.jumpTo(120);
    await t.pump();
    await t.pump();
    expect(_veil, findsOneWidget);
    c.jumpTo(0);
    await t.pump();
    await t.pump();
    expect(_veil, findsNothing);
  });

  testWidgets('sideways scrolling (the site carousel) does not trigger it', (t) async {
    final c = ScrollController();
    await t.pumpWidget(_host(0, controller: c, axis: Axis.horizontal));
    c.jumpTo(300);
    await t.pump();
    await t.pump();
    expect(_veil, findsNothing);
  });

  testWidgets('each tab keeps its own amount when the tab changes', (t) async {
    final c = ScrollController();
    await t.pumpWidget(_host(0, controller: c));
    c.jumpTo(120);
    await t.pump();
    await t.pump();
    expect(_veil, findsOneWidget);

    // Another tab that was never scrolled: no glass.
    await t.pumpWidget(_host(1));
    await t.pump();
    await t.pump();
    expect(_veil, findsNothing);
  });

  testWidgets('the strip has no edge line: it only fades out', (t) async {
    final c = ScrollController();
    await t.pumpWidget(_host(0, controller: c));
    c.jumpTo(120);
    await t.pump();
    await t.pump();
    final decorated = t.widgetList<DecoratedBox>(find.byType(DecoratedBox)).map((d) => d.decoration);
    final hasBorder = decorated.any((d) => d is BoxDecoration && d.border != null);
    expect(hasBorder, isFalse);
  });

  testWidgets('the fade is a plain gradient: no blur pass at all', (t) async {
    final c = ScrollController();
    await t.pumpWidget(_host(0, controller: c));
    c.jumpTo(120);
    await t.pump();
    await t.pump();
    expect(_veil, findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('liquid look: the fade is a gradient veil and still has no blur', (t) async {
    NxGlass.liquid = true;
    addTearDown(() => NxGlass.liquid = false);
    final c = ScrollController();
    await t.pumpWidget(_host(0, controller: c));
    c.jumpTo(120);
    await t.pump();
    await t.pump();
    final veil = t.widget<DecoratedBox>(_veil);
    expect((veil.decoration as BoxDecoration).gradient, isNotNull);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('solid look: the strip behind the clock is one plain color', (t) async {
    final c = ScrollController();
    await t.pumpWidget(_host(0, controller: c));
    c.jumpTo(120);
    await t.pump();
    await t.pump();
    final veil = t.widget<DecoratedBox>(_veil);
    final d = veil.decoration as BoxDecoration;
    expect(d.gradient, isNull);
    expect(d.color, isNotNull);
  });
}
