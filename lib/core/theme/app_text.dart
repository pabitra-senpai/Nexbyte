import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Text styles. Two bundled fonts (see assets/fonts):
/// - Sora: display font for headings, brand name, buttons.
/// - Manrope: clean reading font for body text, labels and navigation.
abstract final class AppText {
  static const display = 'Sora';
  static const _b = 'Manrope';

  static const title = TextStyle(fontFamily: display, fontSize: 26, height: 1.2, letterSpacing: -0.4, fontWeight: FontWeight.w700, color: AppColors.text);
  static const headline = TextStyle(fontFamily: display, fontSize: 31, height: 1.18, letterSpacing: -0.8, fontWeight: FontWeight.w700, color: AppColors.text);
  static const appName = TextStyle(fontFamily: display, fontSize: 19, letterSpacing: -0.2, fontWeight: FontWeight.w700, color: AppColors.text);
  static const sectionLabel = TextStyle(fontFamily: _b, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.4, color: AppColors.muted);
  static const body = TextStyle(fontFamily: _b, fontSize: 15, height: 1.4, fontWeight: FontWeight.w500, color: AppColors.text);
  static const bodyStrong = TextStyle(fontFamily: _b, fontSize: 15, height: 1.35, fontWeight: FontWeight.w700, color: AppColors.text);
  static const itemTitle = TextStyle(fontFamily: display, fontSize: 16, height: 1.3, letterSpacing: -0.1, fontWeight: FontWeight.w600, color: AppColors.text);
  static const meta = TextStyle(fontFamily: _b, fontSize: 14, height: 1.45, fontWeight: FontWeight.w500, color: AppColors.muted);
  static const metaSmall = TextStyle(fontFamily: _b, fontSize: 13, height: 1.4, fontWeight: FontWeight.w500, color: AppColors.muted);
  static const button = TextStyle(fontFamily: display, fontSize: 15, letterSpacing: 0.1, fontWeight: FontWeight.w600);
  static const chip = TextStyle(fontFamily: _b, fontSize: 13, fontWeight: FontWeight.w600);
  static const nav = TextStyle(fontFamily: _b, fontSize: 11, letterSpacing: 0.2, fontWeight: FontWeight.w600);
}
