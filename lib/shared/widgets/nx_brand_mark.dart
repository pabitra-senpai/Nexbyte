import 'package:material_ui/material_ui.dart';

/// App mark: the real Nexbyte icon (assets/icon/icon.png), used in headers and on the welcome screen.
class NxBrandMark extends StatelessWidget {
  const NxBrandMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/icon/icon.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: 'Nexbyte',
    );
  }
}
