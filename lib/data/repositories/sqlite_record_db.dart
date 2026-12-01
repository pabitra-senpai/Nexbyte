import 'package:sqflite/sqflite.dart';

import 'record_store.dart';

/// [RecordDb] on SQLite (the sqflite plugin). One table holds the rows of every collection:
/// `records(collection, id, pos, json)`, and `meta` holds the "old data imported" marks.
class SqliteRecordDb implements RecordDb {
  SqliteRecordDb._(this._db);

  final Database _db;

  /// Opens (and creates, the first time) `nexbyte.db` in the app's database folder.
  static Future<SqliteRecordDb> open() async {
    final dir = await getDatabasesPath();
    final db = await openDatabase(
      '$dir/nexbyte.db',
      version: 1,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE records(collection TEXT NOT NULL, id TEXT NOT NULL, pos INTEGER NOT NULL, '
          'json TEXT NOT NULL, PRIMARY KEY(collection, id))',
        );
        await db.execute('CREATE INDEX records_pos ON records(collection, pos)');
        await db.execute('CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)');
      },
    );
    return SqliteRecordDb._(db);
  }

  static String _markKey(String collection) => 'migrated_$collection';

  @override
  Future<Map<String, StoredRow>> readRows(String collection) async {
    final result = await _db.query('records', where: 'collection = ?', whereArgs: [collection]);
    return {
      for (final r in result) r['id']! as String: StoredRow(r['pos']! as int, r['json']! as String),
    };
  }

  @override
  Future<bool> isMigrated(String collection) async {
    final result = await _db.query('meta', where: 'key = ?', whereArgs: [_markKey(collection)]);
    return result.isNotEmpty;
  }

  @override
  Future<void> apply(String collection, RowDiff diff, {bool markMigrated = false}) {
    return _db.transaction((txn) async {
      final batch = txn.batch();
      for (final id in diff.deletes) {
        batch.delete('records', where: 'collection = ? AND id = ?', whereArgs: [collection, id]);
      }
      diff.upserts.forEach((id, row) {
        batch.insert(
          'records',
          {'collection': collection, 'id': id, 'pos': row.pos, 'json': row.json},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      });
      if (markMigrated) {
        batch.insert(
          'meta',
          {'key': _markKey(collection), 'value': '1'},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }
}
