import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/prefs.dart';

class SettingsState {
  const SettingsState({
    this.quality = 'Best',
    this.wifiOnly = false,
    this.maxDownloads = 2,
    this.autoUpdateCheck = true,
    this.autoUpdateEngine = true,
    this.themeMode = 'dark',
  });

  final String quality;
  final bool wifiOnly;
  final int maxDownloads;
  final bool autoUpdateCheck;

  /// Update yt-dlp in the background (at most once a day, when nothing is downloading).
  final bool autoUpdateEngine;

  /// 'system' follows the phone, or 'light' / 'dark'.
  final String themeMode;

  SettingsState copyWith({
    String? quality,
    bool? wifiOnly,
    int? maxDownloads,
    bool? autoUpdateCheck,
    bool? autoUpdateEngine,
    String? themeMode,
  }) =>
      SettingsState(
        quality: quality ?? this.quality,
        wifiOnly: wifiOnly ?? this.wifiOnly,
        maxDownloads: maxDownloads ?? this.maxDownloads,
        autoUpdateCheck: autoUpdateCheck ?? this.autoUpdateCheck,
        autoUpdateEngine: autoUpdateEngine ?? this.autoUpdateEngine,
        themeMode: themeMode ?? this.themeMode,
      );
}

class SettingsNotifier extends Notifier<SettingsState> {
  @override
  SettingsState build() {
    final p = ref.read(sharedPrefsProvider);
    return SettingsState(
      quality: p.getString('quality') ?? 'Best',
      wifiOnly: p.getBool('wifi_only') ?? false,
      maxDownloads: p.getInt('max_downloads') ?? 2,
      autoUpdateCheck: p.getBool('auto_update') ?? true,
      autoUpdateEngine: p.getBool('auto_update_engine') ?? true,
      themeMode: _validTheme(p.getString('theme_mode')),
    );
  }

  void setQuality(String v) {
    state = state.copyWith(quality: v);
    ref.read(sharedPrefsProvider).setString('quality', v);
  }

  void setWifiOnly(bool v) {
    state = state.copyWith(wifiOnly: v);
    ref.read(sharedPrefsProvider).setBool('wifi_only', v);
  }

  void setMaxDownloads(int v) {
    state = state.copyWith(maxDownloads: v);
    ref.read(sharedPrefsProvider).setInt('max_downloads', v);
  }

  void setThemeMode(String v) {
    final mode = _validTheme(v);
    state = state.copyWith(themeMode: mode);
    ref.read(sharedPrefsProvider).setString('theme_mode', mode);
  }

  void setAutoUpdateEngine(bool v) {
    state = state.copyWith(autoUpdateEngine: v);
    ref.read(sharedPrefsProvider).setBool('auto_update_engine', v);
  }

  void setAutoUpdateCheck(bool v) {
    state = state.copyWith(autoUpdateCheck: v);
    ref.read(sharedPrefsProvider).setBool('auto_update', v);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, SettingsState>(SettingsNotifier.new);

/// Anything unknown (or never saved) means the dark look the app always had.
String _validTheme(String? v) => switch (v) {
      'light' => 'light',
      'system' => 'system',
      _ => 'dark',
    };
