import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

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
  const NxBackdrop({super.key, this.active = true});

  /// false while a full-screen page covers this one (a pushed page with its own backdrop, or
  /// the player over its black screen): the glow holds still and paints nothing, so the hidden
  /// backdrop does not take a frame from the page that is on screen.
  final bool active;

  @override
  State<NxBackdrop> createState() => _NxBackdropState();
}

class _NxBackdropState extends State<NxBackdrop> with WidgetsBindingObserver {
  final _phase = ValueNotifier<double>(0);
  Timer? _timer;

  /// The glow drifts once in 28 seconds, so it only needs a few pictures a second: a soft
  /// light moving a fraction of a pixel per tick looks the same at 20 as at 60. A timer (not a
  /// ticker) means no frame is asked for between ticks, so the phone can rest its display and
  /// the backdrop is not painted again for nothing (it used to hold every vsync awake for a
  /// 33-paint-a-second drift that nobody touches).
  static const _tick = Duration(milliseconds: 50);

  /// Fixed under test: the shared stopwatch would start the glow at a slightly different
  /// place in every run, which no golden screenshot could match.
  double _now() => _underTest ? 0.0 : (_clock.elapsedMicroseconds / 1e6 / _periodSeconds) % 1.0;

  bool _reduce = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    BackdropMotion.paused.addListener(_syncTimer);
    _phase.value = _now();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    _syncTimer();
  }

  bool get _appVisible {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null ||
        (state != AppLifecycleState.paused && state != AppLifecycleState.hidden && state != AppLifecycleState.detached);
  }

  /// Runs only while the app is on screen, this backdrop is not covered (see [NxBackdrop.active]),
  /// animations are on and nothing else is moving (see [BackdropMotion.pauseFor]).
  void _syncTimer() {
    final want = !_reduce && !_underTest && widget.active && _appVisible && !BackdropMotion.paused.value;
    if (!want) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    _timer ??= Timer.periodic(_tick, (_) => _phase.value = _now());
  }

  @override
  void didUpdateWidget(NxBackdrop old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) _syncTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _syncTimer();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    BackdropMotion.paused.removeListener(_syncTimer);
    _timer?.cancel();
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
