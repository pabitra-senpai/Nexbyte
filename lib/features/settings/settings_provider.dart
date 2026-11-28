import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/file_names.dart';
import '../../data/repositories/prefs.dart';

class SettingsState {
  const SettingsState({
    this.quality = 'Best',
    this.wifiOnly = false,
    this.maxDownloads = 2,
    this.autoUpdateCheck = true,
    this.autoUpdateEngine = true,
    this.themeMode = 'dark',
    this.saveTreeUri,
    this.saveFolderName,
    this.fileNameTemplate = kDefaultNameTemplate,
    this.subLangs = const ['en', 'bn'],
    this.clipboardSuggest = true,
    this.autoRetry = true,
  });

  /// A download that stopped because the connection dropped is tried again by itself,
  /// a few times, waiting longer each time.
  final bool autoRetry;

  /// Home looks at the clipboard when the app opens and offers a link it finds there.
  /// Nothing is stored or sent anywhere.
  final bool clipboardSuggest;

  final String quality;
  final bool wifiOnly;
  final int maxDownloads;
  final bool autoUpdateCheck;

  /// Update yt-dlp in the background (at most once a day, when nothing is downloading).
  final bool autoUpdateEngine;

  /// 'system' follows the phone, or 'light' / 'dark'.
  final String themeMode;

  /// Folder picked by the user (a SAF tree URI), or null for Download/Nexbyte.
  final String? saveTreeUri;
  final String? saveFolderName;

  /// How files are named, for example "{title}_{quality}_{date}".
  final String fileNameTemplate;

  /// Subtitle languages preselected on the Format screen (language codes such as "en").
  final List<String> subLangs;

  SettingsState copyWith({
    String? quality,
    bool? wifiOnly,
    int? maxDownloads,
    bool? autoUpdateCheck,
    bool? autoUpdateEngine,
    String? themeMode,
    String? saveTreeUri,
    String? saveFolderName,
    bool clearSaveFolder = false,
    String? fileNameTemplate,
    List<String>? subLangs,
    bool? clipboardSuggest,
    bool? autoRetry,
  }) =>
      SettingsState(
        clipboardSuggest: clipboardSuggest ?? this.clipboardSuggest,
        autoRetry: autoRetry ?? this.autoRetry,
        quality: quality ?? this.quality,
        wifiOnly: wifiOnly ?? this.wifiOnly,
        maxDownloads: maxDownloads ?? this.maxDownloads,
        autoUpdateCheck: autoUpdateCheck ?? this.autoUpdateCheck,
        autoUpdateEngine: autoUpdateEngine ?? this.autoUpdateEngine,
        themeMode: themeMode ?? this.themeMode,
        saveTreeUri: clearSaveFolder ? null : (saveTreeUri ?? this.saveTreeUri),
        saveFolderName: clearSaveFolder ? null : (saveFolderName ?? this.saveFolderName),
        fileNameTemplate: fileNameTemplate ?? this.fileNameTemplate,
        subLangs: subLangs ?? this.subLangs,
      );
}

class SettingsNotifier extends Notifier<SettingsState> {
  @override
  SettingsState build() {
    final p = ref.read(sharedPrefsProvider);
    return SettingsState(
      quality: p.getString('quality') ?? 'Best',
      wifiOnly: p.getBool('wifi_only') ?? false,
      maxDownloads: (p.getInt('max_downloads') ?? 2).clamp(1, 5).toInt(),
      autoUpdateCheck: p.getBool('auto_update') ?? true,
      autoUpdateEngine: p.getBool('auto_update_engine') ?? true,
      themeMode: _validTheme(p.getString('theme_mode')),
      saveTreeUri: p.getString('save_tree_uri'),
      saveFolderName: p.getString('save_folder_name'),
      fileNameTemplate: p.getString('name_template') ?? kDefaultNameTemplate,
      subLangs: p.getStringList('sub_langs') ?? const ['en', 'bn'],
      clipboardSuggest: p.getBool('clipboard_suggest') ?? true,
      autoRetry: p.getBool('auto_retry') ?? true,
    );
  }

  void setAutoRetry(bool v) {
    state = state.copyWith(autoRetry: v);
    ref.read(sharedPrefsProvider).setBool('auto_retry', v);
  }

  void setClipboardSuggest(bool v) {
    state = state.copyWith(clipboardSuggest: v);
    ref.read(sharedPrefsProvider).setBool('clipboard_suggest', v);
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

  void setSaveFolder(String uri, String name) {
    state = state.copyWith(saveTreeUri: uri, saveFolderName: name);
    final p = ref.read(sharedPrefsProvider);
    p.setString('save_tree_uri', uri);
    p.setString('save_folder_name', name);
  }

  /// Back to Download/Nexbyte.
  void clearSaveFolder() {
    state = state.copyWith(clearSaveFolder: true);
    final p = ref.read(sharedPrefsProvider);
    p.remove('save_tree_uri');
    p.remove('save_folder_name');
  }

  void setFileNameTemplate(String v) {
    final t = v.trim().isEmpty ? kDefaultNameTemplate : v.trim();
    state = state.copyWith(fileNameTemplate: t);
    ref.read(sharedPrefsProvider).setString('name_template', t);
  }

  void setSubLangs(List<String> v) {
    state = state.copyWith(subLangs: v);
    ref.read(sharedPrefsProvider).setStringList('sub_langs', v);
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
