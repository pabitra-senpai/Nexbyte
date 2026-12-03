import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_text.dart';

/// Standard tab screen: safe area, 24px side padding, 28px title.
class ScreenScaffold extends StatelessWidget {
  const ScreenScaffold({
    super.key,
    required this.title,
    required this.children,
    this.keyboardDismissBehavior = ScrollViewKeyboardDismissBehavior.manual,
  });

  final String title;
  final List<Widget> children;

  /// What dragging the list does to an open keyboard. [ScrollViewKeyboardDismissBehavior.onDrag]
  /// for screens with a search field.
  final ScrollViewKeyboardDismissBehavior keyboardDismissBehavior;

  @override
  Widget build(BuildContext context) {
    // top: false = the page scrolls up under the status bar, where the glass strip (NxTopGlass)
    // blurs it. The status bar height is added to the padding instead, so nothing moves at rest.
    // bottom: false = the list runs behind the glass navigation bar; its bottom padding below
    // carries the bar's height instead, so the last item can still scroll clear of it.
    final inset = MediaQuery.paddingOf(context);
    return SafeArea(
      top: false,
      bottom: false,
      child: ListView(
        keyboardDismissBehavior: keyboardDismissBehavior,
        padding: EdgeInsets.fromLTRB(24, 16 + inset.top, 24, 24 + inset.bottom),
        children: [
          Text(title, style: AppText.title),
          const SizedBox(height: 24),
          ...children,
        ],
      ),
    );
  }
}
