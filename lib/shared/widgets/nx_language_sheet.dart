import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'nx_button.dart';
import 'nx_choice_sheet.dart';

/// Popup with check boxes, for picking several languages. [options] are (code, label).
/// Returns the chosen codes when the person taps Done, or null if the popup is dismissed.
Future<Set<String>?> showLanguageSheet(
  BuildContext context, {
  required String title,
  required List<(String, String)> options,
  required Set<String> selected,
  String? note,
}) {
  return showNxPopup<Set<String>>(
    context,
    builder: (ctx) => _LanguageSheet(title: title, options: options, selected: selected, note: note),
  );
}

class _LanguageSheet extends StatefulWidget {
  const _LanguageSheet({required this.title, required this.options, required this.selected, this.note});

  final String title;
  final List<(String, String)> options;
  final Set<String> selected;
  final String? note;

  @override
  State<_LanguageSheet> createState() => _LanguageSheetState();
}

class _LanguageSheetState extends State<_LanguageSheet> {
  late final Set<String> _picked = {...widget.selected};

  @override
  Widget build(BuildContext context) {
    final note = widget.note;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          child: Text(widget.title, style: AppText.itemTitle),
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(note, style: AppText.metaSmall),
          ),
        for (final o in widget.options)
          _CheckRow(
            label: o.$2,
            checked: _picked.contains(o.$1),
            onTap: () => setState(() {
              if (!_picked.remove(o.$1)) _picked.add(o.$1);
            }),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: NxButton(label: 'Done', onPressed: () => Navigator.of(context).pop(_picked)),
        ),
      ],
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.label, required this.checked, required this.onTap});

  final String label;
  final bool checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      checked: checked,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
          child: Row(
            children: [
              Expanded(child: Text(label, style: AppText.body)),
              Icon(
                checked ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                color: checked ? AppColors.lime : AppColors.radioOff,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
