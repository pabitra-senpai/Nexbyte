import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import 'nx_pressable.dart';

/// The app's switch, iOS style: a round pill whose white knob glides across.
/// Same look as the rest of the rounded UI; gives a light haptic tick when it flips.
class NxToggle extends StatelessWidget {
  const NxToggle({super.key, required this.value, required this.onChanged, required this.label});

  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;

  /// iOS switch: 51 x 31 track, 27 px white knob, green when on.
  static const double _trackWidth = 51;
  static const double _trackHeight = 31;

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
          nxHaptic(NxHaptic.selection);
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
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: value ? AppColors.success : AppColors.radioOff,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: AnimatedAlign(
                duration: d,
                curve: Curves.easeOutCubic,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: AnimatedContainer(
                  duration: d,
                  curve: Curves.easeOutCubic,
                  width: 27,
                  height: 27,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFFFFFFFF),
                    boxShadow: [BoxShadow(color: Color(0x40000000), blurRadius: 4, offset: Offset(0, 2))],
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
