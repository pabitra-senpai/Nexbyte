import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/data/platforms/platform_registry.dart';
import 'package:nexbyte/shared/widgets/brand_icons_data.dart';
import 'package:nexbyte/shared/widgets/nx_platform_icon.dart';

void main() {
  // The generic fallback is not a listed site and has no logo of its own, so only `listed` is checked.
  test('every listed site has a logo', () {
    for (final h in platformRegistry.listed) {
      expect(brandPath(h.id), isNotNull, reason: '${h.id} has no logo');
    }
    expect(platformRegistry.listed.length, 15);
  });

  test('logo data is well formed and stays on the 24 x 24 grid', () {
    for (final h in platformRegistry.listed) {
      final d = brandPath(h.id)!;
      var i = 0;
      var first = true;
      while (i < d.length) {
        final op = d[i].toInt();
        final n = switch (op) { 0 => 3, 1 => 3, 2 => 7, 3 => 1, _ => -1 };
        expect(n, isNot(-1), reason: '${h.id}: bad op $op at $i');
        expect(i + n <= d.length, isTrue, reason: '${h.id}: cut short at $i');
        if (first) expect(op, 0, reason: '${h.id} must start with a move');
        first = false;
        for (var j = 1; j < n; j++) {
          expect(d[i + j].isFinite, isTrue);
          expect(d[i + j], inInclusiveRange(-1, 25), reason: '${h.id}: ${d[i + j]} is off the grid');
        }
        i += n;
      }
    }
  });

  testWidgets('every logo draws without errors', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Wrap(
            children: [
              for (final h in platformRegistry.listed)
                NxPlatformIcon(platformId: h.id, fallbackLabel: h.displayName, size: 48),
              const NxPlatformIcon(platformId: 'unknown-site', fallbackLabel: 'Zed', size: 48),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(NxPlatformIcon), findsNWidgets(16));
    expect(find.text('Z'), findsOneWidget); // unknown id still falls back to its first letter
  });
}
