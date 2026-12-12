import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/shared/widgets/nx_language_sheet.dart';
import 'package:nexbyte/shared/widgets/widgets.dart';

/// UI/UX checklist M-10: one mark for "picked" when several can be picked.

void main() {
  testWidgets('NxSelectMark shows a check only when picked', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Column(children: [NxSelectMark(selected: true), NxSelectMark(selected: false)]),
      ),
    ));
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(find.byType(NxSelectMark), findsNWidgets(2));
  });

  testWidgets('M-10: the language popup uses the same mark and still toggles', (tester) async {
    Set<String>? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await showLanguageSheet(
            context,
            title: 'Languages',
            options: const [('en', 'English'), ('bn', 'Bengali')],
            selected: const {'en'},
          ),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byType(NxSelectMark), findsNWidgets(2));
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(find.byIcon(Icons.check_box_rounded), findsNothing);

    await tester.tap(find.text('Bengali'));
    await tester.pump();
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(result, {'en', 'bn'});
  });
}
