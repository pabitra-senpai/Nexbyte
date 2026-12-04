import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_log.dart';
import '../../data/engine/engine_channel.dart';
import '../../data/models/media_models.dart';
import '../../data/repositories/prefs.dart';
import '../../data/repositories/record_store.dart';

/// How the Library list is ordered. [newest] keeps the list's own order (newest saved first).
enum LibrarySort { newest, oldest, title, size, kind }

String librarySortLabel(LibrarySort s) => switch (s) {
      LibrarySort.newest => 'Newest',
      LibrarySort.oldest => 'Oldest',
      LibrarySort.title => 'Title A-Z',
      LibrarySort.size => 'Size (largest)',
      LibrarySort.kind => 'Type',
    };

/// Returns a sorted copy. Ties are broken by the list's own order, so the result is stable.
List<LibraryItem> sortLibrary(List<LibraryItem> items, LibrarySort sort) {
  final indexed = [for (var i = 0; i < items.length; i++) (i, items[i])];
  int byOrder((int, LibraryItem) a, (int, LibraryItem) b) => a.$1.compareTo(b.$1);
  switch (sort) {
    case LibrarySort.newest:
      break;
    case LibrarySort.oldest:
      indexed.sort((a, b) => byOrder(b, a));
    case LibrarySort.title:
      indexed.sort((a, b) {
        final c = a.$2.title.toLowerCase().compareTo(b.$2.title.toLowerCase());
        return c != 0 ? c : byOrder(a, b);
      });
    case LibrarySort.size:
      // Files with an unknown size go last.
      indexed.sort((a, b) {
        final c = (b.$2.sizeBytes ?? -1).compareTo(a.$2.sizeBytes ?? -1);
        return c != 0 ? c : byOrder(a, b);
      });
    case LibrarySort.kind:
      indexed.sort((a, b) {
        final c = a.$2.kind.index.compareTo(b.$2.kind.index);
        return c != 0 ? c : byOrder(a, b);
      });
  }
  return [for (final e in indexed) e.$2];
}

class LibraryNotifier extends Notifier<List<LibraryItem>> {
  /// Deleted items stay on the phone for this long so Undo can bring them back.
  static const undoWindow = Duration(seconds: 6);
  final Map<String, _PendingDelete> _pending = {};

  /// A file checked less than this long ago is not asked about again by [refreshExistence]
  /// (switching tabs back and forth would otherwise ask the phone about every file each time).
  static const recheckAfter = Duration(seconds: 20);

  /// How many files are asked about at the same time.
  static const _parallelChecks = 6;

  final Map<String, DateTime> _checkedAt = {}; // when each file was last asked about
  Future<void>? _refreshing;

  @override
  List<LibraryItem> build() {
    ref.onDispose(() {
      for (final p in _pending.values) {
        p.timer.cancel(); // file was not deleted yet: it simply stays
      }
      _pending.clear();
    });
    final rows = ref.read(recordStoreProvider).load(kLibraryCollection);
    final out = <LibraryItem>[];
    for (final e in rows) {
      try {
        out.add(LibraryItem.fromJson(e));
      } catch (_) {
        // One damaged row must not hide the others.
        AppLog.add('storage', 'Skipped one unreadable library row');
      }
    }
    return out;
  }

  /// Items waiting for their undo window are still saved, so if the app is
  /// closed meanwhile they come back instead of being lost with the file kept.
  void _save() => ref.read(recordStoreProvider).save(
        kLibraryCollection,
        [for (final i in state) i.toJson(), for (final p in _pending.values) p.item.toJson()],
      );

  void add(LibraryItem item) {
    // The same file can be reported twice (event + completion record): keep one row.
    if (state.any((i) => i.uri == item.uri)) return;
    state = [item, ...state];
    _save();
  }

  /// Adds the items of a backup. A file that is already listed (same uri) is skipped.
  /// Returns how many were added. The list stays newest first.
  int merge(Iterable<LibraryItem> items) {
    final known = {for (final i in state) i.uri, for (final p in _pending.values) p.item.uri};
    final added = <LibraryItem>[];
    for (final i in items) {
      if (known.add(i.uri)) added.add(i);
    }
    if (added.isEmpty) return 0;
    final all = [...state, ...added]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    state = all;
    _save();
    return added.length;
  }

  /// Hides the item now and deletes the file after [undoWindow],
  /// unless [undoDelete] is called first.
  void delete(LibraryItem item) {
    final index = state.indexWhere((i) => i.id == item.id);
    if (index < 0) return;
    state = [...state]..removeAt(index);
    _pending[item.id]?.timer.cancel();
    _pending[item.id] = _PendingDelete(item, index, Timer(undoWindow, () => _finalizeDelete(item.id)));
    _save();
  }

