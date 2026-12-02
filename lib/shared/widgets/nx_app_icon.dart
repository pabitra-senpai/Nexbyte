import 'package:material_ui/material_ui.dart';

import '../../features/settings/app_icon.dart';

/// Draws one of the app icons (Settings > App icon). Same shape as the real launcher icon:
/// rounded square, soft gradient, the Nexbyte cube with a notch. [size] null = fill the width.
class NxAppIcon extends StatelessWidget {
  const NxAppIcon({super.key, required this.choice, this.size});

  final AppIconChoice choice;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final paint = CustomPaint(size: Size.infinite, painter: _AppIconPainter(choice));
    return size == null ? AspectRatio(aspectRatio: 1, child: paint) : SizedBox.square(dimension: size, child: paint);
  }
}

class _AppIconPainter extends CustomPainter {
  const _AppIconPainter(this.choice);

  final AppIconChoice choice;

  // The cube is drawn on a 512 x 512 canvas, the same numbers as the vector files of the
  // Android launcher icons, so the preview and the real icon match. Each face already has its
  // gap to the next one and the V notch cut out, so the background shows through them.
  static Path _top() => Path()
    ..moveTo(103.8, 162.9)
    ..lineTo(256, 251.4)
    ..lineTo(408.2, 162.9)
    ..lineTo(256, 70.7)
    ..close();

  static Path _left() => Path()
    ..moveTo(100, 346.7)
    ..lineTo(252, 438.9)
    ..lineTo(252, 389.1)
    ..lineTo(141.4, 276.4)
    ..lineTo(158.6, 259.6)
    ..lineTo(252, 354.8)
    ..lineTo(252, 258.3)
    ..lineTo(100, 170)
    ..close();

  static Path _right() => Path()
    ..moveTo(260, 354.8)
    ..lineTo(353.4, 259.6)
    ..lineTo(370.6, 276.4)
    ..lineTo(260, 389.1)
    ..lineTo(260, 438.9)
    ..lineTo(412, 346.7)
    ..lineTo(412, 170)
    ..lineTo(260, 258.3)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 512;
    final rect = Offset.zero & size;
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(116 * k));

    canvas.drawRRect(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [choice.bgTop, choice.bgBottom],
        ).createShader(rect),
    );

    // A black icon on a black page (or a white one on white) would have no edge: draw a hairline.
    final bg = choice.bgTop.computeLuminance();
    if (bg < 0.05 || bg > 0.9) {
      canvas.drawRRect(
        shape.deflate(k),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * k
          ..color = bg < 0.05 ? const Color(0x33FFFFFF) : const Color(0x1F000000),
      );
    }

    canvas.save();
    canvas.scale(k);
    canvas.drawPath(_top(), Paint()..color = choice.top);
    canvas.drawPath(_left(), Paint()..color = choice.left);
    canvas.drawPath(_right(), Paint()..color = choice.right);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AppIconPainter old) => old.choice != choice;
}
