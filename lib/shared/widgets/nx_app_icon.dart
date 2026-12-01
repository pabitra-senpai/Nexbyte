import 'package:material_ui/material_ui.dart';

import '../../features/settings/app_icon.dart';

/// Draws one of the app icons (Settings > App icon). Same shape as the real launcher icon:
/// rounded square, soft gradient, one bold round-ended symbol. [size] null = fill the width.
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

  // The symbols are drawn on a 512 x 512 canvas, the same numbers as the vector files of the
  // Android launcher icons, so the preview and the real icon match.
  static Path _tray() => Path()
    ..moveTo(256, 120)
    ..lineTo(256, 300)
    ..moveTo(186, 236)
    ..lineTo(256, 306)
    ..lineTo(326, 236)
    ..moveTo(142, 372)
    ..quadraticBezierTo(256, 424, 370, 372);

  static Path _arcs() => Path()
    ..moveTo(256, 96)
    ..lineTo(256, 236)
    ..moveTo(192, 180)
    ..lineTo(256, 244)
    ..lineTo(320, 180)
    ..moveTo(148, 316)
    ..quadraticBezierTo(256, 366, 364, 316)
    ..moveTo(196, 388)
    ..quadraticBezierTo(256, 416, 316, 388);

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

    final tray = choice.glyph == AppIconGlyph.tray;
    canvas.save();
    canvas.scale(k);
    canvas.drawPath(
      tray ? _tray() : _arcs(),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = tray ? 40 : 36
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = choice.fg,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AppIconPainter old) => old.choice != choice;
}
