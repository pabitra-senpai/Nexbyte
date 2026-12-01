import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';

/// App-open animation ("Draw"). Plays once per app launch on top of the whole app, then removes itself.
/// The ring badge traces itself in, then the "n" and its arrow, then the name fades up.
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
  static const _total = Duration(milliseconds: 2400);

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

    final glow = _step(0.0, 0.45);
    final ring = _step(0.0, 0.375, Curves.easeOut);
    final body = _step(0.29, 0.625, Curves.easeInOut);
    final head = _step(0.583, 0.75, Curves.easeOut);
    final name = _step(0.667, 0.875);
    final exit = _step(0.90, 1.0, Curves.easeIn);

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
                                    colors: [AppColors.lime.withAlpha(0x30), AppColors.lime.withAlpha(0)],
                                  ),
                                ),
                              ),
                            ),
                            Transform.scale(
                              scale: 1 + 0.05 * leaving,
                              child: Semantics(
                                image: true,
                                label: AppConfig.appName,
                                child: CustomPaint(
                                  size: const Size(150, 150),
                                  painter: _BadgePainter(
                                    color: AppColors.lime,
                                    ring: ring.value,
                                    body: body.value,
                                    head: head.value,
                                  ),
                                ),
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

/// Draws the ring badge (ring + "n" turning into a download arrow) on a 512-unit grid,
/// each part drawn up to its own progress value (0 = nothing, 1 = complete).
class _BadgePainter extends CustomPainter {
  const _BadgePainter({required this.color, required this.ring, required this.body, required this.head});

  final Color color;
  final double ring, body, head;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 512;
    canvas.scale(s);

    if (ring > 0) {
      final p = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14;
      canvas.drawArc(
        Rect.fromCircle(center: const Offset(256, 256), radius: 182),
        -math.pi / 2,
        2 * math.pi * ring,
        false,
        p,
      );
    }

    canvas.translate(256, 256);
    canvas.scale(0.78);
    canvas.translate(-256, -250);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 46
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (body > 0) {
      final path = Path()
        ..moveTo(155, 345)
        ..lineTo(155, 190)
        ..quadraticBezierTo(155, 160, 190, 160)
        ..lineTo(255, 160)
        ..quadraticBezierTo(300, 160, 300, 205)
        ..lineTo(300, 300);
      final m = path.computeMetrics().first;
      canvas.drawPath(m.extractPath(0, m.length * body), stroke);
    }

    if (head > 0) {
      final path = Path()
        ..moveTo(240, 270)
        ..lineTo(300, 330)
        ..lineTo(360, 270);
      final m = path.computeMetrics().first;
      canvas.drawPath(m.extractPath(0, m.length * head), stroke);
    }
  }

  @override
  bool shouldRepaint(_BadgePainter old) =>
      old.color != color || old.ring != ring || old.body != body || old.head != head;
}
