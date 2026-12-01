import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// A liquid-glass strip over the status bar. The four tab screens scroll UNDER it: nothing
/// shows while a page is at the top, and as soon as the content moves up beneath the clock the
/// strip fades in (blur and tint), like the bottom navigation bar.
///
/// The strip has no edge line. One blur sits behind the clock and the status icons, and its lower
/// edge is hidden under a dense tint. Below that the tint alone melts away over [fadeHeight] along
/// a smooth curve (no blur there, so no cut-off edge), and the page dissolves into view.
///
/// It listens to the vertical scrolling of whatever tab is on screen. Each tab keeps its own
/// scroll position, so the amount is remembered per [index] and restored when the tab returns.
///
/// The fade is done with the blur strength and the tint color, not with an Opacity widget:
/// a blur inside an Opacity would only see its own layer and show nothing.
class NxTopGlass extends StatefulWidget {
  const NxTopGlass({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  /// Pixels of scrolling until the glass is fully there.
  static const double ramp = 28;

  /// How far the glass reaches below the status bar before it has dissolved completely.
  static const double fadeHeight = 40;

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
    final height = top + NxTopGlass.fadeHeight;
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
    if (t <= 0) return const SizedBox.shrink(); // no blur pass at all while the page is at the top
    final dark = AppColors.brightness == Brightness.dark;
    // The page's base color; only the alpha changes along the strip.
    final r = dark ? 0x0C : 0xF8;
    final g = dark ? 0x10 : 0xFA;
    final b = dark ? 0x15 : 0xFC;
    Color tint(double alpha) => Color.fromARGB((alpha * t * 255).round(), r, g, b);

    // The blur covers only the status bar (clock, icons) plus a little. Its lower edge lies under
    // the dense part of the tint, so it cannot be seen as a line.
    final solid = (top + 6).clamp(1.0, height - 1).toDouble();
    final p = solid / height;

    // Below it the tint falls from dense to nothing along a smooth curve (smoothstep), which has no
    // visible start or end, unlike a straight ramp.
    const steps = 10;
    const dense = 0.78;
    final colors = <Color>[tint(dense), tint(dense)];
    final stops = <double>[0.0, p];
    for (var i = 1; i <= steps; i++) {
      final x = i / steps;
      final k = x * x * (3 - 2 * x);
      colors.add(tint(dense * (1 - k)));
      stops.add(p + (1 - p) * x);
    }

    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: solid,
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 2 + 14 * t, sigmaY: 2 + 14 * t),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: colors,
                stops: stops,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
