import 'package:material_ui/material_ui.dart';

import 'nx_edge_fade.dart';

/// The veil behind the status bar. The tab screens scroll UNDER it: nothing shows while a page
/// is at the top (the status bar is fully see-through), and as soon as the content moves up
/// beneath the clock, a soft blur and a light fade appear along the top edge (see [NxEdgeFade]),
/// hardest at the screen edge and easing out below the bar, so the clock and icons stay readable
/// and the content is frosted under them rather than hidden.
///
/// Its height follows the system's top inset, so it is right in portrait, in landscape and with any status bar or camera cutout.
///
/// It listens to the vertical scrolling of whatever tab is on screen. Each tab keeps its own
/// scroll position, so the amount is remembered per [index] and restored when the tab returns.
class NxTopGlass extends StatefulWidget {
  const NxTopGlass({super.key, required this.index, required this.child, this.bleedLeft = 0});

  final int index;
  final Widget child;

  /// How far the veil reaches out to the left of [child]. With a side bar it runs on under the
  /// bar (which must be painted after this widget), so it never starts in mid-screen.
  final double bleedLeft;

  /// Pixels of scrolling until the glass is fully there.
  static const double ramp = 28;

  /// How far the glass reaches below the status bar before it has dissolved completely.
  static const double fadeHeight = 30;

  /// The status bar's blur: one layer, gentler than [NxEdgeFade.softLayers] (which the bottom
  /// system bar still uses): (part of the height, blur sigma).
  static const blurLayers = [(0.75, 1.2)];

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

  static double _amountFor(double pixels) => (pixels / NxTopGlass.ramp).clamp(0.0, 1.0).toDouble();

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false; // the site carousel on Home moves sideways
    // depth 0 = the page itself. A list or field nested inside it must not move the veil.
    if (n.depth != 0) return false;
    final t = _amountFor(n.metrics.pixels);
    _byTab[widget.index] = t;
    _set(t);
    return false;
  }

  /// A rotation can make a page fit the screen again without anyone scrolling it. This only
  /// ever weakens the veil; a hidden tab being laid out again does not count.
  bool _onMetrics(ScrollMetricsNotification n) {
    // depth 0 = the page itself, not a field or list inside it.
    if (n.depth != 0 || n.metrics.axis != Axis.vertical || _isHidden(n.context)) return false;
    final t = _amountFor(n.metrics.pixels);
    if (t < (_byTab[widget.index] ?? 0)) {
      _byTab[widget.index] = t;
      _set(t);
    }
    return false;
  }

  static bool _isHidden(BuildContext context) {
    if (!context.mounted) return true;
    var hidden = false;
    context.visitAncestorElements((e) {
      final w = e.widget;
      if (w is Offstage && w.offstage) hidden = true;
      return !hidden;
    });
    return hidden;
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
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: _onMetrics,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: widget.child),
            Positioned(
              top: 0,
              left: -widget.bleedLeft,
              right: 0,
              height: height,
              child: ValueListenableBuilder<double>(
                valueListenable: _amount,
                builder: (context, t, _) => NxEdgeFade(
                  edge: AxisDirection.up,
                  amount: t,
                  // One soft blur layer and only a light fade of the page color. Every extra blur
                  // layer costs a pass over the page in each frame of a scroll.
                  layers: NxTopGlass.blurLayers,
                  tintStrength: 0.4,
                  // Full strength behind the upper half of the status bar.
                  hold: top * 0.5 / height,
                  veilKey: const ValueKey('nx-top-glass-veil'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
