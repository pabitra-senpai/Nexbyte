import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/app_log.dart';
import 'data/repositories/prefs.dart';
import 'data/repositories/record_store.dart';
import 'data/repositories/sqlite_record_db.dart';
import 'features/home/share_intake.dart';
import 'features/onboarding/welcome_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  // Errors that nobody handled are written to the on-phone error log (Settings > Error log).
  // They are only stored here; nothing is sent. The default handlers still run.
  AppLog.attach(prefs);
  final previousFlutterError = FlutterError.onError;
  FlutterError.onError = (details) {
    AppLog.add('app error', '${details.exceptionAsString()} (${details.library ?? 'flutter'})');
    if (previousFlutterError != null) {
      previousFlutterError(details);
    } else {
      FlutterError.presentError(details);
    }
  };
  WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
    AppLog.add('app error', '$error');
    return false; // not handled here: it is still reported as before
  };

  // Remember that the first-run notice was accepted.
  firstRunAccepted.value = prefs.getBool('first_run_accepted') ?? false;
  firstRunAccepted.addListener(() => prefs.setBool('first_run_accepted', firstRunAccepted.value));

  // The app draws behind the status bar and the navigation bar (Android 10 and newer).
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // First frame only; NexbyteApp keeps the bars in sync with the theme after that.
  final savedTheme = prefs.getString('theme_mode') ?? 'dark';
  final firstDark = savedTheme == 'system'
      ? WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark
      : savedTheme != 'light';
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: firstDark ? Brightness.light : Brightness.dark,
    systemNavigationBarColor: firstDark ? const Color(0xFF0D0D0F) : const Color(0xFFFFFFFF),
    systemNavigationBarIconBrightness: firstDark ? Brightness.light : Brightness.dark,
  ));

  // Library and download queue live in SQLite. The first launch after this change imports the old
  // JSON lists (the old copy is kept). If the database cannot be used for any reason, the app
  // falls back to the old SharedPreferences lists, so nothing is ever lost or blocked.
  final RecordStore records = await _openRecordStore(prefs);
  // Pending writes are flushed whenever the app leaves the screen.
  WidgetsBinding.instance.addObserver(_FlushOnPause(records));

  runApp(ProviderScope(
    overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      recordStoreProvider.overrideWithValue(records),
    ],
    child: const NexbyteApp(),
  ));

  ShareIntake.init();
}

Future<RecordStore> _openRecordStore(SharedPreferences prefs) async {
  try {
    return await DbRecordStore.open(await SqliteRecordDb.open(), prefs);
  } catch (e) {
    AppLog.add('storage', 'SQLite not used, kept the old storage: $e');
    return PrefsRecordStore(prefs);
  }
}

class _FlushOnPause with WidgetsBindingObserver {
  _FlushOnPause(this._store);

  final RecordStore _store;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached || state == AppLifecycleState.inactive) {
      _store.flush();
    }
  }
}
