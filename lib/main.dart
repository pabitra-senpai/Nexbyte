import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/app_log.dart';
import 'data/repositories/prefs.dart';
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

  // First frame only; NexbyteApp keeps the bars in sync with the theme after that.
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFF0C1015),
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  runApp(ProviderScope(
    overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    child: const NexbyteApp(),
  ));

  ShareIntake.init();
}
