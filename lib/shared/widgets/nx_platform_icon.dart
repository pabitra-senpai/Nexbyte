import 'package:material_ui/material_ui.dart';
import 'nx_badge_icon.dart';

/// Brand icons for the supported sites, drawn in code (no extra package or asset needed).
/// Known ids: 'youtube', 'instagram', 'facebook', 'pinterest'. Any other id falls back to the first letter.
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
    final painter = switch (platformId) {
      'youtube' => const _YoutubePainter(),
      'instagram' => const _InstagramPainter(),
      'facebook' => const _FacebookPainter(),
      'pinterest' => const _PinterestPainter(),
      _ => null,
    };

    final badge = nxBadgeIcon(platformId, label: fallbackLabel, size: size);
    if (painter == null && badge != null) return badge;

    if (painter == null) {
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
        child: CustomPaint(size: Size(size, size), painter: painter),
      ),
    );
  }
}

class _YoutubePainter extends CustomPainter {
  const _YoutubePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final w = s;
    final h = s * 0.70;
    final top = (s - h) / 2;
    final body = RRect.fromRectAndRadius(Rect.fromLTWH(0, top, w, h), Radius.circular(h * 0.30));
    canvas.drawRRect(body, Paint()..color = const Color(0xFFFF0000));

    final tri = Path()
      ..moveTo(s * 0.40, top + h * 0.28)
      ..lineTo(s * 0.40, top + h * 0.72)
      ..lineTo(s * 0.68, top + h * 0.50)
      ..close();
    canvas.drawPath(tri, Paint()..color = const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _InstagramPainter extends CustomPainter {
  const _InstagramPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final rect = Rect.fromLTWH(0, 0, s, s);
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [
          Color(0xFFFEDA75),
          Color(0xFFFA7E1E),
          Color(0xFFD62976),
          Color(0xFF962FBF),
          Color(0xFF4F5BD5),
        ],
      ).createShader(rect);

    final stroke = s * 0.09;
    final outline = Paint()
      ..shader = paint.shader
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;

    // Rounded square
    final inset = stroke / 2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(inset, inset, s - stroke, s - stroke),
        Radius.circular(s * 0.28),
      ),
      outline,
    );
    // Lens
    canvas.drawCircle(Offset(s / 2, s / 2), s * 0.21, outline);
    // Flash dot
    canvas.drawCircle(Offset(s * 0.745, s * 0.255), s * 0.055, Paint()..shader = paint.shader);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _FacebookPainter extends CustomPainter {
  const _FacebookPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final circle = Path()..addOval(Rect.fromLTWH(0, 0, s, s));
    canvas.drawPath(circle, Paint()..color = const Color(0xFF1877F2));

    // White "f", clipped to the circle so the stem runs off the bottom edge.
    canvas.save();
    canvas.clipPath(circle);
    Offset p(double x, double y) => Offset(x * s, y * s);
    final f = Path()
      ..moveTo(p(0.42, 1.02).dx, p(0.42, 1.02).dy)
      ..lineTo(p(0.42, 0.58).dx, p(0.42, 0.58).dy)
      ..lineTo(p(0.33, 0.58).dx, p(0.33, 0.58).dy)
      ..lineTo(p(0.33, 0.46).dx, p(0.33, 0.46).dy)
      ..lineTo(p(0.42, 0.46).dx, p(0.42, 0.46).dy)
      ..lineTo(p(0.42, 0.39).dx, p(0.42, 0.39).dy)
      ..cubicTo(p(0.42, 0.29).dx, p(0.42, 0.29).dy, p(0.48, 0.23).dx, p(0.48, 0.23).dy,
          p(0.60, 0.23).dx, p(0.60, 0.23).dy)
      ..lineTo(p(0.68, 0.24).dx, p(0.68, 0.24).dy)
      ..lineTo(p(0.68, 0.35).dx, p(0.68, 0.35).dy)
      ..lineTo(p(0.62, 0.35).dx, p(0.62, 0.35).dy)
      ..cubicTo(p(0.58, 0.35).dx, p(0.58, 0.35).dy, p(0.56, 0.37).dx, p(0.56, 0.37).dy,
          p(0.56, 0.41).dx, p(0.56, 0.41).dy)
      ..lineTo(p(0.56, 0.46).dx, p(0.56, 0.46).dy)
      ..lineTo(p(0.675, 0.46).dx, p(0.675, 0.46).dy)
      ..lineTo(p(0.655, 0.58).dx, p(0.655, 0.58).dy)
      ..lineTo(p(0.56, 0.58).dx, p(0.56, 0.58).dy)
      ..lineTo(p(0.56, 1.02).dx, p(0.56, 1.02).dy)
      ..close();
    canvas.drawPath(f, Paint()..color = const Color(0xFFFFFFFF));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PinterestPainter extends CustomPainter {
  const _PinterestPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    const red = Color(0xFFE60023);
    canvas.drawCircle(Offset(s / 2, s / 2), s / 2, Paint()..color = red);

    final white = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // The round part of the "P".
    canvas.drawCircle(Offset(s * 0.545, s * 0.40), s * 0.135, white..strokeWidth = s * 0.105);
    // The stem.
    canvas.drawLine(Offset(s * 0.455, s * 0.50), Offset(s * 0.405, s * 0.84), white..strokeWidth = s * 0.10);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
