import 'package:material_ui/material_ui.dart';

/// One complete set of brand colors. Two exist: [dark] and [light].
class AppPalette {
  const AppPalette({
    required this.brightness,
    required this.bg,
    required this.surface,
    required this.surfaceNav,
    required this.field,
    required this.border,
    required this.lime,
    required this.onLime,
    required this.text,
    required this.muted,
    required this.radioOff,
    required this.error,
    required this.success,
    required this.onSuccess,
    required this.limeSoft,
    required this.limeBorder,
    required this.limeTrack,
    required this.scrim,
    required this.warn,
    required this.warnSoft,
    required this.warnBorder,
    required this.skeleton,
    required this.glassTop,
    required this.glassBottom,
    required this.glassEdge,
    required this.glow,
  });

  final Brightness brightness;
  final Color bg, surface, surfaceNav, border;

  /// Fill of text inputs: a step lighter than the card they sit on, so a field stands out.
  final Color field;

  /// The accent: buttons, selected states, links. White on dark, black on light.
  final Color lime;
  final Color onLime, text, muted, radioOff, error;

  /// "On" / "done" green (switch track, finished badge, active dot) and the mark drawn on it.
  /// Light and dark each keep the mark at 4.5:1 or better against the green.
  final Color success, onSuccess;

  /// Faint / medium tints of [lime] and a switch track.
  final Color limeSoft, limeBorder, limeTrack;

  /// Dim layer behind dialogs and the update screen.
  final Color scrim;

  /// Amber used for "coming soon".
  final Color warn, warnSoft, warnBorder;

  /// Middle color of the loading skeleton.
  final Color skeleton;

  /// Frosted glass: fill (top-left to bottom-right) and edge (4 stops).
  final Color glassTop, glassBottom;
  final List<Color> glassEdge;

  /// The four soft glows of the animated background.
  final List<Color> glow;

  /// "BitChord" palette (dark): pure black base, iOS system greys (cards 1C1C1E), and a white accent.
  /// The token names keep their old "lime" wording so no widget needs to change.
  static const dark = AppPalette(
    brightness: Brightness.dark,
    bg: Color(0xFF000000),
    surface: Color(0xFF1C1C1E),
    surfaceNav: Color(0xFF1C1C1E),
    field: Color(0xFF2C2C2E),
    border: Color(0xFF38383A),
    lime: Color(0xFFFFFFFF),
    onLime: Color(0xFF000000),
    text: Color(0xFFFFFFFF),
    muted: Color(0xFF9A9AA0),
    radioOff: Color(0xFF48484A),
    error: Color(0xFFFF6B6B),
    success: Color(0xFF34C759),
    onSuccess: Color(0xFF000000),
    limeSoft: Color(0x1FFFFFFF),
    limeBorder: Color(0x33FFFFFF),
    limeTrack: Color(0x4DFFFFFF),
    scrim: Color(0xB8000000),
    warn: Color(0xFFFFC45A),
    warnSoft: Color(0x14FFC45A),
    warnBorder: Color(0x33FFC45A),
    skeleton: Color(0xFF2C2C2E),
    glassTop: Color(0x2EFFFFFF),
    glassBottom: Color(0x0AFFFFFF),
    glassEdge: [Color(0x8CFFFFFF), Color(0x14FFFFFF), Color(0x14FFFFFF), Color(0x47FFFFFF)],
    glow: [Color(0x14FFFFFF), Color(0x0DFFFFFF), Color(0x08FFFFFF), Color(0x0DFFFFFF)],
  );

  /// "BitChord" palette (light): iOS grouped grey base (F2F2F7), white cards, and a black accent. Mirrors [dark]
  /// token by token (every contrast is checked in test/theme_test.dart).
  static const light = AppPalette(
    brightness: Brightness.light,
    bg: Color(0xFFF2F2F7),
    surface: Color(0xFFFFFFFF),
    surfaceNav: Color(0xFFFFFFFF),
    field: Color(0xFFF2F2F7),
    border: Color(0xFFE5E5EA),
    lime: Color(0xFF000000),
    onLime: Color(0xFFFFFFFF),
    text: Color(0xFF000000),
    muted: Color(0xFF6B6B70),
    radioOff: Color(0xFFC7C7CC),
    error: Color(0xFFC9271B),
    success: Color(0xFF1B7F37),
    onSuccess: Color(0xFFFFFFFF),
    limeSoft: Color(0x1F000000),
    limeBorder: Color(0x33000000),
    limeTrack: Color(0x4D000000),
    scrim: Color(0x8F000000),
    warn: Color(0xFF9A5B00),
    warnSoft: Color(0x149A5B00),
    warnBorder: Color(0x339A5B00),
    skeleton: Color(0xFFE5E5EA),
    glassTop: Color(0xCCFFFFFF),
    glassBottom: Color(0x73FFFFFF),
    glassEdge: [Color(0xFFFFFFFF), Color(0x1F6E6E73), Color(0x1F6E6E73), Color(0xE6FFFFFF)],
    glow: [Color(0x0A000000), Color(0x08000000), Color(0x05000000), Color(0x08000000)],
  );
}

/// Brand colors, read as AppColors.bg, AppColors.lime, ... They follow the palette that is
/// active now (see [use], called by NexbyteApp), so they are NOT const: never write `const`
/// in front of an expression that contains an AppColors value.
abstract final class AppColors {
  static AppPalette _p = AppPalette.dark;

  static AppPalette get palette => _p;
  static Brightness get brightness => _p.brightness;

  /// Makes the palette of [b] the active one. Does not rebuild anything by itself.
  static void use(Brightness b) => _p = b == Brightness.dark ? AppPalette.dark : AppPalette.light;

  static Color get bg => _p.bg;
  static Color get surface => _p.surface;
  static Color get surfaceNav => _p.surfaceNav;
  static Color get field => _p.field;
  static Color get border => _p.border;
  static Color get lime => _p.lime;
  static Color get onLime => _p.onLime;
  static Color get text => _p.text;
  static Color get muted => _p.muted;
  static Color get radioOff => _p.radioOff;
  static Color get error => _p.error;
  static Color get success => _p.success;
  static Color get onSuccess => _p.onSuccess;
  static Color get limeSoft => _p.limeSoft;
  static Color get limeBorder => _p.limeBorder;
  static Color get limeTrack => _p.limeTrack;
  static Color get scrim => _p.scrim;
  static Color get warn => _p.warn;
  static Color get warnSoft => _p.warnSoft;
  static Color get warnBorder => _p.warnBorder;
  static Color get skeleton => _p.skeleton;
  static Color get glassTop => _p.glassTop;
  static Color get glassBottom => _p.glassBottom;
  static List<Color> get glassEdge => _p.glassEdge;
  static List<Color> get glow => _p.glow;

  /// Same in both themes: for things drawn on top of photos / dark pills.
  static const limeBright = Color(0xFFFFFFFF);
  static const onPhoto = Color(0xFFFFFFFF);
  static const photoPill = Color(0xCC000000);
}
