import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// A liquid-glass strip over the status bar. The four tab screens scroll UNDER it: nothing
/// shows while a page is at the top, and as soon as the content moves up beneath the clock the
/// strip fades in (blur, tint and a thin bottom edge), like the bottom navigation bar.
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
    final height = MediaQuery.paddingOf(context).top + 6;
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
                builder: (context, t, _) => _strip(t),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _strip(double t) {
    if (t <= 0) return const SizedBox.shrink(); // no blur pass at all while the page is at the top
    final dark = AppColors.brightness == Brightness.dark;
    final clear = dark ? const Color(0x000C1015) : const Color(0x00F8FAFC);
    final strong = dark ? const Color(0xB30C1015) : const Color(0xC2F8FAFC);
    final soft = dark ? const Color(0x730C1015) : const Color(0x80F8FAFC);
    final edge = dark ? const Color(0x2EFFFFFF) : const Color(0x33566371);
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 2 + 16 * t, sigmaY: 2 + 16 * t),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color.lerp(clear, strong, t)!, Color.lerp(clear, soft, t)!],
            ),
            border: Border(bottom: BorderSide(color: Color.lerp(const Color(0x00FFFFFF), edge, t)!, width: 1)),
          ),
        ),
      ),
    );
  }
}
