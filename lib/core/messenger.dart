import 'package:material_ui/material_ui.dart';

/// Lets code outside the widget tree (share intake, services) show snackbars.
final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

void showToast(String message) {
  rootMessengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
