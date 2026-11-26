import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/engine/engine_channel.dart';
import '../../data/models/media_models.dart';
import '../../data/repositories/prefs.dart';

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

/// What the saved files add up to. Missing files take no space, so they are only counted.
class LibraryStats {
  const LibraryStats({
    required this.totalBytes,
    required this.bytes,
    required this.counts,
    required this.missing,
    required this.unknownSize,
  });

  final int totalBytes;
  final Map<MediaKind, int> bytes;
  final Map<MediaKind, int> counts;
  final int missing;

  /// Files that exist but have no recorded size (not part of the totals).
  final int unknownSize;
}

LibraryStats libraryStats(List<LibraryItem> items) {
  final bytes = {for (final k in MediaKind.values) k: 0};
  final counts = {for (final k in MediaKind.values) k: 0};
  var missing = 0;
  var unknown = 0;
  for (final i in items) {
    if (i.missing) {
      missing++;
      continue;
    }
    counts[i.kind] = counts[i.kind]! + 1;
    final b = i.sizeBytes;
    if (b == null) {
      unknown++;
    } else {
      bytes[i.kind] = bytes[i.kind]! + b;
    }
  }
  return LibraryStats(
    totalBytes: bytes.values.fold(0, (a, b) => a + b),
    bytes: bytes,
    counts: counts,
    missing: missing,
    unknownSize: unknown,
  );
}

class LibraryNotifier extends Notifier<List<LibraryItem>> {
  static const _key = 'library_v1';

  /// Deleted items stay on the phone for this long so Undo can bring them back.
  static const undoWindow = Duration(seconds: 6);
  final Map<String, _PendingDelete> _pending = {};

  @override
  List<LibraryItem> build() {
    ref.onDispose(() {
      for (final p in _pending.values) {
        p.timer.cancel(); // file was not deleted yet: it simply stays
      }
      _pending.clear();
    });
    final raw = ref.read(sharedPrefsProvider).getString(_key);
    if (raw == null) return const [];
    try {
      return [
        for (final e in jsonDecode(raw) as List) LibraryItem.fromJson(Map<String, dynamic>.from(e as Map)),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Items waiting for their undo window are still saved, so if the app is
  /// closed meanwhile they come back instead of being lost with the file kept.
  void _save() => ref.read(sharedPrefsProvider).setString(
        _key,
        jsonEncode([for (final i in state) i.toJson(), for (final p in _pending.values) p.item.toJson()]),
      );

  void add(LibraryItem item) {
    // The same file can be reported twice (event + completion record): keep one row.
    if (state.any((i) => i.uri == item.uri)) return;
    state = [item, ...state];
    _save();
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

  /// Marks items whose file was deleted outside the app.
  /// All files are checked at once: one slow check must not hold up the rest.
  Future<void> refreshExistence() async {
    final engine = ref.read(engineProvider);
    final snapshot = [...state];
    final results = await Future.wait([
      for (final i in snapshot)
        () async {
          var exists = true;
          try {
            exists = await engine.fileExists(i.uri, i.path);
          } catch (_) {}
          return (i.id, !exists);
        }(),
    ]);
    final missing = {for (final (id, gone) in results) id: gone};
    // Apply to the current list (it may have changed while checking).
    state = [for (final i in state) missing.containsKey(i.id) ? i.copyWith(missing: missing[i.id]) : i];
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
