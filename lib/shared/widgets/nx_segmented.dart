import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text.dart';
import 'nx_pressable.dart';
import 'nx_semantics.dart';

/// Tab switcher (Video | Audio | Image). The lime pill slides to the chosen tab.
class NxSegmented extends StatelessWidget {
  const NxSegmented({super.key, required this.labels, required this.index, required this.onChanged});

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final n = labels.length;
    final d = nxMotion(context, 260);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.border),
      ),
      child: Stack(
        children: [
          // The moving pill sits behind the labels; the row below decides the size.
          Positioned.fill(
            child: AnimatedAlign(
              duration: d,
              curve: Curves.easeOutCubic,
              alignment: Alignment(n > 1 ? -1 + 2 * index / (n - 1) : 0, 0),
              child: FractionallySizedBox(
                widthFactor: 1 / n,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: AppColors.lime, borderRadius: BorderRadius.circular(AppRadius.pill)),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < n; i++)
                Expanded(
                  child: NxRowSemantics(
                    button: true,
                    selected: i == index,
                    excludeSemantics: true,
                    label: labels[i],
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: InkWell(
                        onTap: () {
                          if (i != index) nxHaptic(NxHaptic.selection);
                          onChanged(i);
                        },
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 44),
                          child: Center(
                            child: AnimatedDefaultTextStyle(
                              duration: d,
                              curve: Curves.easeOutCubic,
                              style: AppText.chip.copyWith(
                                fontSize: AppText.base,
                                fontWeight: FontWeight.w600,
                                color: i == index ? AppColors.onLime : AppColors.muted,
                              ),
                              child: Text(labels[i]),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
