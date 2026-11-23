import 'package:material_ui/material_ui.dart';

import 'theme/app_colors.dart';

/// Lets code outside the widget tree (share intake, services) show snackbars.
final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

void showToast(String message) {
  rootMessengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Snackbar with an "Undo" action (used after destructive actions like cancel).
void showUndoToast(String message, VoidCallback onUndo, {Duration duration = const Duration(seconds: 5)}) {
  rootMessengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: duration,
        // A SnackBar with an action stays on screen forever unless this is false.
        persist: false,
        action: SnackBarAction(label: 'Undo', textColor: AppColors.lime, onPressed: onUndo),
      ),
    );
}
