import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// How the status bar and the navigation bar look for the active palette.
///
/// [insets] is the system's view padding. When the app is drawn behind the navigation bar (edge
/// to edge, so the system reports room for it) the bar is see-through. On Android versions that
/// do not draw behind it, nothing is reported and the bar takes the app's own navigation color.
///
/// Behind the bar the system keeps its own contrast scrim (it draws one only for the three-button
/// bar, at the bottom or at the side in landscape, never for gesture navigation), so the buttons
/// stay readable over any page. The status bar gets no scrim: the app's blur does that job.
SystemUiOverlayStyle systemBarsStyle(Brightness brightness, EdgeInsets insets) {
  final icons = brightness == Brightness.dark ? Brightness.light : Brightness.dark;
  final behind = insets.bottom > 0 || insets.left > 0 || insets.right > 0;
  final navColor = behind ? Colors.transparent : AppColors.surfaceNav;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: icons,
    statusBarBrightness: brightness, // iOS reads this one
    // Android must not add its own gray layer: the app's veil gives the contrast.
    systemStatusBarContrastEnforced: false,
    systemNavigationBarColor: navColor,
    systemNavigationBarDividerColor: navColor,
    systemNavigationBarIconBrightness: icons,
    systemNavigationBarContrastEnforced: behind,
  );
}
