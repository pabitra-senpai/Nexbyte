import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// One shared clock, so every backdrop on screen drifts in perfect sync
/// (for example while a page slides over another one).
final Stopwatch _clock = Stopwatch()..start();
const _periodSeconds = 28.0;

bool get _underTest {
  try {
    return Platform.environment.containsKey('FLUTTER_TEST');
  } catch (_) {
    return false;
  }
}

/// The glow stands still while something else moves (a scroll, a tab change), so the phone's
/// work in those frames goes to the thing the person is touching. It drifts once in 28 seconds,
/// so a pause of a fraction of a second cannot be seen. The clock stops with it, so the glow
/// carries on from the same place and never jumps.
class BackdropMotion {
  BackdropMotion._();

  static final ValueNotifier<bool> paused = ValueNotifier<bool>(false);
  static Timer? _timer;
  static DateTime _until = DateTime.fromMillisecondsSinceEpoch(0);

  /// Pauses the glow for [d] (a later call can only make the pause longer).
  static void pauseFor(Duration d) {
    if (_underTest) return;
    final end = DateTime.now().add(d);
    if (end.isAfter(_until)) _until = end;
    if (!paused.value) {
      _clock.stop();
      paused.value = true;
    }
    _timer?.cancel();
    _timer = Timer(_until.difference(DateTime.now()), () {
      _timer = null;
      _clock.start();
      paused.value = false;
    });
  }
}

/// Animated gradient background with a page on top of it.
/// The page's Scaffold must be transparent to let the gradient show.
class NxBackdropPage extends StatelessWidget {
  const NxBackdropPage({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const Positioned.fill(child: RepaintBoundary(child: NxBackdrop())),
        child,
      ],
    );
  }
}

/// Slowly drifting lime and teal glows on the dark base color.
class NxBackdrop extends StatefulWidget {
  const NxBackdrop({super.key});

  @override
  State<NxBackdrop> createState() => _NxBackdropState();
}

class _NxBackdropState extends State<NxBackdrop> with SingleTickerProviderStateMixin {
  final _phase = ValueNotifier<double>(0);
  Ticker? _ticker;

  /// Fixed under test: the shared stopwatch would start the glow at a slightly different
  /// place in every run, which no golden screenshot could match.
  double _now() => _underTest ? 0.0 : (_clock.elapsedMicroseconds / 1e6 / _periodSeconds) % 1.0;

  /// The glow drifts once in 28 seconds, so 30 frames a second look the same as 60 but
  /// repaint the background (and every frosted card on top of it) half as often.
  int _lastPaintMs = -1000;

  bool _reduce = false;

  @override
  void initState() {
    super.initState();
    BackdropMotion.paused.addListener(_syncTicker);
    _phase.value = _now();
    _ticker = createTicker((_) {
      final ms = _clock.elapsedMilliseconds;
      if (ms - _lastPaintMs < 30) return;
      _lastPaintMs = ms;
      _phase.value = _now();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    _syncTicker();
  }

  /// Runs only when nothing else is moving and animations are on.
  void _syncTicker() {
    final ticker = _ticker;
    if (ticker == null) return;
    if (_reduce || _underTest || BackdropMotion.paused.value) {
      if (ticker.isActive) ticker.stop();
    } else if (!ticker.isActive) {
      ticker.start();
    }
  }

  @override
  void dispose() {
    BackdropMotion.paused.removeListener(_syncTicker);
    _ticker?.dispose();
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _BackdropPainter(_phase, AppColors.brightness), size: Size.infinite);
  }
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.phase, this.brightness) : super(repaint: phase);

  final ValueNotifier<double> phase;

  /// Only here so the background is repainted when the theme changes (it also holds still
  /// when animations are off).
  final Brightness brightness;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.bg);
    final t = phase.value * 2 * math.pi;
    final w = size.width;
    final h = size.height;
    final r = math.max(w, h);
    final glow = AppColors.glow;

    // Dark only: a soft light from the top centre, so the page fades from dark grey to black.
    if (brightness == Brightness.dark) {
      _glow(canvas, size, Offset(w * 0.5, -h * 0.02), r * 0.85, const Color(0x1AFFFFFF));
    }
    _glow(canvas, size, Offset(w * (0.92 + 0.10 * math.sin(t)), h * (0.06 + 0.05 * math.cos(t))), r * 0.75, glow[0]);
    _glow(canvas, size, Offset(w * (0.08 + 0.12 * math.cos(t)), h * (0.96 + 0.04 * math.sin(t))), r * 0.80, glow[1]);
    _glow(canvas, size, Offset(w * (0.50 + 0.30 * math.sin(2 * t + 1)), h * (0.50 + 0.18 * math.cos(t + 2))), r * 0.55, glow[2]);
    _glow(canvas, size, Offset(w * (0.80 + 0.10 * math.cos(t + 1)), h * (0.58 + 0.10 * math.sin(t + 2))), r * 0.50, glow[3]);
  }

  void _glow(Canvas canvas, Size size, Offset center, double radius, Color color) {
    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..shader = RadialGradient(colors: [color, color.withAlpha(0)]).createShader(rect);
    // Outside the circle the gradient is fully transparent, so only its own square is filled.
    final visible = rect.intersect(Offset.zero & size);
    if (visible.isEmpty) return;
    canvas.drawRect(visible, paint);
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.phase != phase || old.brightness != brightness;
}
