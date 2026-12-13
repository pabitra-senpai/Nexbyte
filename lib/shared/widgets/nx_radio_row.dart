import 'package:material_ui/material_ui.dart';
import 'nx_pressable.dart';
import 'nx_semantics.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/motion.dart';

/// Row used in quality lists. Put several inside an NxCard; set
/// `showDivider: false` on the last one.
class NxRadioRow extends StatelessWidget {
  const NxRadioRow({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.tag,
    this.showDivider = true,
  });

  final String label;
  final String? tag;
  final bool selected;
  final VoidCallback onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return NxRowSemantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: selected,
      label: tag == null ? label : '$label, $tag',
      excludeSemantics: true,
      child: NxPressable(
        scale: 0.985,
        child: InkWell(
        onTap: () {
          if (!selected) nxHaptic(NxHaptic.selection);
          onTap();
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            border: showDivider ? Border(bottom: BorderSide(color: AppColors.border)) : null,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: label, style: AppText.body.copyWith(color: selected ? AppColors.text : AppColors.muted)),
                  if (tag != null)
                    TextSpan(text: '  $tag', style: AppText.chip.copyWith(color: AppColors.lime, fontSize: AppText.small)),
                ])),
              ),
              AnimatedContainer(
                duration: nxMotion(context, NxMotion.quick),
                curve: NxMotion.enter,
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? AppColors.lime : AppColors.radioOff,
                    width: selected ? 6 : 2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
