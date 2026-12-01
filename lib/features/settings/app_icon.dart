import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Which symbol an app icon shows (drawn by NxAppIcon, and by the vector files in the Android
/// project for the real launcher icon).
enum AppIconGlyph { tray, arcs }

/// One of the app icons the user can pick in Settings > App icon.
///
/// [id] is shared with the Kotlin side (AppIcon.kt) and decides which launcher alias is on.
/// Add a new icon in all three places: here, AppIcon.kt and AndroidManifest.xml.
class AppIconChoice {
  const AppIconChoice({
    required this.id,
    required this.label,
    required this.glyph,
    required this.bgTop,
    required this.bgBottom,
    required this.fg,
  });

  final String id;
  final String label;
  final AppIconGlyph glyph;

  /// The background is a soft top-to-bottom gradient (same color twice = a flat color).
  final Color bgTop;
  final Color bgBottom;

  /// Color of the symbol.
  final Color fg;
}

const defaultAppIconId = 'red_tray';

const appIconChoices = <AppIconChoice>[
  AppIconChoice(
    id: 'red_tray',
    label: 'Red',
    glyph: AppIconGlyph.tray,
    bgTop: Color(0xFFFF5D74),
    bgBottom: Color(0xFFFB2640),
    fg: Color(0xFFFFFFFF),
  ),
  AppIconChoice(
    id: 'black_tray',
    label: 'Black',
    glyph: AppIconGlyph.tray,
    bgTop: Color(0xFF000000),
    bgBottom: Color(0xFF000000),
    fg: Color(0xFFFFFFFF),
  ),
  AppIconChoice(
    id: 'white_tray',
    label: 'White',
    glyph: AppIconGlyph.tray,
    bgTop: Color(0xFFFFFFFF),
    bgBottom: Color(0xFFFFFFFF),
    fg: Color(0xFF000000),
  ),
  AppIconChoice(
    id: 'red_arcs',
    label: 'Red waves',
    glyph: AppIconGlyph.arcs,
    bgTop: Color(0xFFFF5D74),
    bgBottom: Color(0xFFFB2640),
    fg: Color(0xFFFFFFFF),
  ),
  AppIconChoice(
    id: 'lime_arcs',
    label: 'Lime waves',
    glyph: AppIconGlyph.arcs,
    bgTop: Color(0xFFDCFF72),
    bgBottom: Color(0xFFB8F200),
    fg: Color(0xFF0A0F1A),
  ),
  AppIconChoice(
    id: 'black_red',
    label: 'Black and red',
    glyph: AppIconGlyph.tray,
    bgTop: Color(0xFF000000),
    bgBottom: Color(0xFF000000),
    fg: Color(0xFFFA2D48),
  ),
];

/// The icon with this id (the first one if the id is unknown).
AppIconChoice appIconById(String id) =>
    appIconChoices.firstWhere((c) => c.id == id, orElse: () => appIconChoices.first);

/// Dart side of the icon switch (Kotlin: AppIcon.kt, channel "nexbyte/app_icon").
/// Outside Android (tests, desktop) every call is a harmless no-op.
class AppIconChannel {
  const AppIconChannel();

  static const _method = MethodChannel('nexbyte/app_icon');

  /// The id of the icon on the home screen now.
  Future<String> current() async {
    try {
      return (await _method.invokeMethod<String>('get')) ?? defaultAppIconId;
    } catch (_) {
      return defaultAppIconId;
    }
  }

  /// Switches the home-screen icon. False if Android refused or there is no native side.
  Future<bool> set(String id) async {
    try {
      return (await _method.invokeMethod<bool>('set', {'id': id})) ?? false;
    } catch (_) {
      return false;
    }
  }
}

final appIconChannelProvider = Provider<AppIconChannel>((ref) => const AppIconChannel());

/// The id of the icon that is on the home screen. Read from Android when the app starts,
/// so it is right even after a reinstall or a restore.
class AppIconNotifier extends Notifier<String> {
  @override
  String build() {
    _load();
    return defaultAppIconId;
  }

  Future<void> _load() async {
    final id = await ref.read(appIconChannelProvider).current();
    state = appIconById(id).id;
  }

  /// Returns true when the icon was changed (or was already the chosen one).
  Future<bool> select(String id) async {
    if (id == state) return true;
    final ok = await ref.read(appIconChannelProvider).set(id);
    if (ok) state = id;
    return ok;
  }
}

final appIconProvider = NotifierProvider<AppIconNotifier, String>(AppIconNotifier.new);
