import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_log.dart';
import 'prefs.dart';

/// Where the Library list and the download queue are kept.
///
/// Both used to be one big JSON text in SharedPreferences, rewritten completely on every change
/// (a 200-video playlist finishing meant 200 rewrites of an ever longer text). A [RecordStore]
/// keeps one row per item; the SQLite version only writes the rows that changed, in one batch,
/// shortly after the last change.
///
/// The notifiers stay synchronous: [load] answers from memory, [save] returns at once.
abstract class RecordStore {
  /// The rows of [collection] in their saved order (newest first for both lists).
  List<Map<String, dynamic>> load(String collection);

  /// Replaces the rows of [collection]. Every row needs a String `id`.
  void save(String collection, List<Map<String, dynamic>> rows);

  /// Writes anything still waiting (called when the app goes to the background).
  Future<void> flush() async {}
}

/// Collections and the SharedPreferences keys the old versions used for them.
/// The keys are also what [PrefsRecordStore] still uses, and what the one-time migration reads.
const String kLibraryCollection = 'library';
const String kDownloadsCollection = 'downloads';
const Map<String, String> kLegacyPrefsKeys = {
  kLibraryCollection: 'library_v1',
  kDownloadsCollection: 'downloads_v1',
};

/// The default store, and the fallback when SQLite cannot be opened: exactly the old behaviour.
final recordStoreProvider = Provider<RecordStore>((ref) => PrefsRecordStore(ref.read(sharedPrefsProvider)));

// ---------------------------------------------------------------- legacy JSON blob

/// What was found in an old JSON blob.
class LegacyRows {
  const LegacyRows(this.rows, {this.skipped = 0, this.broken = false});

  /// Rows that are objects with a String `id`, in the blob's order, duplicates removed.
  final List<Map<String, dynamic>> rows;

  /// Entries that were not usable rows (not an object, or no String id).
  final int skipped;

  /// True when the text is not a JSON list at all. Nothing can be imported from it.
  final bool broken;
}

/// Reads an old blob (`[{...}, {...}]`). null or empty text = nothing there (not broken).
LegacyRows parseLegacyRows(String? raw) {
  if (raw == null || raw.isEmpty) return const LegacyRows([]);
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    return const LegacyRows([], broken: true);
  }
  if (decoded is! List) return const LegacyRows([], broken: true);
  final rows = <Map<String, dynamic>>[];
  final seen = <String>{};
  var skipped = 0;
  for (final e in decoded) {
    if (e is Map && e['id'] is String) {
      final row = Map<String, dynamic>.from(e);
      if (seen.add(row['id'] as String)) rows.add(row);
    } else {
      skipped++;
    }
  }
  return LegacyRows(rows, skipped: skipped);
}

/// The old storage: one JSON text per collection in SharedPreferences.
class PrefsRecordStore implements RecordStore {
  PrefsRecordStore(this._prefs);

  final SharedPreferences _prefs;

  @override
  List<Map<String, dynamic>> load(String collection) =>
      parseLegacyRows(_prefs.getString(kLegacyPrefsKeys[collection]!)).rows;

  @override
  void save(String collection, List<Map<String, dynamic>> rows) {
    _prefs.setString(kLegacyPrefsKeys[collection]!, jsonEncode(rows));
  }

  @override
  Future<void> flush() async {}
}

// ---------------------------------------------------------------- row diff

/// One saved row: its place in the list and its JSON text.
class StoredRow {
  const StoredRow(this.pos, this.json);

  final int pos;
  final String json;

  @override
  bool operator ==(Object other) => other is StoredRow && other.pos == pos && other.json == json;

  @override
  int get hashCode => Object.hash(pos, json);
}

/// What has to be written to get from the saved rows to a new list.
class RowDiff {
  const RowDiff({required this.upserts, required this.deletes});

  /// id -> new row (new, moved or changed).
  final Map<String, StoredRow> upserts;

  /// ids that are gone.
  final List<String> deletes;

  bool get isEmpty => upserts.isEmpty && deletes.isEmpty;
}

/// Turns a list of rows into id -> [StoredRow] (position = index in the list).
Map<String, StoredRow> encodeRows(List<Map<String, dynamic>> rows) {
  final out = <String, StoredRow>{};
  for (var i = 0; i < rows.length; i++) {
    final id = rows[i]['id'];
    if (id is! String) continue; // never stored: it could not be found again
    out[id] = StoredRow(i, jsonEncode(rows[i]));
  }
  return out;
}

/// Only what changed: untouched rows are not written again.
RowDiff diffRows(Map<String, StoredRow> saved, Map<String, StoredRow> next) {
  final upserts = <String, StoredRow>{};
  next.forEach((id, row) {
    if (saved[id] != row) upserts[id] = row;
  });
  return RowDiff(upserts: upserts, deletes: [for (final id in saved.keys) if (!next.containsKey(id)) id]);
}

// ---------------------------------------------------------------- database

/// The few database operations the store needs. SQLite implements it (see sqlite_record_db.dart);
/// tests use an in-memory copy, so the migration and write logic below is tested without a phone.
abstract class RecordDb {
  /// Saved rows of [collection], id -> row.
  Future<Map<String, StoredRow>> readRows(String collection);

