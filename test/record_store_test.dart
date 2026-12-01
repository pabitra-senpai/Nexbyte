import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/data/repositories/record_store.dart';
import 'package:nexbyte/features/library/library_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// An in-memory stand-in for SQLite. Records every [apply], and can be told to fail.
class FakeRecordDb implements RecordDb {
  final Map<String, Map<String, StoredRow>> tables = {};
  final Set<String> marks = {};
  final List<({String collection, RowDiff diff, bool mark})> applied = [];

  /// Fails this many [apply] calls before working (a crash during the import or a write).
  int failApplies = 0;

  /// Pretends to write but keeps nothing (the import cannot be verified).
  bool dropWrites = false;

  @override
  Future<Map<String, StoredRow>> readRows(String collection) async => Map.of(tables[collection] ?? {});

  @override
  Future<bool> isMigrated(String collection) async => marks.contains(collection);

  @override
  Future<void> apply(String collection, RowDiff diff, {bool markMigrated = false}) async {
    if (failApplies > 0) {
      failApplies--;
      throw StateError('disk error');
    }
    applied.add((collection: collection, diff: diff, mark: markMigrated));
    if (dropWrites) return;
    final t = tables.putIfAbsent(collection, () => {});
    for (final id in diff.deletes) {
      t.remove(id);
    }
    t.addAll(diff.upserts);
    if (markMigrated) marks.add(collection);
  }
}

Map<String, dynamic> row(String id, {String title = 't'}) => {'id': id, 'title': title};

