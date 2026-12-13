import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/shared/widgets/nx_glass.dart';

/// UI/UX checklist M-17: with the solid look nothing blurs, not even a floating glass surface.

void main() {
  testWidgets('M-17: the solid surface has no blur pass', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: NxGlass(blur: 20, lifted: true, child: Text('bar'))),
    ));
    expect(find.byType(BackdropFilter), findsNothing);
    expect(NxGlass.overMediaFill, const Color(0xFF0D0D0F));
  });
}
