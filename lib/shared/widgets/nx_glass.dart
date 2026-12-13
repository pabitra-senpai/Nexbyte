import 'dart:ui' show BlurStyle, ImageFilter, MaskFilter;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// The app's one surface: cards, the navigation bars, the selection bar, popups, toasts and the
/// player bars all use it, so a single switch ([liquid]) decides how all of them look.
///
/// Solid (the default, [liquid] = false): an ordinary opaque fill with a thin border. Nothing
/// is see-through and there is no blur, gradient or sheen.
///
/// Liquid ([liquid] = true, the old look): frosted blur of whatever is behind it, a soft
/// see-through tint, and a thin light edge that is brighter on the top-left and bottom-right.
///
/// Two optional extras make a surface that FLOATS over content feel lifted (see [lifted]).
/// They are off by default, so every existing use looks exactly as before.
class NxGlass extends StatelessWidget {
  const NxGlass({
    super.key,
    required this.child,
    this.radius = 16,
    this.blur = 14,
    this.padding = EdgeInsets.zero,
    this.lifted = false,
    this.shadowDy = 6,
    this.tint,
  });

  /// false = every surface is solid (see above). Set it to true to bring the liquid-glass look
  /// back everywhere at once: the shapes, sizes and places do not change, only the material.
  /// (Not const on purpose: the tests switch it.)
  static bool liquid = false;

  /// Only for the liquid look: switch to false to turn the blur off everywhere. The see-through look stays,
  /// and it is much lighter on old phones.
  static const bool blurEnabled = true;

  /// A darker tint for glass that floats over a video or a photo (the player bars): white
  /// text stays readable even over a bright frame. Pass it as [tint]. Any [tint] also makes
  /// the solid version a dark, opaque surface, whatever the theme.
  static const List<Color> overMedia = [Color(0x99000000), Color(0x80000000)];

  /// The solid fill and border of a surface over a video or a photo. Dark in both themes on
  /// purpose: it sits on top of media, not on the page, so it does not follow the palette.
  static const Color overMediaFill = Color(0xFF0D0D0F);
  static const Color overMediaBorder = Color(0xFF2C2C2E);

  final Widget child;
  final double radius;
  final double blur;
  final EdgeInsetsGeometry padding;

  /// true = a soft shadow around the outside (never inside, the glass stays clear) and a light
  /// sheen along the top. For bars, popups and toasts that float above the page.
  final bool lifted;

  /// Vertical offset of the shadow. A bar at the bottom of the screen uses a negative value.
  final double shadowDy;

  /// Replaces the two fill colors (top-left, bottom-right). null = the palette's glass colors.
  final List<Color>? tint;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);

    if (!liquid) {
      // Solid: the theme's own surface color and border (or a dark one over a video).
      final overMedia = tint != null;
      final solid = ClipRRect(
        borderRadius: r,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: overMedia ? overMediaFill : AppColors.surface,
            borderRadius: r,
            border: Border.all(color: overMedia ? overMediaBorder : AppColors.border, width: 0.5),
          ),
          child: child,
        ),
      );
      if (!lifted) return solid;
      return CustomPaint(
        painter: _GlassShadowPainter(radius, AppColors.brightness, shadowDy),
        child: solid,
      );
    }

    Widget body = CustomPaint(
      foregroundPainter: _GlassEdgePainter(radius, AppColors.brightness, lifted),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: r,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: tint ?? [AppColors.glassTop, AppColors.glassBottom],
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

    final glass = ClipRRect(borderRadius: r, child: body);
    if (!lifted) return glass;
    return CustomPaint(
      painter: _GlassShadowPainter(radius, AppColors.brightness, shadowDy),
      child: glass,
    );
  }
}

class _GlassEdgePainter extends CustomPainter {
  const _GlassEdgePainter(this.radius, this.brightness, this.sheen);

  final double radius;

  /// Only here so the edge is repainted when the theme changes.
  final Brightness brightness;

  /// A light streak along the top, like light catching the rim of the glass.
  final bool sheen;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect.deflate(0.6), Radius.circular(radius));

    if (sheen && size.height > 0) {
      final isDark = brightness == Brightness.dark;
      final top = Rect.fromLTWH(0, 0, size.width, size.height * 0.5);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(radius)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [isDark ? const Color(0x24FFFFFF) : const Color(0x80FFFFFF), const Color(0x00FFFFFF)],
          ).createShader(top),
      );
    }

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
  bool shouldRepaint(_GlassEdgePainter old) =>
      old.radius != radius || old.brightness != brightness || old.sheen != sheen;
}

/// The shadow of a lifted glass surface. It is painted only OUTSIDE the shape: a shadow behind
/// see-through glass would show through it and make it look dirty.
class _GlassShadowPainter extends CustomPainter {
  const _GlassShadowPainter(this.radius, this.brightness, this.dy);

  final double radius;
  final Brightness brightness;
  final double dy;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final outside = Path.combine(
      PathOperation.difference,
      Path()..addRect(rect.inflate(64)),
      Path()..addRRect(rrect),
    );
    final isDark = brightness == Brightness.dark;
    canvas.save();
    canvas.clipPath(outside);
    canvas.drawRRect(
      rrect.shift(Offset(0, dy)),
      Paint()
        ..color = isDark ? const Color(0x66000000) : const Color(0x33000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlassShadowPainter old) =>
      old.radius != radius || old.brightness != brightness || old.dy != dy;
}
