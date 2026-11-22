import 'package:material_ui/material_ui.dart';

import 'nx_glass.dart';

/// Surface card: radius 16, liquid-glass look (see [NxGlass]).
class NxCard extends StatelessWidget {
  const NxCard({super.key, required this.child, this.padding = EdgeInsets.zero});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return NxGlass(radius: 16, padding: padding, child: child);
  }
}
