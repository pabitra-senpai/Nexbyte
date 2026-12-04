import 'dart:ui' show ImageFilter, TileMode;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import 'nx_glass.dart';

/// The see-through veil behind a system bar: a soft blur of the page plus a fade of the page's
/// own color. It is strongest at the screen edge and eases out to nothing, so there is no line
/// where it ends. It takes whatever height its parent gives it and never takes touches.
class NxEdgeFade extends StatelessWidget {
  const NxEdgeFade({
    super.key,
    required this.edge,
    this.amount = 1,
    this.hold = 0,
    this.tintStrength = strength,
    this.layers = _blurLayers,
    this.veilKey,
  });

  /// The screen edge the veil sits on: [AxisDirection.up] (status bar) or
  /// [AxisDirection.down] (navigation bar).
  final AxisDirection edge;

  /// 0 = invisible, 1 = fully there.
  final double amount;

  /// The part of the height, from the screen edge, that stays at full strength.
  final double hold;

  /// How much of the page's color lies over the content at the screen edge.
  final double tintStrength;

  /// The blur layers, from the widest to the narrowest: (part of the height, blur sigma).
  final List<(double, double)> layers;

  final Key? veilKey;

  /// The default [tintStrength] (the navigation bar).
  static const double strength = 0.78;

  /// The status bar's and the system navigation bar's blur: ONE soft layer. Each blur layer costs a
  /// pass over the page in every frame of a scroll. Its lower edge sits where the light fade has
  /// almost gone, so no step shows.
  static const softLayers = [(0.75, 2.0)];

  /// One strong blur always ends in a visible step. Two weak ones of different depth add up
  /// towards the edge instead: (part of the height, blur sigma). Two keeps scrolling cheap.
  static const _blurLayers = [(1.0, 1.2), (0.55, 4.0)];

  static const _steps = 16;

  @override
  Widget build(BuildContext context) {
    if (amount <= 0) return const SizedBox.shrink();
    final top = edge == AxisDirection.up;
    final near = top ? Alignment.topCenter : Alignment.bottomCenter;
    final far = top ? Alignment.bottomCenter : Alignment.topCenter;
    Color veil(double alpha) => AppColors.bg.withAlpha((alpha * amount * 255).round());

    // Smootherstep: no visible start or end.
    final colors = <Color>[veil(tintStrength)];
    final stops = <double>[0];
    for (var i = 0; i <= _steps; i++) {
      final x = i / _steps;
      final k = x * x * x * (x * (x * 6 - 15) + 10);
      colors.add(veil(tintStrength * (1 - k)));
      stops.add(hold + (1 - hold) * x);
    }

    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (NxGlass.blurEnabled)
            for (final (part, sigma) in layers)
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
          DecoratedBox(
            key: veilKey,
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: near, end: far, colors: colors, stops: stops),
            ),
          ),
        ],
      ),
    );
  }
}
