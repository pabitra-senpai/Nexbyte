import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/engine/engine_channel.dart';
import '../../data/models/media_models.dart';
import '../../data/repositories/prefs.dart';

class LibraryNotifier extends Notifier<List<LibraryItem>> {
  static const _key = 'library_v1';

  @override
  List<LibraryItem> build() {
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

  void _save() => ref.read(sharedPrefsProvider).setString(_key, jsonEncode([for (final i in state) i.toJson()]));

  void add(LibraryItem item) {
    state = [item, ...state];
    _save();
  }

  /// Deletes the file from the phone and removes the record.
  Future<void> delete(LibraryItem item) async {
    try {
      await ref.read(engineProvider).deleteFile(item.uri, item.path);
    } catch (_) {}
    state = state.where((i) => i.id != item.id).toList();
    _save();
  }

  /// Removes records only. Files stay on the phone.
  void clear() {
    state = const [];
    _save();
  }

  /// Marks items whose file was deleted outside the app.
  Future<void> refreshExistence() async {
    final engine = ref.read(engineProvider);
    final updated = <LibraryItem>[];
    for (final i in state) {
      var exists = true;
      try {
        exists = await engine.fileExists(i.uri, i.path);
      } catch (_) {}
      updated.add(i.copyWith(missing: !exists));
    }
    state = updated;
  }
}

final libraryProvider = NotifierProvider<LibraryNotifier, List<LibraryItem>>(LibraryNotifier.new);
