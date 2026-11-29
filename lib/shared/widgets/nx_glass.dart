import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// Liquid-glass surface: frosted blur of whatever is behind it, a soft see-through tint,
/// and a thin light edge that is brighter on the top-left and bottom-right corners.
/// Used by [NxCard] and the bottom navigation bar.
class NxGlass extends StatelessWidget {
  const NxGlass({
    super.key,
    required this.child,
    this.radius = 16,
    this.blur = 14,
    this.padding = EdgeInsets.zero,
  });

  /// Switch to false to turn the blur off everywhere. The see-through look stays,
  /// and it is much lighter on old phones.
  static const bool blurEnabled = true;

  final Widget child;
  final double radius;
  final double blur;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);

    Widget body = CustomPaint(
      foregroundPainter: _GlassEdgePainter(radius, AppColors.brightness),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: r,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.glassTop, AppColors.glassBottom],
          ),
        ),
        child: child,
      ),
    );

    // blur: 0 means no BackdropFilter. Every BackdropFilter is a separate off-screen pass that
    // reads and blurs the pixels behind it again in every frame, so it is kept only where
    // something moves behind the glass (the navigation bars, the selection bar).
    if (blurEnabled && blur > 0) {
      body = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: body,
      );
    }

    return ClipRRect(borderRadius: r, child: body);
  }
}

class _GlassEdgePainter extends CustomPainter {
  const _GlassEdgePainter(this.radius, this.brightness);

  final double radius;

  /// Only here so the edge is repainted when the theme changes.
  final Brightness brightness;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect.deflate(0.6), Radius.circular(radius));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: AppColors.glassEdge,
        stops: const [0.0, 0.35, 0.65, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_GlassEdgePainter old) => old.radius != radius || old.brightness != brightness;
}
