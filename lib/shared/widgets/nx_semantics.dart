import 'package:material_ui/material_ui.dart';

/// The one accessibility contract for every tappable row, chip, tile and button in the app.
///
///  * **role**: [button] (default true). Pass `null` for a row that only describes something and does
///    nothing when tapped, and `false` where a different role is stated (for example [toggled]).
///  * **label**: one clear sentence for the whole row. When a [label] is given the visible pieces
///    inside (title, subtitle, icons) are hidden from a screen reader ([excludeSemantics] defaults
///    to true), so nothing is read twice.
///  * **state**: [selected] (tabs, choices, chips), [checked] (check boxes), [toggled] (switches),
///    [enabled] (false while the action cannot run) and [inMutuallyExclusiveGroup] (radio rows).
///  * **hint** and **value**: extra words, such as "Touch and hold to select".
///
/// Without a [label] the words inside the row are read as they are (the row stays a button).
class NxRowSemantics extends StatelessWidget {
  const NxRowSemantics({
    super.key,
    required this.child,
    this.label,
    this.hint,
    this.value,
    this.button = true,
    this.selected,
    this.checked,
    this.toggled,
    this.enabled,
    this.inMutuallyExclusiveGroup,
    this.onTap,
    this.excludeSemantics,
  });

  final Widget child;
  final String? label;
  final String? hint;
  final String? value;
  final bool? button;
  final bool? selected;
  final bool? checked;
  final bool? toggled;
  final bool? enabled;
  final bool? inMutuallyExclusiveGroup;
  final VoidCallback? onTap;
  final bool? excludeSemantics;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: button,
      label: label,
      hint: hint,
      value: value,
      selected: selected,
      checked: checked,
      toggled: toggled,
      enabled: enabled,
      inMutuallyExclusiveGroup: inMutuallyExclusiveGroup,
      onTap: onTap,
      excludeSemantics: excludeSemantics ?? label != null,
      child: child,
    );
  }
}
