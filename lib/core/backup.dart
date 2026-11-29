import 'dart:convert';

import '../data/models/media_models.dart';

/// Backup of the download history (Library) and the settings, as one JSON text file.
///
/// The person saves it where they choose (and restores from it); nothing goes to a cloud, which
/// is why Android's own cloud backup stays off. Left out on purpose: login cookies, the chosen
/// download folder (the access to it cannot be moved to another install), the list of running
/// downloads, and the error log.
class Backup {
  Backup({required this.settings, required this.library});

  /// Preference key -> value, already checked (see [backupSettingKeys]).
  final Map<String, Object> settings;
  final List<LibraryItem> library;

  static const format = 'nexbyte-backup';
  static const version = 1;

  /// The settings that are backed up (the type of each is checked in [_typeOk]).
  static const backupSettingKeys = <String>[
    'quality',
    'wifi_only',
    'max_downloads',
    'auto_update',
    'auto_update_engine',
    'theme_mode',
    'name_template',
    'sub_langs',
    'clipboard_suggest',
    'auto_retry',
  ];

  /// [readPref] gives the stored value of a preference key (or null).
  static String build({
    required Object? Function(String key) readPref,
    required List<LibraryItem> library,
    required String appVersion,
    DateTime? now,
  }) {
    final settings = <String, Object>{};
    for (final key in backupSettingKeys) {
      final v = _normalize(readPref(key));
      if (v != null && _typeOk(key, v)) settings[key] = v;
    }
    return const JsonEncoder.withIndent('  ').convert({
      'format': format,
      'version': version,
      'app': appVersion,
      'createdAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
      'settings': settings,
      'library': [for (final i in library) i.toJson()],
    });
  }

  /// Reads a backup. Throws a [FormatException] with a readable message when the text is not
  /// a Nexbyte backup. Unknown or wrongly typed settings are skipped; so are broken library rows.
  static Backup parse(String text) {
    final Object? root;
    try {
      root = jsonDecode(text);
    } catch (_) {
      throw const FormatException('This file is not a Nexbyte backup');
    }
    if (root is! Map || root['format'] != format) {
      throw const FormatException('This file is not a Nexbyte backup');
    }
    final v = root['version'];
    if (v is! int || v > version) {
      throw const FormatException('This backup was made by a newer version of Nexbyte. Update the app first');
    }

    final settings = <String, Object>{};
    final rawSettings = root['settings'];
    if (rawSettings is Map) {
      for (final key in backupSettingKeys) {
        final value = _normalize(rawSettings[key]);
        if (value != null && _typeOk(key, value)) settings[key] = value;
      }
    }
    // Same limits the Settings screen itself keeps.
    final max = settings['max_downloads'];
    if (max is int) settings['max_downloads'] = max.clamp(1, 5).toInt();

    final library = <LibraryItem>[];
    final rawLibrary = root['library'];
    if (rawLibrary is List) {
      for (final e in rawLibrary) {
        try {
          final item = LibraryItem.fromJson(Map<String, dynamic>.from(e as Map));
          if (item.uri.isNotEmpty) library.add(item);
        } catch (_) {
          // a broken row does not stop the restore
        }
      }
    }
    return Backup(settings: settings, library: library);
  }

  /// A list of text becomes a real `List<String>` (a list read from JSON, or written as a
  /// literal, is often a `List<dynamic>` at run time, which `is List<String>` would refuse).
  static Object? _normalize(Object? v) {
    if (v is List && v.every((e) => e is String)) return List<String>.from(v);
    return v;
  }

  static bool _typeOk(String key, Object v) => switch (key) {
        'quality' || 'theme_mode' || 'name_template' => v is String,
        'wifi_only' || 'auto_update' || 'auto_update_engine' || 'clipboard_suggest' || 'auto_retry' => v is bool,
        'max_downloads' => v is int,
        'sub_langs' => v is List<String>,
        _ => false,
      };

  /// File name for a new backup, such as `nexbyte-backup-2026-11-28.json`.
  static String fileName([DateTime? now]) {
    final t = (now ?? DateTime.now()).toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'nexbyte-backup-${t.year}-${two(t.month)}-${two(t.day)}.json';
  }
}
