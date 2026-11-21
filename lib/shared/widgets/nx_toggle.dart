import 'package:material_ui/material_ui.dart';

/// Themed switch (colors come from the app theme).
class NxToggle extends StatelessWidget {
  const NxToggle({super.key, required this.value, required this.onChanged, required this.label});

  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      child: Switch(value: value, onChanged: onChanged),
    );
  }
}
