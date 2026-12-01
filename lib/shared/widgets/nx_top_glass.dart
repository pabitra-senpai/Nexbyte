import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import 'nx_glass.dart';

/// Solid look (the default, see [NxGlass.liquid]): once the page has scrolled, a solid strip in the
/// page's own color appears behind the clock and icons, so the content never runs into them.
/// Nothing is drawn while the page is at the top. The rest of this comment describes the liquid look.
///
/// A soft fade over the status bar. The four tab screens scroll UNDER it: nothing shows while a
/// page is at the top, and as soon as the content moves up beneath the clock a dark veil fades in
/// along the top edge, so the clock and icons stay readable and the content melts away under them.
///
/// It is only a color gradient: no blur. A blur always ends somewhere, and that end showed up as a
/// hard line across the page. A gradient that eases out along a smooth curve has no such edge, and
/// it costs the phone almost nothing (no off-screen blur pass).
///
/// It listens to the vertical scrolling of whatever tab is on screen. Each tab keeps its own
/// scroll position, so the amount is remembered per [index] and restored when the tab returns.
class NxTopGlass extends StatefulWidget {
  const NxTopGlass({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  /// Pixels of scrolling until the glass is fully there.
  static const double ramp = 28;

  /// How far the glass reaches below the status bar before it has dissolved completely.
  static const double fadeHeight = 30;

  @override
  State<NxTopGlass> createState() => _NxTopGlassState();
}

class _NxTopGlassState extends State<NxTopGlass> {
  final Map<int, double> _byTab = {};
  final ValueNotifier<double> _amount = ValueNotifier<double>(0);
  double _pending = 0;
  bool _scheduled = false;

  @override
  void didUpdateWidget(NxTopGlass old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) _set(_byTab[widget.index] ?? 0);
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false; // the site carousel on Home moves sideways
    final t = (n.metrics.pixels / NxTopGlass.ramp).clamp(0.0, 1.0).toDouble();
    _byTab[widget.index] = t;
    _set(t);
    return false;
  }

  /// Applied after the frame, so a notification that arrives while the page is being laid out
  /// can never ask the strip to rebuild in the middle of that.
  void _set(double t) {
    _pending = t;
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) _amount.value = _pending;
    });
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final height = top + (NxGlass.liquid ? NxTopGlass.fadeHeight : 0);
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: Stack(
        children: [
          Positioned.fill(child: widget.child),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: height,
            child: IgnorePointer(
              child: ValueListenableBuilder<double>(
                valueListenable: _amount,
                builder: (context, t, _) => _strip(t, top, height),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _strip(double t, double top, double height) {
    if (t <= 0) return const SizedBox.shrink(); // nothing at all while the page is at the top
    if (!NxGlass.liquid) {
      return DecoratedBox(
        key: const ValueKey('nx-top-glass-veil'),
        decoration: BoxDecoration(color: AppColors.bg.withAlpha((t * 255).round())),
      );
    }
    final dark = AppColors.brightness == Brightness.dark;
    // The page's base color; only the alpha changes along the strip.
    final r = dark ? 0x0C : 0xF8;
    final g = dark ? 0x10 : 0xFA;
    final b = dark ? 0x15 : 0xFC;
    Color veil(double alpha) => Color.fromARGB((alpha * t * 255).round(), r, g, b);

    // The veil stays dense behind the clock and icons, then eases out to nothing. The curve
    // (smootherstep) has no visible start or end, so the eye finds no line where it stops.
    const dense = 0.88;
    const steps = 16;
    final hold = (top * 0.7 / height).clamp(0.0, 0.9).toDouble();
    final colors = <Color>[veil(dense), veil(dense)];
    final stops = <double>[0.0, hold];
    for (var i = 1; i <= steps; i++) {
      final x = i / steps;
      final k = x * x * x * (x * (x * 6 - 15) + 10);
      colors.add(veil(dense * (1 - k)));
      stops.add(hold + (1 - hold) * x);
    }

    return DecoratedBox(
      key: const ValueKey('nx-top-glass-veil'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
          stops: stops,
        ),
      ),
    );
  }
}
