import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Text styles. One bundled font (see assets/fonts): Inter (an iOS-like system look) for
/// headings, brand name, buttons, body text, labels and navigation.
///
/// Styles that carry a text color are getters (the color follows the active theme),
/// so they cannot be used inside a `const` expression.
abstract final class AppText {
  static const display = 'Inter';
  static const _b = 'Inter';

  /// The type scale (UI checklist M-11). Every font size in the app is one of these steps; a
  /// screen that needs another size picks the nearest step instead of writing a number.
  /// Small text: caption 11, small 12, compact 13, base 14, body 15, large 16.
  /// Headings: sheet title 19, title 26, large title 30. Big numbers: hero 34 (update screen), 44 (speed).
  static const double caption = 11;
  static const double small = 12;
  static const double compact = 13;
  static const double base = 14;
  static const double bodySize = 15;
  static const double large = 16;
  static const double sheetTitle = 19;
  static const double titleSize = 26;
  static const double largeTitleSize = 30;
  static const double hero = 34;
  static const double heroNumber = 44;

  static TextStyle get title => TextStyle(fontFamily: display, fontSize: AppText.titleSize, height: 1.2, letterSpacing: -0.4, fontWeight: FontWeight.w700, color: AppColors.text);
  /// iOS-style large title of a tab screen (Downloads, Library, Settings) and the Home heading.
  static TextStyle get largeTitle => TextStyle(fontFamily: display, fontSize: AppText.largeTitleSize, height: 1.2, letterSpacing: -0.7, fontWeight: FontWeight.w700, color: AppColors.text);
  static TextStyle get appName => TextStyle(fontFamily: display, fontSize: AppText.sheetTitle, letterSpacing: -0.2, fontWeight: FontWeight.w700, color: AppColors.text);
  static TextStyle get sectionLabel => TextStyle(fontFamily: _b, fontSize: AppText.small, fontWeight: FontWeight.w600, letterSpacing: 1.2, color: AppColors.muted);
  static TextStyle get body => TextStyle(fontFamily: _b, fontSize: AppText.bodySize, height: 1.4, fontWeight: FontWeight.w500, color: AppColors.text);
  static TextStyle get bodyStrong => TextStyle(fontFamily: _b, fontSize: AppText.bodySize, height: 1.35, fontWeight: FontWeight.w700, color: AppColors.text);
  static TextStyle get itemTitle => TextStyle(fontFamily: display, fontSize: AppText.large, height: 1.3, letterSpacing: -0.1, fontWeight: FontWeight.w600, color: AppColors.text);
  static TextStyle get meta => TextStyle(fontFamily: _b, fontSize: AppText.base, height: 1.45, fontWeight: FontWeight.w500, color: AppColors.muted);
  static TextStyle get metaSmall => TextStyle(fontFamily: _b, fontSize: AppText.compact, height: 1.4, fontWeight: FontWeight.w500, color: AppColors.muted);
  static const button = TextStyle(fontFamily: display, fontSize: AppText.bodySize, letterSpacing: 0.1, fontWeight: FontWeight.w600);
  static const chip = TextStyle(fontFamily: _b, fontSize: AppText.compact, fontWeight: FontWeight.w600);
  static const nav = TextStyle(fontFamily: _b, fontSize: AppText.caption, letterSpacing: 0.2, fontWeight: FontWeight.w600);
}
