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

  /// The accent: buttons, selected states, links. Bright lime on dark, deeper green on light
  /// (bright lime is unreadable on white).
  final Color lime;
  final Color onLime, text, muted, radioOff, error;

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

  static const dark = AppPalette(
    brightness: Brightness.dark,
    bg: Color(0xFF0B1405),
    surface: Color(0xFF132407),
    surfaceNav: Color(0xFF0F1D06),
    field: Color(0xFF1D390C),
    border: Color(0xFF2E5510),
    lime: Color(0xFFC7F45B),
    onLime: Color(0xFF0B1405),
    text: Color(0xFFEAFED6),
    muted: Color(0xFF9CBA78),
    radioOff: Color(0xFF3A5F12),
    error: Color(0xFFFF6B6B),
    limeSoft: Color(0x1FC7F45B),
    limeBorder: Color(0x33C7F45B),
    limeTrack: Color(0x4DC7F45B),
    scrim: Color(0xB8000000),
    warn: Color(0xFFFFC45A),
    warnSoft: Color(0x14FFC45A),
    warnBorder: Color(0x33FFC45A),
    skeleton: Color(0xFF1F3D0D),
    glassTop: Color(0x2EFFFFFF),
    glassBottom: Color(0x0AFFFFFF),
    glassEdge: [Color(0x8CFFFFFF), Color(0x14FFFFFF), Color(0x14FFFFFF), Color(0x47FFFFFF)],
    glow: [Color(0x24C7F45B), Color(0x368FD728), Color(0x0FC7F45B), Color(0x244A7C0E)],
  );

  /// Light mirrors [dark] token by token: same roles, same lime hue, same green
  /// glows, same frosted-glass recipe (a white tint, a bright rim on the top-left and
  /// bottom-right corners). Only the base flips: a cool off-white instead of near-black,
  /// near-black ink instead of off-white text, and a deeper lime (the bright lime is
  /// unreadable on a light surface; every contrast is checked in test/theme_test.dart).
  static const light = AppPalette(
    brightness: Brightness.light,
    bg: Color(0xFFEAFED6),
    surface: Color(0xFFFFFFFF),
    surfaceNav: Color(0xFFF1FFE2),
    field: Color(0xFFEAFED6),
    border: Color(0xFFC3E3A0),
    lime: Color(0xFF4A7C0E),
    onLime: Color(0xFFEAFED6),
    text: Color(0xFF0B1405),
    muted: Color(0xFF476328),
    radioOff: Color(0xFFA9CF84),
    error: Color(0xFFC9271B),
    limeSoft: Color(0x1F4A7C0E),
    limeBorder: Color(0x334A7C0E),
    limeTrack: Color(0x4D4A7C0E),
    scrim: Color(0x8F0B1405),
    warn: Color(0xFF9A5B00),
    warnSoft: Color(0x149A5B00),
    warnBorder: Color(0x339A5B00),
    skeleton: Color(0xFFDAF3BD),
    glassTop: Color(0xCCFFFFFF),
    glassBottom: Color(0x73FFFFFF),
    glassEdge: [Color(0xFFFFFFFF), Color(0x1F476328), Color(0x1F476328), Color(0xE6FFFFFF)],
    glow: [Color(0x528FD728), Color(0x368FD728), Color(0x24C7F45B), Color(0x244A7C0E)],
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
  static const limeBright = Color(0xFFC7F45B);
  static const onPhoto = Color(0xFFEAFED6);
  static const photoPill = Color(0xCC0B1405);
}
