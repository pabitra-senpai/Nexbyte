import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_radius.dart';

/// Material theme for one palette. Widgets that use AppColors / AppText directly read the
/// active palette; this covers what Material draws itself (switches, snackbars, selection).
ThemeData buildTheme(AppPalette p) {
  final isDark = p.brightness == Brightness.dark;
  final base = isDark ? const ColorScheme.dark() : const ColorScheme.light();
  final scheme = base.copyWith(
    primary: p.lime,
    onPrimary: p.onLime,
    surface: p.bg,
    onSurface: p.text,
    error: p.error,
    outline: p.border,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: p.brightness,
    fontFamily: 'Inter',
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent, // the animated backdrop (see app.dart) shows through
    splashFactory: InkRipple.splashFactory,
    dividerColor: p.border,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.lime,
      selectionHandleColor: p.lime,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.lime : p.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.limeTrack : p.surface,
      ),
      trackOutlineColor: WidgetStateProperty.all(p.border),
    ),
    snackBarTheme: SnackBarThemeData(
      // Transparent: the liquid-glass pill is drawn by nxSnackBar (core/messenger.dart).
      backgroundColor: Colors.transparent,
      elevation: 0,
      contentTextStyle: TextStyle(color: p.text, fontFamily: 'Inter'),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sheet)),
    ),
  );
}
