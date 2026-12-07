import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/shared/widgets/nx_shimmer.dart';

Widget _host({bool reduce = false}) => MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
            child: const SizedBox(width: 80, height: 60, child: NxShimmer(child: Text('tile'))),
          ),
        ),
      ),
    );

void main() {
  testWidgets('the skeleton light stops by itself (no endless animation)', (t) async {
    await t.pumpWidget(_host());
    expect(find.text('tile'), findsOneWidget);
    await t.pumpAndSettle(); // would time out if the sweep never ended
    expect(find.text('tile'), findsOneWidget);
  });

  testWidgets('with Remove animations the child is shown alone', (t) async {
    await t.pumpWidget(_host(reduce: true));
    expect(find.text('tile'), findsOneWidget);
    expect(find.descendant(of: find.byType(NxShimmer), matching: find.byType(DecoratedBox)), findsNothing);
  });
}
