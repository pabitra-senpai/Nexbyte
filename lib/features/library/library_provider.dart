import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/engine/engine_channel.dart';
import '../../data/models/media_models.dart';
import '../../data/repositories/prefs.dart';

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
