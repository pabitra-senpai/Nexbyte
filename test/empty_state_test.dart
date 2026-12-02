import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/shared/widgets/nx_empty_state.dart';

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: ListView(children: [child])));

void main() {
  testWidgets('shows the icon, title and text, and no button when no action is given', (tester) async {
    await tester.pumpWidget(_host(const NxEmptyState(
      icon: Icons.play_arrow_outlined,
      title: 'Nothing saved yet',
      subtitle: 'Finished downloads appear here.',
    )));
    expect(find.byIcon(Icons.play_arrow_outlined), findsOneWidget);
    expect(find.text('Nothing saved yet'), findsOneWidget);
    expect(find.text('Finished downloads appear here.'), findsOneWidget);
    expect(find.byType(InkWell), findsNothing);
  });

  testWidgets('the pill button is shown and calls its action', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(NxEmptyState(
      icon: Icons.arrow_circle_down_outlined,
      title: 'No downloads yet',
      subtitle: 'Paste a link on Home to start.',
      actionLabel: 'Paste a link',
      onAction: () => taps++,
    )));
    expect(find.text('Paste a link'), findsOneWidget);
    await tester.tap(find.text('Paste a link'));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('a label without an action shows no button', (tester) async {
    await tester.pumpWidget(_host(const NxEmptyState(
      icon: Icons.video_library_outlined,
      title: 'No matches',
      subtitle: 'Try another search or filter.',
      actionLabel: 'See downloads',
    )));
    expect(find.text('See downloads'), findsNothing);
  });
}
