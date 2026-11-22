import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// Surface card: radius 16, 1px border.
class NxCard extends StatelessWidget {
  const NxCard({super.key, required this.child, this.padding = EdgeInsets.zero});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface.withAlpha(0xE6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}
