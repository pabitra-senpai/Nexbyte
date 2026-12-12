import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/core/app_config.dart';
import 'package:nexbyte/core/theme/app_text.dart';
import 'package:nexbyte/shared/widgets/widgets.dart';

/// UI/UX checklist Low items: L-07 (version fallback), L-20 (empty state title token).

void main() {
  test('L-07: the fallback version is not older than the pubspec base version', () {
    expect(AppConfig.fallbackVersion, startsWith('1.1.'));
  });

  testWidgets('L-20: the empty state title uses the shared title style', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: NxEmptyState(icon: Icons.inbox_rounded, title: 'Nothing here', subtitle: 'Add a link'),
      ),
    ));
    final text = tester.widget<Text>(find.text('Nothing here'));
    expect(text.style?.fontSize, AppText.itemTitle.fontSize);
  });
}
