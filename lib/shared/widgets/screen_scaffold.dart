import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_text.dart';

/// Standard tab screen: safe area, 24px side padding, 28px title.
class ScreenScaffold extends StatelessWidget {
  const ScreenScaffold({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        children: [
          Text(title, style: AppText.title),
          const SizedBox(height: 24),
          ...children,
        ],
      ),
    );
  }
}