  /// Brings back an item deleted a moment ago. Returns false if it is too late.
  bool undoDelete(String id) {
    final p = _pending.remove(id);
    if (p == null) return false;
    p.timer.cancel();
    final list = [...state];
    list.insert(p.index.clamp(0, list.length), p.item);
    state = list;
    _save();
    return true;
  }

  Future<void> _finalizeDelete(String id) async {
    final p = _pending.remove(id);
    if (p == null) return;
    try {
      await ref.read(engineProvider).deleteFile(p.item.uri, p.item.path);
    } catch (_) {}
    _save();
  }

  /// Deletes several files at once. Each one gets the same undo window as a single delete.
  void deleteMany(List<LibraryItem> items) {
    for (final item in items) {
      delete(item);
    }
  }

  /// Brings back files deleted a moment ago (undo for [deleteMany]). Returns how many came back.
  int undoDeleteMany(List<String> ids) {
    var restored = 0;
    // Newest deletion first, so every item returns to its own place in the list.
    for (final id in ids.reversed) {
      if (undoDelete(id)) restored++;
    }
    return restored;
  }

  /// Removes records only, for example of files that no longer exist. Files stay untouched.
  void removeRecords(Iterable<String> ids) {
    final gone = ids.toSet();
    if (gone.isEmpty) return;
    state = [for (final i in state) if (!gone.contains(i.id)) i];
    _save();
  }

  /// Removes the records of every file that is missing. Returns how many were removed.
  int removeMissing() {
    final ids = [for (final i in state) if (i.missing) i.id];
    removeRecords(ids);
    return ids.length;
  }

  /// Removes records only. Files stay on the phone.
  void clear() {
    state = const [];
    _save();
  }

  /// Checks one file right now. If it is gone, marks it missing and returns false.
  /// Used before open / share, because the list is only re-checked when the tab opens.
  Future<bool> ensureExists(LibraryItem item) async {
    var exists = true;
    try {
      exists = await ref.read(engineProvider).fileExists(item.uri, item.path);
    } catch (_) {}
    _checkedAt[item.id] = DateTime.now();
    if (!exists) _setMissing({item.id: true});
    return exists;
  }

  void _setMissing(Map<String, bool> missing) {
    state = [for (final i in state) missing.containsKey(i.id) ? i.copyWith(missing: missing[i.id]) : i];
  }

  /// Marks items whose file was deleted outside the app.
  ///
  /// Files checked in the last [recheckAfter] are skipped (pass [force] to check every file), a few
  /// files are asked about at the same time (one slow check holds up only its own turn), and the
  /// list is only touched when something actually changed, so the screen does not rebuild for nothing.
  /// A second call while a check is running joins that check.
  Future<void> refreshExistence({bool force = false}) =>
      _refreshing ??= _refresh(force).whenComplete(() => _refreshing = null);

  Future<void> _refresh(bool force) async {
    final engine = ref.read(engineProvider);
    // A few passes: files added while the first pass ran (a restore, a finished download) are checked too.
    for (var pass = 0; pass < 3; pass++) {
      final now = DateTime.now();
      final todo = [
        for (final i in state)
          if ((force && pass == 0) || _checkedAt[i.id] == null || now.difference(_checkedAt[i.id]!) >= recheckAfter) i,
      ];
      if (todo.isEmpty) return;
      final gone = <String, bool>{};
      var next = 0;
      Future<void> worker() async {
        while (next < todo.length) {
          final i = todo[next++];
          var exists = true;
          try {
            exists = await engine.fileExists(i.uri, i.path);
          } catch (_) {}
          gone[i.id] = !exists;
          _checkedAt[i.id] = DateTime.now();
        }
      }

      await Future.wait([for (var w = 0; w < math.min(_parallelChecks, todo.length); w++) worker()]);
      // Apply to the current list (it may have changed while checking), and only where it differs.
      final changes = {
        for (final i in state)
          if (gone.containsKey(i.id) && gone[i.id] != i.missing) i.id: gone[i.id]!,
      };
      if (changes.isNotEmpty) _setMissing(changes);
    }
  }
}

class _PendingDelete {
  _PendingDelete(this.item, this.index, this.timer);
  final LibraryItem item;
  final int index;
  final Timer timer;
}

final libraryProvider = NotifierProvider<LibraryNotifier, List<LibraryItem>>(LibraryNotifier.new);

/// The chosen sort order, remembered between launches.
class LibrarySortNotifier extends Notifier<LibrarySort> {
  static const _key = 'library_sort';

  @override
  LibrarySort build() {
    final name = ref.read(sharedPrefsProvider).getString(_key);
    return LibrarySort.values.firstWhere((v) => v.name == name, orElse: () => LibrarySort.newest);
  }

  void set(LibrarySort v) {
    state = v;
    ref.read(sharedPrefsProvider).setString(_key, v.name);
  }
}

final librarySortProvider = NotifierProvider<LibrarySortNotifier, LibrarySort>(LibrarySortNotifier.new);
