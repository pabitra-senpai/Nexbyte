import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Text styles. Two bundled fonts (see assets/fonts):
/// - Inter (an iOS-like system look): headings, brand name, buttons, body text, labels and navigation.
/// Sora and Manrope are still bundled but no longer used by the text styles.
///
/// Styles that carry a text color are getters (the color follows the active theme),
/// so they cannot be used inside a `const` expression.
abstract final class AppText {
  static const display = 'Inter';
  static const _b = 'Inter';

  static TextStyle get title => TextStyle(fontFamily: display, fontSize: 26, height: 1.2, letterSpacing: -0.4, fontWeight: FontWeight.w700, color: AppColors.text);
  static TextStyle get headline => TextStyle(fontFamily: display, fontSize: 31, height: 1.18, letterSpacing: -0.8, fontWeight: FontWeight.w700, color: AppColors.text);
  /// iOS-style large title of a tab screen (Downloads, Library, Settings) and the Home heading.
  static TextStyle get largeTitle => TextStyle(fontFamily: display, fontSize: 30, height: 1.2, letterSpacing: -0.7, fontWeight: FontWeight.w700, color: AppColors.text);
  static TextStyle get appName => TextStyle(fontFamily: display, fontSize: 19, letterSpacing: -0.2, fontWeight: FontWeight.w700, color: AppColors.text);
  static TextStyle get sectionLabel => TextStyle(fontFamily: _b, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.2, color: AppColors.muted);
  static TextStyle get body => TextStyle(fontFamily: _b, fontSize: 15, height: 1.4, fontWeight: FontWeight.w500, color: AppColors.text);
  static TextStyle get bodyStrong => TextStyle(fontFamily: _b, fontSize: 15, height: 1.35, fontWeight: FontWeight.w700, color: AppColors.text);
  static TextStyle get itemTitle => TextStyle(fontFamily: display, fontSize: 16, height: 1.3, letterSpacing: -0.1, fontWeight: FontWeight.w600, color: AppColors.text);
  static TextStyle get meta => TextStyle(fontFamily: _b, fontSize: 14, height: 1.45, fontWeight: FontWeight.w500, color: AppColors.muted);
  static TextStyle get metaSmall => TextStyle(fontFamily: _b, fontSize: 13, height: 1.4, fontWeight: FontWeight.w500, color: AppColors.muted);
  static const button = TextStyle(fontFamily: display, fontSize: 15, letterSpacing: 0.1, fontWeight: FontWeight.w600);
  static const chip = TextStyle(fontFamily: _b, fontSize: 13, fontWeight: FontWeight.w600);
  static const nav = TextStyle(fontFamily: _b, fontSize: 11, letterSpacing: 0.2, fontWeight: FontWeight.w600);
}
