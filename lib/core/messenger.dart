import 'package:material_ui/material_ui.dart';

import '../shared/widgets/nx_glass.dart';
import 'theme/app_colors.dart';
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
      radius: 28,
      blur: 14,
      lifted: true,
      padding: EdgeInsets.fromLTRB(16, 10, actionLabel == null ? 16 : 8, 10),
      child: Row(
        children: [
          Expanded(child: Text(message, style: AppText.body.copyWith(fontSize: 14))),
          if (actionLabel != null)
            SnackBarAction(label: actionLabel, textColor: AppColors.lime, onPressed: onAction ?? () {}),
        ],
      ),
    ),
  );
}

void showToast(String message) {
  rootMessengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(nxSnackBar(message: message));
}

/// Snackbar with an "Undo" action (used after destructive actions like cancel).
void showUndoToast(String message, VoidCallback onUndo, {Duration duration = const Duration(seconds: 5)}) {
  rootMessengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      nxSnackBar(message: message, duration: duration, actionLabel: 'Undo', onAction: onUndo),
    );
}
