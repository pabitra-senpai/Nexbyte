import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/engine/engine_channel.dart';
import '../../data/engine/engine_errors.dart';
import '../../data/repositories/prefs.dart';

class CookiesState {
  const CookiesState({this.enabled = false, this.info = const CookiesInfo(), this.busy = false});

  /// "Use login cookies" switch (off by default).
  final bool enabled;

  /// What was imported (nothing until the person picks a file).
  final CookiesInfo info;
  final bool busy;

  /// Cookies are really used for downloads only when the switch is on and a file exists.
  bool get active => enabled && info.imported;

  CookiesState copyWith({bool? enabled, CookiesInfo? info, bool? busy}) =>
      CookiesState(enabled: enabled ?? this.enabled, info: info ?? this.info, busy: busy ?? this.busy);
}

/// Optional cookies.txt import (Settings > Advanced). Opt-in: nothing changes until the person
/// turns it on and picks a file from their own account. The file stays in app-private storage
/// (native side), is never logged or shared, and can be removed at any time.
class CookiesNotifier extends Notifier<CookiesState> {
  EngineChannel get _engine => ref.read(engineProvider);

  @override
  CookiesState build() {
    final enabled = ref.read(sharedPrefsProvider).getBool('cookies_enabled') ?? false;
    // Tells the native side the switch (it also keeps its own copy) and reads what is imported.
    Future.microtask(() async {
      try {
        await _engine.setCookiesEnabled(enabled);
        state = state.copyWith(info: await _engine.cookiesStatus());
      } catch (_) {
        // Not fatal: cookies simply stay unused.
      }
    });
    return CookiesState(enabled: enabled);
  }

  Future<void> setEnabled(bool v) async {
    state = state.copyWith(enabled: v);
    ref.read(sharedPrefsProvider).setBool('cookies_enabled', v);
    try {
      await _engine.setCookiesEnabled(v);
    } catch (_) {}
  }

  /// Opens the file picker and imports the chosen cookies.txt.
  /// Returns null when cancelled, an error text when the file cannot be used, or '' on success.
  Future<String?> importFile() async {
    if (state.busy) return null;
    state = state.copyWith(busy: true);
    try {
      final info = await _engine.pickCookies();
      if (info == null) return null;
      state = state.copyWith(info: info);
      await setEnabled(true);
      return '';
    } on EngineException catch (e) {
      return e.code == 'COOKIES' ? e.message : 'This file cannot be used';
    } catch (_) {
      return 'This file cannot be used';
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> remove() async {
    try {
      await _engine.removeCookies();
    } catch (_) {}
    state = state.copyWith(info: const CookiesInfo());
    await setEnabled(false);
  }
}

final cookiesProvider = NotifierProvider<CookiesNotifier, CookiesState>(CookiesNotifier.new);
