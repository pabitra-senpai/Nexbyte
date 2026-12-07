import 'package:material_ui/material_ui.dart';

import '../../core/motion.dart';
import '../../core/theme/app_colors.dart';

/// A soft light that sweeps across [child] while something is loading (a skeleton).
///
/// It is meant to be put on top of a placeholder that is already there (for example a
/// thumbnail's icon tile), so the layout never changes when the real content arrives.
///
///  * It sweeps a few times and then stops, so a picture that never comes does not keep the
///    screen animating (battery) for ever.
///  * With "Remove animations" it does not move at all.
class NxShimmer extends StatefulWidget {
  const NxShimmer({super.key, required this.child, this.sweeps = 3});

  final Widget child;

  /// How many times the light crosses before it rests.
  final int sweeps;

  @override
  State<NxShimmer> createState() => _NxShimmerState();
}

class _NxShimmerState extends State<NxShimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  int _done = 0;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && ++_done < widget.sweeps && mounted) _c.forward(from: 0);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating && _done < widget.sweeps) {
      _c.forward(from: _c.value >= 1 ? 0 : _c.value);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    final light = AppColors.text.withAlpha(22);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (context, _) => DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [light.withAlpha(0), light, light.withAlpha(0)],
                        stops: const [0.3, 0.5, 0.7],
                        transform: _Slide(-1 + 2 * _c.value),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Slide extends GradientTransform {
  const _Slide(this.percent);

  final double percent;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * percent, 0, 0);
}
