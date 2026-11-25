import 'package:material_ui/material_ui.dart';

import '../../core/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'nx_brand_mark.dart';

/// App-open animation. Plays once per app launch on top of the whole app, then removes itself.
/// The Android launch screen already uses the same background color, so the hand-off is seamless.
///
/// To change it: edit [_total] (length) and the Interval values in [build].
class NxSplash extends StatefulWidget {
  const NxSplash({super.key});

  /// Makes sure it plays only once per launch, even if the parent rebuilds.
  static bool _played = false;

  @override
  State<NxSplash> createState() => _NxSplashState();
}

class _NxSplashState extends State<NxSplash> with SingleTickerProviderStateMixin {
  static const _total = Duration(milliseconds: 2000);

  late final AnimationController _c;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: _total);
    if (NxSplash._played) {
      _done = true;
      return;
    }
    NxSplash._played = true;
    _c.forward().whenComplete(() {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Animation<double> _step(double begin, double end, [Curve curve = Curves.easeOutCubic]) {
    return CurvedAnimation(parent: _c, curve: Interval(begin, end, curve: curve));
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return const SizedBox.shrink();

    final glow = _step(0.0, 0.5);
    final logo = _step(0.05, 0.5, Curves.easeOutBack);
    final logoFade = _step(0.05, 0.35);
    final name = _step(0.35, 0.65);
    final bar = _step(0.40, 0.82, Curves.easeInOut);
    final exit = _step(0.85, 1.0, Curves.easeIn);

    return Positioned.fill(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final leaving = exit.value;
          return AbsorbPointer(
            absorbing: _c.value < 0.95,
            child: Opacity(
              opacity: 1 - leaving,
              child: Material(
                color: AppColors.bg,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 240,
                        height: 240,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Opacity(
                              opacity: glow.value,
                              child: Container(
                                width: 240,
                                height: 240,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [AppColors.lime.withAlpha(0x40), AppColors.lime.withAlpha(0)],
                                  ),
                                ),
                              ),
                            ),
                            Opacity(
                              opacity: logoFade.value,
                              child: Transform.scale(
                                scale: (0.6 + 0.4 * logo.value) * (1 + 0.05 * leaving),
                                child: const NxBrandMark(size: 96),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Opacity(
                        opacity: name.value,
                        child: Transform.translate(
                          offset: Offset(0, (1 - name.value) * 12),
                          child: Text(
                            AppConfig.appName,
                            style: AppText.title.copyWith(fontSize: 30, letterSpacing: -0.6),
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      Opacity(
                        opacity: name.value,
                        child: Container(
                          width: 56,
                          height: 3,
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(2),
                          ),
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: bar.value,
                            child: Container(
                              decoration: BoxDecoration(
                                color: AppColors.lime,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