Future<SharedPreferences> prefsWith(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

LibraryItem item(String id, int ms) => LibraryItem(
      id: id,
      title: 'Video $id',
      kind: MediaKind.video,
      meta: 'MP4 · YouTube',
      uri: 'content://media/$id',
      path: '',
      mime: 'video/mp4',
      createdAt: DateTime.fromMillisecondsSinceEpoch(ms),
      sizeBytes: 1000 + ms,
    );

void main() {
  group('parseLegacyRows', () {
    test('null, empty and "[]" are simply empty, not broken', () {
      for (final raw in [null, '', '[]']) {
        final r = parseLegacyRows(raw);
        expect(r.rows, isEmpty);
        expect(r.broken, isFalse);
      }
    });

    test('keeps order, skips entries without a String id, removes duplicate ids', () {
      final r = parseLegacyRows(jsonEncode([row('a'), 5, {'title': 'no id'}, row('b'), row('a', title: 'dup'), {'id': 7}]));
      expect(r.rows.map((e) => e['id']), ['a', 'b']);
      expect(r.rows.first['title'], 't'); // the first copy wins
      expect(r.skipped, 3);
      expect(r.broken, isFalse);
    });

    test('text that is not a JSON list is broken', () {
      expect(parseLegacyRows('{not json').broken, isTrue);
      expect(parseLegacyRows('{"a":1}').broken, isTrue);
    });
  });

  group('diffRows', () {
    test('writes only new, changed or moved rows and lists removed ids', () {
      final saved = encodeRows([row('a'), row('b'), row('c')]);
      final next = encodeRows([row('b'), row('a'), row('d'), row('c', title: 'changed')]);
      final d = diffRows(saved, next);
      expect(d.upserts.keys.toSet(), {'a', 'b', 'c', 'd'}); // a, b moved; c changed; d new
      expect(d.deletes, isEmpty);

      final same = diffRows(saved, encodeRows([row('a'), row('b'), row('c')]));
      expect(same.isEmpty, isTrue);

      final removed = diffRows(saved, encodeRows([row('a'), row('b')]));
      expect(removed.upserts, isEmpty);
      expect(removed.deletes, ['c']);
    });
  });

  group('one-time migration of library_v1 / downloads_v1', () {
    test('imports every old row in order, marks it done and keeps the old copy', () async {
      final lib = [row('3'), row('2'), row('1')];
      final dl = [row('x'), row('y')];
      final prefs = await prefsWith({'library_v1': jsonEncode(lib), 'downloads_v1': jsonEncode(dl)});
      final db = FakeRecordDb();

      final store = await DbRecordStore.open(db, prefs);

      expect(store.load(kLibraryCollection).map((e) => e['id']), ['3', '2', '1']);
      expect(store.load(kDownloadsCollection).map((e) => e['id']), ['x', 'y']);
      expect(db.marks, {kLibraryCollection, kDownloadsCollection});
      // The old data is untouched (rollback / safety copy).
      expect(prefs.getString('library_v1'), jsonEncode(lib));
      expect(prefs.getString('downloads_v1'), jsonEncode(dl));
    });

    test('runs only once: later changes to the old blob are ignored', () async {
      final prefs = await prefsWith({'library_v1': jsonEncode([row('1')])});
      final db = FakeRecordDb();
      await DbRecordStore.open(db, prefs);
      final before = db.applied.length;

      await prefs.setString('library_v1', jsonEncode([row('1'), row('2'), row('3')]));
      final again = await DbRecordStore.open(db, prefs);

      expect(again.load(kLibraryCollection).map((e) => e['id']), ['1']);
      expect(db.applied.length, before);
    });

    test('nothing to import still marks the collections done', () async {
      final prefs = await prefsWith({});
      final db = FakeRecordDb();
      final store = await DbRecordStore.open(db, prefs);
      expect(store.load(kLibraryCollection), isEmpty);
      expect(db.marks, {kLibraryCollection, kDownloadsCollection});
    });

    test('a broken old blob is left alone and NOT marked, so it is looked at again', () async {
      final prefs = await prefsWith({'library_v1': '{broken'});
      final db = FakeRecordDb();
      final store = await DbRecordStore.open(db, prefs);
      expect(store.load(kLibraryCollection), isEmpty);
      expect(db.marks.contains(kLibraryCollection), isFalse);
      expect(prefs.getString('library_v1'), '{broken');
    });

    test('a crash during the import loses nothing: the next launch imports again', () async {
      final lib = [row('2'), row('1')];
      final prefs = await prefsWith({'library_v1': jsonEncode(lib)});
      final db = FakeRecordDb()..failApplies = 1;

      await expectLater(DbRecordStore.open(db, prefs), throwsA(isA<StateError>()));
      expect(db.marks, isEmpty);
      expect(prefs.getString('library_v1'), jsonEncode(lib));

      final store = await DbRecordStore.open(db, prefs); // the next launch
      expect(store.load(kLibraryCollection).map((e) => e['id']), ['2', '1']);
    });

    test('an import that cannot be read back throws (the app then keeps the old storage)', () async {
      final prefs = await prefsWith({'library_v1': jsonEncode([row('1'), row('2')])});
      final db = FakeRecordDb()..dropWrites = true;
      await expectLater(DbRecordStore.open(db, prefs), throwsA(isA<StateError>()));
    });
  });

  group('writing', () {
    test('only changed rows are written, together, after save()', () async {
      final prefs = await prefsWith({'library_v1': jsonEncode([row('c'), row('b'), row('a')])});
      final db = FakeRecordDb();
      final store = await DbRecordStore.open(db, prefs, delay: const Duration(days: 1));
      db.applied.clear();

      // Three quick changes: a new item, then a title edit, then the same list again.
      store.save(kLibraryCollection, [row('d'), row('c'), row('b'), row('a')]);
      store.save(kLibraryCollection, [row('d', title: 'new'), row('c'), row('b'), row('a')]);
      expect(db.applied, isEmpty, reason: 'nothing is written before the delay or a flush');

      await store.flush();

      expect(db.applied.length, 1, reason: 'one batch, not one write per change');
      final d = db.applied.single.diff;
      // d is new at position 0, and c, b, a moved down by one.
      expect(d.upserts.keys.toSet(), {'d', 'c', 'b', 'a'});
      expect(jsonDecode(d.upserts['d']!.json)['title'], 'new');
      expect(store.load(kLibraryCollection).map((e) => e['id']), ['d', 'c', 'b', 'a']);

      db.applied.clear();
      await store.flush(); // nothing changed since
      expect(db.applied, isEmpty);
    });

    test('deleting an item removes only its row', () async {
      final prefs = await prefsWith({'downloads_v1': jsonEncode([row('b'), row('a')])});
      final db = FakeRecordDb();
      final store = await DbRecordStore.open(db, prefs, delay: const Duration(days: 1));
      db.applied.clear();

      store.save(kDownloadsCollection, [row('b')]);
      await store.flush();

      expect(db.applied.single.diff.deletes, ['a']);
      expect(db.applied.single.diff.upserts, isEmpty);
      expect(db.tables[kDownloadsCollection]!.keys, ['b']);
    });

    test('the timer writes by itself after the delay', () async {
      final prefs = await prefsWith({});
      final db = FakeRecordDb();
      final store = await DbRecordStore.open(db, prefs, delay: const Duration(milliseconds: 10));
      db.applied.clear();

      store.save(kLibraryCollection, [row('a')]);
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(db.tables[kLibraryCollection]!.keys, ['a']);
    });

    test('a failed write is retried with the next flush and nothing is lost', () async {
      final prefs = await prefsWith({});
      final db = FakeRecordDb();
      final store = await DbRecordStore.open(db, prefs, delay: const Duration(days: 1));

      store.save(kLibraryCollection, [row('a')]);
      db.failApplies = 1;
      await store.flush(); // fails, stays pending
      expect(db.tables[kLibraryCollection] ?? {}, isEmpty);

      await store.flush(); // works now
      expect(db.tables[kLibraryCollection]!.keys, ['a']);
    });
  });

  group('the Library on top of the store (no history lost)', () {
    test('an existing library_v1 list appears in libraryProvider after the migration', () async {
      final items = [item('3', 3000), item('2', 2000), item('1', 1000)];
      final prefs = await prefsWith({'library_v1': jsonEncode([for (final i in items) i.toJson()])});
      final store = await DbRecordStore.open(FakeRecordDb(), prefs, delay: const Duration(days: 1));

      final c = ProviderContainer(overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        recordStoreProvider.overrideWithValue(store),
      ]);
      addTearDown(c.dispose);

      final lib = c.read(libraryProvider);
      expect(lib.map((i) => i.id), ['3', '2', '1']);
      expect(lib.first.title, 'Video 3');
      expect(lib.first.sizeBytes, 4000);
      expect(lib.first.createdAt.millisecondsSinceEpoch, 3000);
    });

    test('add() reaches the database and survives a restart', () async {
      final prefs = await prefsWith({});
      final db = FakeRecordDb();
      final store = await DbRecordStore.open(db, prefs, delay: const Duration(days: 1));
      final c = ProviderContainer(overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        recordStoreProvider.overrideWithValue(store),
      ]);
      addTearDown(c.dispose);

      c.read(libraryProvider.notifier).add(item('1', 1000));
      c.read(libraryProvider.notifier).add(item('2', 2000));
      await store.flush();

      final reopened = await DbRecordStore.open(db, prefs, delay: const Duration(days: 1));
      final c2 = ProviderContainer(overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        recordStoreProvider.overrideWithValue(reopened),
      ]);
      addTearDown(c2.dispose);
      expect(c2.read(libraryProvider).map((i) => i.id), ['2', '1']);
    });

    test('the default store is still SharedPreferences, in the old format', () async {
      final prefs = await prefsWith({});
      final c = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);

      c.read(libraryProvider.notifier).add(item('1', 1000));

      final saved = jsonDecode(prefs.getString('library_v1')!) as List;
      expect(saved.single['id'], '1');
    });
  });
}
