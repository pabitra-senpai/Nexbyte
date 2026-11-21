import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Text styles from the design system (Inter).
abstract final class AppText {
  static const _f = 'Inter';

  static const title = TextStyle(fontFamily: _f, fontSize: 28, fontWeight: FontWeight.w700, color: AppColors.text);
  static const headline = TextStyle(fontFamily: _f, fontSize: 32, height: 1.15, fontWeight: FontWeight.w700, color: AppColors.text);
  static const appName = TextStyle(fontFamily: _f, fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.text);
  static const sectionLabel = TextStyle(fontFamily: _f, fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.4, color: AppColors.muted);
  static const body = TextStyle(fontFamily: _f, fontSize: 15, color: AppColors.text);
  static const bodyStrong = TextStyle(fontFamily: _f, fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text);
  static const itemTitle = TextStyle(fontFamily: _f, fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.text);
  static const meta = TextStyle(fontFamily: _f, fontSize: 14, color: AppColors.muted);
  static const metaSmall = TextStyle(fontFamily: _f, fontSize: 13, color: AppColors.muted);
  static const button = TextStyle(fontFamily: _f, fontSize: 16, fontWeight: FontWeight.w600);
  static const chip = TextStyle(fontFamily: _f, fontSize: 13, fontWeight: FontWeight.w500);
  static const nav = TextStyle(fontFamily: _f, fontSize: 11, fontWeight: FontWeight.w500);
}
