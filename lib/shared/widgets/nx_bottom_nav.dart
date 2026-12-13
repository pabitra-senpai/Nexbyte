import 'dart:ui' show ImageFilter, MaskFilter, BlurStyle;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'nx_glass.dart';
import '../../core/motion.dart';
import 'nx_pressable.dart';
import 'nx_semantics.dart';

/// The bottom navigation bar: a floating glass pill ("Glass Pill" design). The selected tab
/// is a solid pill with its name next to the icon; the other tabs show only their icon.
class NxBottomNav extends StatelessWidget {
  const NxBottomNav({super.key, required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  /// The four tabs and their icons. [NxSideNav] (the vertical bar for tablets and landscape)
  /// draws the very same icons, so a tab looks the same in both orientations.
  static const _pillItems = [
    (_Glyph.home, 'Home'),
    (_Glyph.downloads, 'Downloads'),
    (_Glyph.library, 'Library'),
    (_Glyph.settings, 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      // 14 px from the bottom edge, or the system gesture / navigation area when that is taller.
      minimum: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: _GlassPill(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < _pillItems.length; i++)
                // Only the selected tab may shrink (a very narrow screen or a large font):
                // its name is then cut with "...", the icons never move out of the bar.
                _maybeFlexible(
                  selected: i == currentIndex,
                  child: _PillItem(
                    glyph: _pillItems[i].$1,
                    label: _pillItems[i].$2,
                    selected: i == currentIndex,
                    onTap: () {
                      if (i != currentIndex) nxHaptic(NxHaptic.selection);
                      onTap(i);
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _maybeFlexible({required bool selected, required Widget child}) =>
      selected ? Flexible(child: child) : child;
}

/// The pill itself: 64 px high, fully rounded, a see-through white gradient with a thin light
/// edge, and a soft shadow that falls upward onto the page (never inside the glass).
class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.child});

  final Widget child;

  static const double _height = 64;
  static const double _radius = 32;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.brightness == Brightness.dark;
    const radius = BorderRadius.all(Radius.circular(_radius));

    // Same rule as every other surface (see NxGlass): solid unless the liquid look is on.
    final solid = !NxGlass.liquid;
    Widget body = DecoratedBox(
      decoration: solid
          ? BoxDecoration(
              borderRadius: radius,
              color: AppColors.surface,
              border: Border.all(color: AppColors.border, width: 0.5),
            )
          : BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0x29FFFFFF), Color(0x0DFFFFFF)] // white 16% -> 5%
              : [AppColors.glassTop, AppColors.glassBottom],
        ),
        border: Border.all(color: isDark ? const Color(0x3DFFFFFF) : AppColors.border, width: 0.5), // white 24%, hairline
      ),
      child: SizedBox(
        height: _height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: child,
        ),
      ),
    );

    // Blurs the page that scrolls behind the bar, so text under it stays calm and readable.
    if (NxGlass.liquid && NxGlass.blurEnabled) {
      body = BackdropFilter(filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: body);
    }

    return CustomPaint(
      painter: _PillShadowPainter(_radius, AppColors.brightness),
      child: ClipRRect(borderRadius: radius, child: body),
    );
  }
}

/// Shadow 0 -6px 24px, painted only OUTSIDE the pill: a shadow behind see-through glass
/// would show through it and make it look dirty.
class _PillShadowPainter extends CustomPainter {
  const _PillShadowPainter(this.radius, this.brightness);

  final double radius;

  /// Only here so the shadow is repainted when the theme changes.
  final Brightness brightness;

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
      rrect.shift(const Offset(0, -6)),
      Paint()
        ..color = isDark ? const Color(0x80000000) : const Color(0x33000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PillShadowPainter old) => old.radius != radius || old.brightness != brightness;
}

