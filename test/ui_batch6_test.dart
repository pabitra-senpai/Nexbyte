import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/core/theme/app_colors.dart';
import 'package:nexbyte/shared/widgets/widgets.dart';

/// UI/UX checklist M-01 (one input fill) and M-02 (a `success` green token).

Color? _fillOf(WidgetTester tester, Finder inside) {
  final box = find
      .descendant(of: inside, matching: find.byType(Container))
      .evaluate()
      .map((e) => (e.widget as Container).decoration)
      .whereType<BoxDecoration>()
      .firstWhere((d) => d.color != null);
  return box.color;
}

void main() {
  tearDown(() => AppColors.use(Brightness.dark));

  for (final b in [Brightness.dark, Brightness.light]) {
    testWidgets('M-01: the search field uses the shared input fill (${b.name})', (tester) async {
      AppColors.use(b);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: NxSearchField(controller: TextEditingController(), hint: 'Search', onChanged: (_) {}),
        ),
      ));
      expect(_fillOf(tester, find.byType(NxSearchField)), AppColors.field);
    });

    testWidgets('M-02: the switch is green from the success token when on (${b.name})', (tester) async {
      AppColors.use(b);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: NxToggle(value: true, onChanged: (_) {}, label: 'Test')),
      ));
      await tester.pumpAndSettle();
      final colors = find
          .descendant(of: find.byType(NxToggle), matching: find.byType(AnimatedContainer))
          .evaluate()
          .map((e) => (e.widget as AnimatedContainer).decoration)
          .whereType<BoxDecoration>()
          .map((d) => d.color);
      expect(colors, contains(AppColors.success));
    });
  }
}
