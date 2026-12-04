import 'dart:ui' show ImageFilter, TileMode;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import 'nx_glass.dart';

/// The see-through veil behind a system bar. It is strongest at the screen edge and eases out
/// to nothing, so there is no line where it ends. It takes whatever height its parent gives it
/// and never takes touches.
///
/// Two looks:
/// * [tint] true (the navigation bar): a soft blur of the page plus a fade of the page's own color.
/// * [tint] false (the status bar): blur only, with no color laid over the page. Whatever scrolls
///   up under the clock is frosted instead of hidden, hardest along the screen edge and easing out
///   just below the bar. A color wash would cover the content rather than frost it.
class NxEdgeFade extends StatelessWidget {
  const NxEdgeFade({
    super.key,
    required this.edge,
    this.amount = 1,
    this.hold = 0,
    this.tint = true,
    this.barFraction = 0,
    this.veilKey,
  });

  /// The screen edge the veil sits on: [AxisDirection.up] (status bar) or
  /// [AxisDirection.down] (navigation bar).
  final AxisDirection edge;

  /// 0 = invisible, 1 = fully there.
  final double amount;

  /// The part of the height, from the screen edge, that stays at full strength (tinted veil).
  final double hold;

  /// false = blur only, no color over the page. Where blur is switched off, the tinted veil is
  /// used instead, so the clock stays readable.
  final bool tint;

  /// Only for the blur-only veil: the part of the height, from the screen edge, that the system
  /// bar itself covers. The strongest blur sits there and eases out below it.
  final double barFraction;

  final Key? veilKey;

  /// How much of the page's color lies over the content at the screen edge.
  static const double strength = 0.78;

  /// One strong blur always ends in a visible step. Two weak ones of different depth add up
  /// towards the edge instead: (part of the height, blur sigma). Two keeps scrolling cheap.
  static const _blurLayers = [(1.0, 1.2), (0.55, 4.0)];

  /// The blur-only veil has no color to hide a step, so its layers are finer: each one adds a
  /// little blur towards the edge, and the outermost is so weak that its end cannot be seen.
  static List<(double, double)> _softLayers(double bar) {
    final b = bar.clamp(0.0, 1.0).toDouble();
    final rest = 1 - b;
    return [
      (1.0, 0.8),
      (b + rest * 0.45, 1.8),
      (b * 0.9, 3.6),
      (b * 0.5, 6.0),
    ];
  }

  static const _steps = 16;

  @override
  Widget build(BuildContext context) {
    if (amount <= 0) return const SizedBox.shrink();
    final top = edge == AxisDirection.up;
    final near = top ? Alignment.topCenter : Alignment.bottomCenter;
    final far = top ? Alignment.bottomCenter : Alignment.topCenter;
    final blurOnly = !tint && NxGlass.blurEnabled;
    final layers = blurOnly ? _softLayers(barFraction) : _blurLayers;

    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (NxGlass.blurEnabled)
            for (final (part, sigma) in layers)
              if (part > 0.02)
                Align(
                  alignment: near,
                  child: FractionallySizedBox(
                    widthFactor: 1,
                    heightFactor: part,
                    child: ClipRect(
                      child: BackdropFilter(
                        filter: ImageFilter.blur(
                          sigmaX: sigma * amount,
                          sigmaY: sigma * amount,
                          tileMode: TileMode.mirror,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
          if (blurOnly) SizedBox.expand(key: veilKey) else _tintVeil(near, far),
        ],
      ),
    );
  }

  Widget _tintVeil(Alignment near, Alignment far) {
    Color veil(double alpha) => AppColors.bg.withAlpha((alpha * amount * 255).round());

    // Smootherstep: no visible start or end.
    final colors = <Color>[veil(strength)];
    final stops = <double>[0];
    for (var i = 0; i <= _steps; i++) {
      final x = i / _steps;
      final k = x * x * x * (x * (x * 6 - 15) + 10);
      colors.add(veil(strength * (1 - k)));
      stops.add(hold + (1 - hold) * x);
    }
    return DecoratedBox(
      key: veilKey,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: near, end: far, colors: colors, stops: stops),
      ),
    );
  }
}
