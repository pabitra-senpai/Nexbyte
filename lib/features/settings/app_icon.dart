import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One of the app icons the user can pick in Settings > App icon.
///
/// Every icon shows the same symbol, the Nexbyte cube with a notch (drawn by NxAppIcon, and by the
/// vector files in the Android project for the real launcher icon). The icons differ in colors.
///
/// [id] is shared with the Kotlin side (AppIcon.kt) and decides which launcher alias is on.
/// Add a new icon in all three places: here, AppIcon.kt and AndroidManifest.xml.
class AppIconChoice {
  const AppIconChoice({
    required this.id,
    required this.label,
    required this.bgTop,
    required this.bgBottom,
    required this.top,
    required this.left,
    required this.right,
  });

  final String id;
  final String label;

  /// The background is a soft top-to-bottom gradient (same color twice = a flat color).
  final Color bgTop;
  final Color bgBottom;

  /// The three faces of the cube: the top one and the left and right sides.
  /// A face may be translucent, so it takes a shade of the background.
  final Color top;
  final Color left;
  final Color right;
}

const defaultAppIconId = 'red_tray';

const appIconChoices = <AppIconChoice>[
  AppIconChoice(
    id: 'red_tray',
    label: 'Red',
    bgTop: Color(0xFFFF5D74),
    bgBottom: Color(0xFFFB2640),
    top: Color(0xFFFFFFFF),
    left: Color(0x8CFFFFFF),
    right: Color(0xCCFFFFFF),
  ),
  AppIconChoice(
    id: 'black_tray',
    label: 'Black',
    bgTop: Color(0xFF000000),
    bgBottom: Color(0xFF000000),
    top: Color(0xFFFFFFFF),
    left: Color(0xFFA3162B),
    right: Color(0xFFFB2640),
  ),
  AppIconChoice(
    id: 'white_tray',
    label: 'White',
    bgTop: Color(0xFFFFFFFF),
    bgBottom: Color(0xFFFFFFFF),
    top: Color(0xFF000000),
    left: Color(0x80000000),
    right: Color(0xBF000000),
  ),
  AppIconChoice(
    id: 'red_arcs',
    label: 'Crimson',
    bgTop: Color(0xFFC8203A),
    bgBottom: Color(0xFF8B1124),
    top: Color(0xFFFFFFFF),
    left: Color(0x8CFFFFFF),
    right: Color(0xCCFFFFFF),
  ),
  AppIconChoice(
    id: 'lime_arcs',
    label: 'Lime',
    bgTop: Color(0xFFDCFF72),
    bgBottom: Color(0xFFB8F200),
    top: Color(0xFF0A0F1A),
    left: Color(0x800A0F1A),
    right: Color(0xBF0A0F1A),
  ),
  AppIconChoice(
    id: 'black_red',
    label: 'Black and red',
    bgTop: Color(0xFF000000),
    bgBottom: Color(0xFF000000),
    top: Color(0xFFFA2D48),
    left: Color(0x8CFA2D48),
    right: Color(0xCCFA2D48),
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
