import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'brand_icons_data.dart';
import 'nx_badge_icon.dart';

/// Brand icons for the supported sites, drawn in code from the real logo shapes
/// (see brand_icons_data.dart; no extra package or image files needed).
/// Known ids: youtube, instagram, facebook, pinterest, tiktok, x, reddit, vimeo, dailymotion,
/// twitch, soundcloud, threads, snapchat, linkedin, bilibili. Any other id falls back to a badge
/// or the first letter.
class NxPlatformIcon extends StatelessWidget {
  const NxPlatformIcon({
    super.key,
    required this.platformId,
    required this.fallbackLabel,
    this.size = 22,
    this.fallbackColor = const Color(0xFF8A96A3),
  });

  final String platformId;
  final String fallbackLabel;
  final double size;
  final Color fallbackColor;

  @override
  Widget build(BuildContext context) {
    final ops = brandPath(platformId);
    final style = _styles[platformId];

    if (ops == null || style == null) {
      final badge = nxBadgeIcon(platformId, label: fallbackLabel, size: size);
      if (badge != null) return badge;
      return SizedBox(
        width: size,
        height: size,
        child: Center(
          child: Text(
            fallbackLabel.isEmpty ? '?' : fallbackLabel.substring(0, 1),
            style: TextStyle(fontSize: size * 0.7, fontWeight: FontWeight.w700, color: fallbackColor),
          ),
        ),
      );
    }

    return Semantics(
      image: true,
      label: fallbackLabel,
      child: ExcludeSemantics(
        child: CustomPaint(size: Size(size, size), painter: _BrandPainter(platformId, ops, style)),
      ),
    );
  }
}

/// How one site's logo is shown.
/// - Logos that already are a complete shape (YouTube, Facebook, LinkedIn) have no tile.
/// - The others sit on a rounded tile in the brand colour, like the real app icon.
class _BrandStyle {
  const _BrandStyle({
    required this.glyph,
    this.bg,
    this.gradient,
    this.fit = 0.62,
    this.hairline = false,
    this.outline,
    this.echo = false,
  });

  final Color glyph; // colour of the logo shape
  final Color? bg; // tile colour (null with no gradient = no tile)
  final Gradient? gradient; // tile gradient (Instagram)
  final double fit; // size of the logo as a share of the icon
  final bool hairline; // thin light edge, so dark tiles stay visible on a dark screen
  final Color? outline; // dark outline around the logo (Snapchat)
  final bool echo; // cyan and red shadow behind the logo (TikTok)

  bool get hasTile => bg != null || gradient != null;
}

const _white = Color(0xFFFFFFFF);

const _styles = <String, _BrandStyle>{
  'youtube': _BrandStyle(glyph: Color(0xFFFF0000), fit: 1.0),
  'facebook': _BrandStyle(glyph: Color(0xFF0866FF), fit: 1.0),
  'linkedin': _BrandStyle(glyph: Color(0xFF0A66C2), fit: 1.0),
  'instagram': _BrandStyle(
    glyph: _white,
    fit: 0.64,
    gradient: RadialGradient(
      center: Alignment(-0.4, 1.14),
      radius: 1.3,
      colors: [Color(0xFFFDF497), Color(0xFFFDF497), Color(0xFFFD5949), Color(0xFFD6249F), Color(0xFF285AEB)],
      stops: [0.0, 0.08, 0.42, 0.62, 0.95],
    ),
  ),
  'pinterest': _BrandStyle(glyph: _white, bg: Color(0xFFE60023), fit: 0.64),
  'tiktok': _BrandStyle(glyph: _white, bg: Color(0xFF000000), fit: 0.58, hairline: true, echo: true),
  'x': _BrandStyle(glyph: _white, bg: Color(0xFF000000), fit: 0.56, hairline: true),
  'reddit': _BrandStyle(glyph: _white, bg: Color(0xFFFF4500), fit: 0.66),
  'vimeo': _BrandStyle(glyph: _white, bg: Color(0xFF1AB7EA), fit: 0.60),
  'dailymotion': _BrandStyle(glyph: _white, bg: Color(0xFF0066DC), fit: 0.60),
  'twitch': _BrandStyle(glyph: _white, bg: Color(0xFF9146FF), fit: 0.60),
  'soundcloud': _BrandStyle(glyph: _white, bg: Color(0xFFFF5500), fit: 0.68),
  'threads': _BrandStyle(glyph: _white, bg: Color(0xFF000000), fit: 0.60, hairline: true),
  'snapchat': _BrandStyle(glyph: _white, bg: Color(0xFFFFFC00), fit: 0.64, outline: Color(0xFF000000)),
  'bilibili': _BrandStyle(glyph: _white, bg: Color(0xFF00A1D6), fit: 0.66),
};

class _BrandPainter extends CustomPainter {
  const _BrandPainter(this.id, this.ops, this.style);

  final String id;
  final List<double> ops;
  final _BrandStyle style;

  static final _paths = <String, Path>{};

  /// Builds the logo shape from its number list (see brand_icons_data.dart); built once per site.
  static Path _pathFor(String id, List<double> d) {
    return _paths.putIfAbsent(id, () {
      final p = Path();
      var i = 0;
      while (i < d.length) {
        final op = d[i].toInt();
        if (op == 0) {
          p.moveTo(d[i + 1], d[i + 2]);
          i += 3;
        } else if (op == 1) {
          p.lineTo(d[i + 1], d[i + 2]);
          i += 3;
        } else if (op == 2) {
          p.cubicTo(d[i + 1], d[i + 2], d[i + 3], d[i + 4], d[i + 5], d[i + 6]);
          i += 7;
        } else {
          p.close();
          i += 1;
        }
      }
      return p;
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final rect = Rect.fromLTWH(0, 0, s, s);

    if (style.hasTile) {
      final tile = RRect.fromRectAndRadius(rect, Radius.circular(s * 0.24));
      final fill = Paint();
      final g = style.gradient;
      if (g != null) {
        fill.shader = g.createShader(rect);
      } else {
        fill.color = style.bg!;
      }
      canvas.drawRRect(tile, fill);
      if (style.hairline) {
        canvas.drawRRect(
          tile.deflate(0.5),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = const Color(0x2EFFFFFF),
        );
      }
    }

    final path = _pathFor(id, ops);
    final b = path.getBounds();
    final box = s * style.fit;
    final k = math.min(box / b.width, box / b.height);

    canvas.save();
    // Centre the logo, then draw it on its own 24 x 24 grid.
    canvas.translate(s / 2 - b.center.dx * k, s / 2 - b.center.dy * k);
    canvas.scale(k);

    if (style.echo) {
      canvas.save();
      canvas.translate(-0.4, -0.4);
      canvas.drawPath(path, Paint()..color = const Color(0xFF25F4EE));
      canvas.translate(0.8, 0.8);
      canvas.drawPath(path, Paint()..color = const Color(0xFFFE2C55));
      canvas.restore();
    }

    canvas.drawPath(path, Paint()..color = style.glyph);

    final line = style.outline;
    if (line != null) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.45
          ..strokeJoin = StrokeJoin.round
          ..color = line,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BrandPainter oldDelegate) => oldDelegate.id != id;
}
