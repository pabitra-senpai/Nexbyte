import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/prefs.dart';

class SettingsState {
  const SettingsState({
    this.quality = 'Best',
    this.wifiOnly = false,
    this.maxDownloads = 2,
    this.autoUpdateCheck = true,
  });

  final String quality;
  final bool wifiOnly;
  final int maxDownloads;
  final bool autoUpdateCheck;

  SettingsState copyWith({String? quality, bool? wifiOnly, int? maxDownloads, bool? autoUpdateCheck}) =>
      SettingsState(
        quality: quality ?? this.quality,
        wifiOnly: wifiOnly ?? this.wifiOnly,
        maxDownloads: maxDownloads ?? this.maxDownloads,
        autoUpdateCheck: autoUpdateCheck ?? this.autoUpdateCheck,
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

  void setAutoUpdateCheck(bool v) {
    state = state.copyWith(autoUpdateCheck: v);
    ref.read(sharedPrefsProvider).setBool('auto_update', v);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, SettingsState>(SettingsNotifier.new);
