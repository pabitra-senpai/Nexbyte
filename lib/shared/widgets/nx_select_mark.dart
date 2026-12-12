import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// The mark for "this one is picked" when several can be picked at once: a filled circle with a
/// check when picked, an empty ring when not. Choosing exactly one uses [NxRadioRow] instead.
/// The row around it says "selected" aloud, so the mark itself is hidden from screen readers.
class NxSelectMark extends StatelessWidget {
  const NxSelectMark({super.key, required this.selected, this.size = 22});

  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? AppColors.lime : null,
          border: Border.all(color: selected ? AppColors.lime : AppColors.radioOff, width: 2),
        ),
        child: selected ? Icon(Icons.check_rounded, size: size * 0.68, color: AppColors.onLime) : null,
      ),
    );
  }
}