  /// True when the old JSON blob of [collection] was already imported (or there was none).
  Future<bool> isMigrated(String collection);

  /// Applies [diff] to [collection] in ONE transaction. With [markMigrated] the "imported" mark
  /// is written in the same transaction, so a crash can never leave "marked but empty".
  Future<void> apply(String collection, RowDiff diff, {bool markMigrated = false});
}

/// SQLite-backed [RecordStore]: rows are held in memory (so reads are instant and synchronous),
/// and changes are written to the database in batches.
class DbRecordStore implements RecordStore {
  DbRecordStore._(this._db, this._rows, this._saved, {required this.delay});

  final RecordDb _db;
  final Duration delay;
  final Map<String, List<Map<String, dynamic>>> _rows;

  /// What the database holds right now (as far as this store knows), per collection.
  final Map<String, Map<String, StoredRow>> _saved;
  final Set<String> _dirty = {};
  Timer? _timer;
  Future<void> _writes = Future.value();

  /// Loads both collections, importing the old JSON blobs first when that has not happened yet.
  ///
  /// The old blob is NEVER removed or changed: it stays in SharedPreferences as a safety copy,
  /// so a failed or interrupted import loses nothing and is simply tried again next launch.
  /// Throws when the database cannot be trusted (the caller then uses [PrefsRecordStore]).
  static Future<DbRecordStore> open(
    RecordDb db,
    SharedPreferences prefs, {
    Duration delay = const Duration(milliseconds: 400),
  }) async {
    final rows = <String, List<Map<String, dynamic>>>{};
    final saved = <String, Map<String, StoredRow>>{};
    for (final c in kLegacyPrefsKeys.keys) {
      var stored = await db.readRows(c);
      if (!await db.isMigrated(c)) {
        stored = await _migrate(db, prefs, c, stored);
      }
      saved[c] = stored;
      rows[c] = _decode(stored);
    }
    return DbRecordStore._(db, rows, saved, delay: delay);
  }

  static Future<Map<String, StoredRow>> _migrate(
    RecordDb db,
    SharedPreferences prefs,
    String collection,
    Map<String, StoredRow> existing,
  ) async {
    final legacy = parseLegacyRows(prefs.getString(kLegacyPrefsKeys[collection]!));
    if (legacy.broken) {
      // Unreadable old data: leave it alone (not marked, so it is looked at again next launch).
      AppLog.add('storage', 'Old $collection data could not be read; kept as it is');
      return existing;
    }
    // A database row (written after a half-finished earlier attempt) wins over the blob copy.
    final imported = encodeRows(legacy.rows);
    existing.forEach((id, row) => imported[id] = row);
    final ordered = imported.entries.toList()..sort((a, b) => a.value.pos.compareTo(b.value.pos));
    final fresh = <String, StoredRow>{
      for (var i = 0; i < ordered.length; i++) ordered[i].key: StoredRow(i, ordered[i].value.json),
    };
    await db.apply(collection, diffRows(existing, fresh), markMigrated: true);

    // Verify before trusting it: every imported id must be readable back.
    final back = await db.readRows(collection);
    if (back.length != fresh.length || fresh.keys.any((id) => !back.containsKey(id))) {
      throw StateError('Import of $collection did not verify (${back.length} of ${fresh.length} rows)');
    }
    if (legacy.skipped > 0) {
      AppLog.add('storage', '${legacy.skipped} unusable $collection entries were not imported');
    }
    return back;
  }

  static List<Map<String, dynamic>> _decode(Map<String, StoredRow> stored) {
    final ordered = stored.values.toList()..sort((a, b) => a.pos.compareTo(b.pos));
    final out = <Map<String, dynamic>>[];
    for (final r in ordered) {
      try {
        out.add(Map<String, dynamic>.from(jsonDecode(r.json) as Map));
      } catch (_) {
        // one damaged row must not hide the others
      }
    }
    return out;
  }

  @override
  List<Map<String, dynamic>> load(String collection) => List.of(_rows[collection] ?? const []);

  @override
  void save(String collection, List<Map<String, dynamic>> rows) {
    _rows[collection] = List.of(rows);
    _dirty.add(collection);
    _timer ??= Timer(delay, () {
      _timer = null;
      unawaited(flush());
    });
  }

  @override
  Future<void> flush() {
    _timer?.cancel();
    _timer = null;
    // One write at a time, in order, so a slow write can never be overtaken by a newer one.
    return _writes = _writes.then((_) => _flushNow());
  }

  Future<void> _flushNow() async {
    for (final c in _dirty.toList()) {
      _dirty.remove(c);
      try {
        final next = encodeRows(_rows[c] ?? const []);
        final diff = diffRows(_saved[c] ?? const {}, next);
        if (diff.isEmpty) continue;
        await _db.apply(c, diff);
        _saved[c] = next;
      } catch (e) {
        _dirty.add(c); // try again with the next change or flush
        AppLog.add('storage', 'Could not save $c: $e');
      }
    }
  }
}
