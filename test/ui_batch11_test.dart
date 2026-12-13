import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/shared/widgets/widgets.dart';

/// UI/UX checklist L-04: a search field is announced with one name, not the label and the hint.

Future<void> _pump(WidgetTester tester, {String? label}) {
  return tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: NxSearchField(
        controller: TextEditingController(),
        hint: 'Search',
        semanticsLabel: label,
        onChanged: (_) {},
      ),
    ),
  ));
}

void main() {
  testWidgets('L-04: without an own label there is no extra labelled wrapper', (tester) async {
    await _pump(tester);
    final labelled = find.descendant(
      of: find.byType(NxSearchField),
      matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.label != null),
    );
    expect(labelled, findsNothing);
  });

  testWidgets('L-04: a different label is added once', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, label: 'Search saved files');
    expect(find.bySemanticsLabel(RegExp('Search saved files')), findsOneWidget);
    handle.dispose();
  });
}
