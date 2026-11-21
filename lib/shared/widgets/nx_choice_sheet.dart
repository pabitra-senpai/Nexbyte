import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'nx_radio_row.dart';

/// Bottom sheet with radio rows. Returns the chosen value (or null if dismissed).
Future<T?> showChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required List<(String, T)> options,
  required T selected,
}) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
            child: Text(title, style: AppText.itemTitle),
          ),
          for (var i = 0; i < options.length; i++)
            NxRadioRow(
              label: options[i].$1,
              selected: options[i].$2 == selected,
              showDivider: i < options.length - 1,
              onTap: () => Navigator.of(ctx).pop(options[i].$2),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
