import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

ThemeData buildDarkTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.lime,
    onPrimary: AppColors.onLime,
    surface: AppColors.bg,
    onSurface: AppColors.text,
    error: AppColors.error,
    outline: AppColors.border,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: 'Manrope',
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent, // the animated backdrop (see app.dart) shows through
    splashFactory: InkRipple.splashFactory,
    dividerColor: AppColors.border,
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.lime,
      selectionHandleColor: AppColors.lime,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.lime : AppColors.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? const Color(0x4DC6FF3D) : AppColors.surface,
      ),
      trackOutlineColor: WidgetStateProperty.all(AppColors.border),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.surface,
      contentTextStyle: const TextStyle(color: AppColors.text, fontFamily: 'Manrope'),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
