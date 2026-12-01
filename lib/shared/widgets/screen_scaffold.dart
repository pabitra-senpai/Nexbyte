import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_text.dart';

/// Standard tab screen: safe area, 24px side padding, 28px title.
class ScreenScaffold extends StatelessWidget {
  const ScreenScaffold({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    // top: false = the page scrolls up under the status bar, where the glass strip (NxTopGlass)
    // blurs it. The status bar height is added to the padding instead, so nothing moves at rest.
    return SafeArea(
      top: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(24, 16 + MediaQuery.paddingOf(context).top, 24, 24),
        children: [
          Text(title, style: AppText.title),
          const SizedBox(height: 24),
          ...children,
        ],
      ),
    );
  }
}
