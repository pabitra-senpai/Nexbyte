import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'nx_choice_sheet.dart';

/// The app's confirmation popup. Returns true only if the person confirmed.
///
/// One policy for every action that removes or stops something:
///  * Harm that cannot be undone (deleting a saved file, clearing history, clearing the error log):
///    ask first with this popup ([destructive] = true). Where the app can bring the thing back for a
///    few seconds, it also offers Undo afterwards (deleting files, clearing the lists).
///  * A task the person can simply start again (cancel a download, remove a failed row) or a list entry
///    whose file is already gone (Library > Remove from the list): no question, only Undo in a toast
///    (`showUndoToast`).
///  * A large action that is not harmful but easy to do by mistake (share more than 50 files,
///    add 20 or more downloads): ask once, say the number, and let them go back.
/// [destructive] colors the confirm button red (delete, cancel, remove).
Future<bool> showNxConfirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'OK',
  String cancelLabel = 'Cancel',
  bool destructive = false,
}) async {
  // The same popup as every other popup in the app (see showNxPopup).
  final ok = await showNxPopup<bool>(
    context,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 22, 16, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppText.itemTitle),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(message, style: AppText.meta),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(cancelLabel, style: TextStyle(color: AppColors.muted)),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(confirmLabel, style: TextStyle(color: destructive ? AppColors.error : AppColors.lime)),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  return ok == true;
}
