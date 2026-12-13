import 'package:material_ui/material_ui.dart';

import '../shared/widgets/nx_glass.dart';
import 'theme/app_colors.dart';
import 'theme/app_radius.dart';
import 'theme/app_text.dart';

/// Lets code outside the widget tree (share intake, services) show snackbars.
final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Every toast in the app is built here: a pill that floats over the page (solid, or glass when
/// [NxGlass.liquid] is on). The SnackBar itself is transparent; the pill (and the optional action)
/// live in its content.
SnackBar nxSnackBar({
  required String message,
  Duration duration = const Duration(seconds: 4),
  String? actionLabel,
  VoidCallback? onAction,
}) {
  return SnackBar(
    backgroundColor: Colors.transparent,
    elevation: 0,
    clipBehavior: Clip.none, // the glass casts a soft shadow outside its edge
    behavior: SnackBarBehavior.floating,
    margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
    padding: EdgeInsets.zero,
    // A snackbar that has an action stays on screen forever unless this is false.
    persist: false,
    duration: duration,
    content: NxGlass(
      radius: AppRadius.sheet,
      blur: 14,
      lifted: true,
      padding: EdgeInsets.fromLTRB(16, 10, actionLabel == null ? 16 : 8, 10),
      child: Row(
        children: [
          Expanded(child: Text(message, style: AppText.body.copyWith(fontSize: AppText.base))),
          if (actionLabel != null)
            SnackBarAction(label: actionLabel, textColor: AppColors.lime, onPressed: onAction ?? () {}),
        ],
      ),
    ),
  );
}

/// A plain toast. When it reports something that has a natural next step, [actionLabel] and
/// [onAction] add one button (for example "Share" after a backup was saved). A toast with a button
/// stays a little longer, so there is time to reach it.
void showToast(String message, {String? actionLabel, VoidCallback? onAction}) {
  final hasAction = actionLabel != null && onAction != null;
  rootMessengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      nxSnackBar(
        message: message,
        duration: hasAction ? const Duration(seconds: 6) : const Duration(seconds: 4),
        actionLabel: hasAction ? actionLabel : null,
        onAction: hasAction ? onAction : null,
      ),
    );
}

/// The Undo toast leaves the screen a little before the undo window of the feature closes,
/// because a snackbar's own timer only starts after its slide-in animation. This way the button
/// is never visible when it can no longer do anything.
const Duration kUndoToastLead = Duration(milliseconds: 500);

/// Snackbar with an "Undo" action (used after destructive actions like cancel or delete).
/// [undoWindow] is how long the feature really keeps the item (for example
/// `DownloadsNotifier.undoWindow`), so the button disappears when Undo stops working.
void showUndoToast(String message, VoidCallback onUndo, {required Duration undoWindow}) {
  final shown = undoWindow - kUndoToastLead;
  rootMessengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      nxSnackBar(
        message: message,
        duration: shown > Duration.zero ? shown : undoWindow,
        actionLabel: 'Undo',
        onAction: onUndo,
      ),
    );
}
