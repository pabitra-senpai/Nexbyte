import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text.dart';

/// The one search field of the app (Library, "1,000+ more" sites, playlist search).
///
/// A rounded field with a search icon on the left. A clear button (a 44 px touch area) shows
/// on the right while there are words in it. The clear button always empties the field itself
/// and then calls [onClear], so every screen clears the same way.
///
/// [semanticsLabel] is what a screen reader says for the field (default: [hint]).
class NxSearchField extends StatefulWidget {
  const NxSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.onClear,
    this.focusNode,
    this.semanticsLabel,
    this.clearTooltip = 'Clear search',
    this.textInputAction = TextInputAction.search,
    this.minHeight = 50,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  /// Called after the clear button emptied the field (the screen resets its own query here).
  final VoidCallback? onClear;
  final FocusNode? focusNode;
  final String? semanticsLabel;
  final String clearTooltip;
  final TextInputAction textInputAction;
  final double minHeight;

  @override
  State<NxSearchField> createState() => _NxSearchFieldState();
}

class _NxSearchFieldState extends State<NxSearchField> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onText);
  }

  @override
  void didUpdateWidget(NxSearchField old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onText);
      widget.controller.addListener(_onText);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    super.dispose();
  }

  // The clear button follows the text, whoever changes it (typing, a screen resetting the field).
  void _onText() {
    if (mounted) setState(() {});
  }

  Widget _withLabel(Widget field) {
    final label = widget.semanticsLabel;
    if (label == null || label == widget.hint) return field;
    return Semantics(label: label, child: field);
  }

  @override
  Widget build(BuildContext context) {
    final hasText = widget.controller.text.isNotEmpty;
    return Container(
      constraints: BoxConstraints(minHeight: widget.minHeight),
      padding: EdgeInsets.fromLTRB(14, 0, hasText ? 2 : 14, 0),
      decoration: BoxDecoration(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.border, width: 0.5),
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, color: AppColors.muted, size: 20),
          const SizedBox(width: 8),
          Expanded(
            // The hint is already announced by the text field itself. A separate label is added
            // only when a screen gives a different one, so a screen reader never says it twice.
            child: _withLabel(
              TextField(
                controller: widget.controller,
                focusNode: widget.focusNode,
                style: AppText.body,
                cursorColor: AppColors.lime,
                textInputAction: widget.textInputAction,
                onChanged: widget.onChanged,
                decoration: InputDecoration(
                  hintText: widget.hint,
                  hintStyle: AppText.meta,
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ),
          if (hasText)
            IconButton(
              tooltip: widget.clearTooltip,
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              onPressed: () {
                widget.controller.clear();
                widget.onChanged('');
                widget.onClear?.call();
              },
              icon: Icon(Icons.close_rounded, color: AppColors.muted, size: 20),
            ),
        ],
      ),
    );
  }
}
