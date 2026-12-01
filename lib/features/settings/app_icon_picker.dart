import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../shared/widgets/nx_app_icon.dart';
import 'app_icon.dart';

/// Content of the "App icon" popup: the icons in a grid, the current one has a ring.
/// Tapping one pops the popup with its id.
class AppIconPicker extends StatelessWidget {
  const AppIconPicker({super.key, required this.selected});

  final String selected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('App icon', style: AppText.itemTitle),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.82,
            children: [
              for (final c in appIconChoices) _Tile(choice: c, selected: c.id == selected),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Changes the icon on your home screen. It can take a few seconds, and some phones restart the app.',
            style: AppText.metaSmall,
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.choice, required this.selected});

  final AppIconChoice choice;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${choice.label} icon',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).pop(choice.id),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: selected ? AppColors.lime : Colors.transparent, width: 2),
              ),
              child: NxAppIcon(choice: choice),
            ),
            const SizedBox(height: 6),
            Text(
              choice.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppText.metaSmall.copyWith(
                color: selected ? AppColors.text : AppColors.muted,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
