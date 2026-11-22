import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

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
      foregroundPainter: _GlassEdgePainter(radius),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: r,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0x2EFFFFFF), Color(0x0AFFFFFF)],
          ),
        ),
        child: child,
      ),
    );

    if (blurEnabled) {
      body = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: body,
      );
    }

    return ClipRRect(borderRadius: r, child: body);
  }
}

class _GlassEdgePainter extends CustomPainter {
  const _GlassEdgePainter(this.radius);

  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect.deflate(0.6), Radius.circular(radius));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x8CFFFFFF), Color(0x14FFFFFF), Color(0x14FFFFFF), Color(0x47FFFFFF)],
        stops: [0.0, 0.35, 0.65, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_GlassEdgePainter old) => old.radius != radius;
}
