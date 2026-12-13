import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text.dart';
import 'nx_glass.dart';
import 'nx_pressable.dart';
import 'nx_semantics.dart';

/// Pill chip. `active` = lime fill. `onTap` null = display only.
class NxChip extends StatelessWidget {
  const NxChip({super.key, required this.label, this.active = false, this.muted = false, this.onTap});

  final String label;
  final bool active;
  final bool muted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = active ? AppColors.onLime : (muted ? AppColors.muted : AppColors.text);
    // minHeight, not height: with a large system font the label grows and the pill grows with it.
    final pill = Container(
      constraints: const BoxConstraints(minHeight: 34),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: active ? AppColors.lime : (NxGlass.liquid ? null : AppColors.surface),
        // Not selected = a solid surface (or, in the liquid look, a light glass tint without blur:
        // there can be many chips on a page).
        gradient: (active || !NxGlass.liquid)
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.glassTop, AppColors.glassBottom],
              ),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: active ? AppColors.lime : AppColors.border, width: 0.5),
      ),
      child: Center(widthFactor: 1, child: Text(label, style: AppText.chip.copyWith(color: fg))),
    );
    if (onTap == null) return pill;
    return NxRowSemantics(
      button: true,
      selected: active,
      child: NxPressable(child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(widthFactor: 1, child: pill),
        ),
      )),
    );
  }
}
