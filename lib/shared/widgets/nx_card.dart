import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_radius.dart';
import 'nx_glass.dart';

/// Surface card: always radius 24 (the card step of the radius scale, see M-12 in the UI checklist
/// for the other steps), solid by default (see [NxGlass.liquid] for the glass look).
///
/// A card sits on the page background, which is a very soft glow, so blurring it would look
/// the same as not blurring it. [blur] is therefore 0 by default and the card costs no extra
/// rendering pass. Give it a value only for a card that floats over content that scrolls
/// behind it (for example the selection bar of the Library).
class NxCard extends StatelessWidget {
  const NxCard({super.key, required this.child, this.padding = EdgeInsets.zero, this.blur = 0});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double blur;

  @override
  Widget build(BuildContext context) {
    return NxGlass(radius: AppRadius.card, padding: padding, blur: blur, child: child);
  }
}
