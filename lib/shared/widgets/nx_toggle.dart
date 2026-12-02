import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/theme/app_colors.dart';

/// The app's switch: a round pill whose knob glides across and grows a little when it is on.
/// Same look as the rest of the rounded UI; gives a light haptic tick when it flips.
class NxToggle extends StatelessWidget {
  const NxToggle({super.key, required this.value, required this.onChanged, required this.label});

  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;

  static const double _trackWidth = 52;
  static const double _trackHeight = 30;

  @override
  Widget build(BuildContext context) {
    final d = nxMotion(context, 220);
    return Semantics(
      label: label,
      toggled: value,
      onTap: () => onChanged(!value),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(!value);
        },
        // 48 px high touch area around the 30 px track.
        child: SizedBox(
          width: _trackWidth + 4,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: d,
              curve: Curves.easeOutCubic,
              width: _trackWidth,
              height: _trackHeight,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: value ? AppColors.lime : AppColors.bg,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: value ? AppColors.lime : AppColors.border),
              ),
              child: AnimatedAlign(
                duration: d,
                curve: Curves.easeOutCubic,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: AnimatedContainer(
                  duration: d,
                  curve: Curves.easeOutCubic,
                  width: value ? 22 : 18,
                  height: value ? 22 : 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: value ? AppColors.onLime : AppColors.muted,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
