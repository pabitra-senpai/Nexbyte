import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/file_names.dart';
import 'nx_button.dart';
import 'nx_choice_sheet.dart';

/// Popup to edit the file name template. Returns the new template, or null if dismissed.
Future<String?> showTemplateDialog(BuildContext context, {required String current}) {
  return showNxPopup<String>(context, builder: (ctx) => _TemplateDialog(current: current));
}

class _TemplateDialog extends StatefulWidget {
  const _TemplateDialog({required this.current});

  final String current;

  @override
  State<_TemplateDialog> createState() => _TemplateDialogState();
}

class _TemplateDialogState extends State<_TemplateDialog> {
  late final TextEditingController _c = TextEditingController(text: widget.current);

  /// Shown under the field when Save was tapped with nothing written.
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// Puts a word like {title} where the cursor is.
  void _insert(String token) {
    final text = _c.text;
    final sel = _c.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    _c.value = TextEditingValue(
      text: text.replaceRange(start, end, token),
      selection: TextSelection.collapsed(offset: start + token.length),
    );
    setState(() => _error = null);
  }

  void _save() {
    final t = _c.text.trim();
    if (t.isEmpty) {
      // An empty name is not saved: the files would silently fall back to the title.
      setState(() => _error = 'Write a name, or tap a word above. "Use the title only" resets it.');
      return;
    }
    Navigator.of(context).pop(t);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('File name', style: AppText.itemTitle),
          const SizedBox(height: 6),
          Text('Tap a word to add it. A name that already exists gets (1), (2) ... added.', style: AppText.metaSmall),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in kNameTokens)
                InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  onTap: () => _insert(t),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.limeSoft,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(color: AppColors.limeBorder),
                    ),
                    child: Text(t, style: AppText.chip.copyWith(color: AppColors.lime)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: AppColors.field,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: AppColors.border),
            ),
            child: TextField(
              controller: _c,
              style: AppText.body,
              cursorColor: AppColors.lime,
              onChanged: (_) => setState(() => _error = null),
              decoration: InputDecoration(
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                hintText: kDefaultNameTemplate,
                hintStyle: AppText.body.copyWith(color: AppColors.muted),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (_error != null)
            Semantics(
              liveRegion: true,
              child: Text(_error!, style: AppText.metaSmall.copyWith(color: AppColors.error)),
            )
          else
            Text('Example: ${fileNamePreview(_c.text)}', style: AppText.metaSmall),
          const SizedBox(height: 16),
          NxButton(label: 'Save', onPressed: _save),
          const SizedBox(height: 4),
          Center(
            child: TextButton(
              onPressed: () {
                _c.text = kDefaultNameTemplate;
                setState(() => _error = null);
              },
              child: Text('Use the title only', style: AppText.body.copyWith(color: AppColors.muted)),
            ),
          ),
        ],
      ),
    );
  }
}
