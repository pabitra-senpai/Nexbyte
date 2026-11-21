import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// Small app mark: lime arrow inside a rounded tile (used in headers).
class NxBrandMark extends StatelessWidget {
  const NxBrandMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      alignment: Alignment.center,
      child: CustomPaint(
        size: Size.square(size * 0.55),
        painter: const _ArrowPainter(AppColors.lime),
      ),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(6, 21)
      ..lineTo(6, 6)
      ..arcToPoint(const Offset(9, 3), radius: const Radius.circular(3))
      ..lineTo(11, 3)
      ..arcToPoint(const Offset(15, 7), radius: const Radius.circular(4))
      ..lineTo(15, 13)
      ..moveTo(11.5, 12.5)
      ..lineTo(15, 16)
      ..lineTo(18.5, 12.5);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.color != color;
}
