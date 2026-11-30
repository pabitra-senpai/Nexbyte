import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A small error log that stays on the phone. Nothing is sent anywhere: the person opens
/// Settings > Error log, copies the text and pastes it where they choose (a GitHub issue, a chat).
///
/// What goes in: when something failed, which site, the error code and the short technical
/// detail. Links are replaced by `<link>` before they are stored, so the log does not reveal
/// what was downloaded. The log keeps the last [maxEntries] entries, so it cannot grow forever.
class AppLog {
  AppLog._();

  static const _key = 'app_log_v1';
  static const maxEntries = 100;
  static const maxEntryLength = 400;

  static SharedPreferences? _prefs;
  static final List<String> _entries = [];

  /// Goes up every time the log changes, so a screen showing the entry count can rebuild.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// Loads the saved log. Called once at start (main.dart). Before that, entries are kept in
  /// memory only.
  static void attach(SharedPreferences prefs) {
    _prefs = prefs;
    final saved = prefs.getStringList(_key) ?? const <String>[];
    // Anything logged before the saved log was loaded stays (newest last).
    final early = [for (final e in _entries) if (!saved.contains(e)) e];
    _entries
      ..clear()
      ..addAll(saved)
      ..addAll(early);
    _trim();
    revision.value++;
  }

  /// Newest last.
  static List<String> get entries => List.unmodifiable(_entries);

  static bool get isEmpty => _entries.isEmpty;

  static int get length => _entries.length;

  /// Adds one line: `2026-11-28 18:20:11 · kind · detail`.
  static void add(String kind, String detail, {DateTime? now}) {
    final t = (now ?? DateTime.now()).toLocal();
    final line = '${_stamp(t)} · $kind · ${redact(detail)}';
    _entries.add(line.length > maxEntryLength ? '${line.substring(0, maxEntryLength)}…' : line);
    _trim();
    revision.value++;
    _save();
  }

  static Future<void> clear() async {
    _entries.clear();
    revision.value++;
    await _prefs?.remove(_key);
  }

  /// The text the person copies: a header (so a bug report says which version it is about)
  /// followed by the entries, newest first.
  static String export({required String appVersion, required String engineVersion}) {
    final b = StringBuffer()
      ..writeln('Nexbyte $appVersion · yt-dlp $engineVersion')
      ..writeln('Links are hidden in this log. Nothing was sent anywhere.')
      ..writeln();
    if (_entries.isEmpty) {
      b.writeln('No errors recorded.');
    } else {
      for (final e in _entries.reversed) {
        b.writeln(e);
      }
    }
    return b.toString().trimRight();
  }

  /// Replaces web links (and anything that looks like a file path in a link) with `<link>`,
  /// and collapses line breaks so one entry stays one line.
  static String redact(String text) {
    return text
        .replaceAll(RegExp(r'(https?|content|file)://\S+', caseSensitive: false), '<link>')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static void _trim() {
    if (_entries.length > maxEntries) {
      _entries.removeRange(0, _entries.length - maxEntries);
    }
  }

  static void _save() {
    final p = _prefs;
    if (p == null) return;
    // Fire and forget: the log must never get in the way of what it is describing.
    p.setStringList(_key, _entries).catchError((_) => false);
  }

  static String _stamp(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }
}
