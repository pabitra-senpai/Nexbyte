import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';

class NxEmptyState extends StatelessWidget {
  const NxEmptyState({super.key, required this.icon, required this.title, required this.subtitle});

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 64),
      child: Column(
        children: [
          Icon(icon, size: 40, color: AppColors.muted),
          const SizedBox(height: 16),
          Text(title, style: AppText.bodyStrong),
          const SizedBox(height: 4),
          Text(subtitle, style: AppText.meta, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
