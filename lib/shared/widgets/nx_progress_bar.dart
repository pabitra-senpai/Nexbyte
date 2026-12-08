import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/motion.dart';

/// 5px progress bar (iOS-like thin track). `value` is 0.0 – 1.0.
class NxProgressBar extends StatelessWidget {
  const NxProgressBar({super.key, required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    return Semantics(
      label: 'Progress',
      value: '${(v * 100).round()}%',
      child: Container(
        height: 5,
        decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(3)),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: v),
            duration: nxMotion(context, NxMotion.settle),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) => FractionallySizedBox(
              widthFactor: value.clamp(0.0, 1.0),
              child: Container(
                decoration: BoxDecoration(color: AppColors.lime, borderRadius: BorderRadius.circular(3)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