/// One tab of the pill. Selected: solid accent pill with icon and name. Not selected: icon only.
class _PillItem extends StatelessWidget {
  const _PillItem({
    required this.glyph,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final _Glyph glyph;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Not selected: a brighter icon on dark (iOS tab bar look).
    final idle = AppColors.brightness == Brightness.dark ? const Color(0xFFEBEBF5) : AppColors.muted;
    final fg = selected ? AppColors.onLime : idle;
    return NxRowSemantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: nxMotion(context, 250),
          curve: Curves.ease,
          constraints: const BoxConstraints(minHeight: 48),
          padding: EdgeInsets.symmetric(horizontal: selected ? 18 : 15),
          decoration: BoxDecoration(
            // Same color with zero alpha, so the fade never passes through grey.
            color: selected ? AppColors.lime : AppColors.lime.withAlpha(0),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: fg),
                duration: nxMotion(context, 250),
                builder: (context, color, _) => SizedBox(
                  width: 22,
                  height: 22,
                  child: CustomPaint(painter: _GlyphPainter(glyph, color ?? fg)),
                ),
              ),
              AnimatedSize(
                duration: nxMotion(context, 250),
                curve: Curves.ease,
                alignment: Alignment.centerLeft,
                child: selected
                    ? Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          label,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          // Capped like the side bar: a huge system font must not push the other tabs out.
                          textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                          style: AppText.nav.copyWith(fontSize: 13.5, letterSpacing: 0, color: fg),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _Glyph { home, downloads, library, settings }

/// The four icons of the design, drawn on a 24 x 24 grid with a 1.75 stroke and round ends.
class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color);

  final _Glyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    switch (glyph) {
      case _Glyph.home:
        canvas.drawPath(
          Path()
            ..moveTo(3, 10.5)
            ..lineTo(12, 3)
            ..lineTo(21, 10.5)
            ..lineTo(21, 20)
            ..arcToPoint(const Offset(20, 21), radius: const Radius.circular(1))
            ..lineTo(15, 21)
            ..lineTo(15, 15)
            ..lineTo(9, 15)
            ..lineTo(9, 21)
            ..lineTo(4, 21)
            ..arcToPoint(const Offset(3, 20), radius: const Radius.circular(1))
            ..close(),
          paint,
        );
      case _Glyph.downloads:
        canvas.drawCircle(const Offset(12, 12), 9, paint);
        canvas.drawPath(
          Path()
            ..moveTo(12, 8)
            ..lineTo(12, 16)
            ..moveTo(8.5, 12.5)
            ..lineTo(12, 16)
            ..lineTo(15.5, 12.5),
          paint,
        );
      case _Glyph.library:
        // A folder: the Library holds saved files, so it should not look like a media player.
        canvas.drawPath(
          Path()
            ..moveTo(3, 7)
            ..arcToPoint(const Offset(5, 5), radius: const Radius.circular(2))
            ..lineTo(9.2, 5)
            ..lineTo(11.5, 7.5)
            ..lineTo(19, 7.5)
            ..arcToPoint(const Offset(21, 9.5), radius: const Radius.circular(2))
            ..lineTo(21, 18)
            ..arcToPoint(const Offset(19, 20), radius: const Radius.circular(2))
            ..lineTo(5, 20)
            ..arcToPoint(const Offset(3, 18), radius: const Radius.circular(2))
            ..close(),
          paint,
        );
      case _Glyph.settings:
        canvas.drawPath(
          Path()
            ..moveTo(4, 7)
            ..lineTo(10, 7)
            ..moveTo(14, 7)
            ..lineTo(20, 7)
            ..moveTo(12, 4)
            ..lineTo(12, 10)
            ..moveTo(4, 17)
            ..lineTo(14, 17)
            ..moveTo(18, 17)
            ..lineTo(20, 17)
            ..moveTo(16, 14)
            ..lineTo(16, 20),
          paint,
        );
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.glyph != glyph || old.color != color;
}

/// The same four tabs as a vertical bar on the left, for tablets and phones held sideways
/// (see [kRailBreakpoint]). Looks and sounds the same as [NxBottomNav] for a screen reader.
class NxSideNav extends StatelessWidget {
  const NxSideNav({super.key, required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const width = 88.0;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      right: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
        child: SizedBox(
          width: width,
          child: NxGlass(
            radius: 26,
            blur: 20,
            lifted: true,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: SingleChildScrollView(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < NxBottomNav._pillItems.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: AnimatedContainer(
                        duration: nxMotion(context, NxMotion.quick),
                        decoration: BoxDecoration(
                          color: i == currentIndex ? AppColors.lime : const Color(0x00000000),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: _NavItem(
                          glyph: NxBottomNav._pillItems[i].$1,
                          label: NxBottomNav._pillItems[i].$2,
                          selected: i == currentIndex,
                          filled: true,
                          onTap: () {
                            if (i != currentIndex) nxHaptic(NxHaptic.selection);
                            onTap(i);
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.glyph,
    required this.label,
    required this.selected,
    required this.onTap,
    this.filled = false,
  });

  final _Glyph glyph;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// true = the whole item sits on the lime pill (side bar), so its label is dark too.
  /// false = only the icon sits on the pill (bottom bar); the label below it stays lime.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final iconColor = selected ? AppColors.onLime : AppColors.muted;
    final labelColor = selected ? (filled ? AppColors.onLime : AppColors.lime) : AppColors.muted;
    return NxRowSemantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: 30,
                child: Center(
                  child: AnimatedScale(
                    scale: selected ? 1.1 : 1.0,
                    duration: nxMotion(context, NxMotion.quick),
                    curve: Curves.easeOutBack,
                    child: TweenAnimationBuilder<Color?>(
                      tween: ColorTween(end: iconColor),
                      duration: nxMotion(context, NxMotion.quick),
                      builder: (context, color, _) => SizedBox(
                        width: 22,
                        height: 22,
                        child: CustomPaint(painter: _GlyphPainter(glyph, color ?? iconColor)),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              // The tab names are short single words in a fixed-width slot: with a very large
              // system font they would run into the next tab, so only these labels are capped.
              TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: labelColor),
                duration: nxMotion(context, NxMotion.quick),
                builder: (context, color, _) => Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                  style: AppText.nav.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
