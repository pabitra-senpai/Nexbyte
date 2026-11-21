import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/theme/app_colors.dart';
import 'data/repositories/prefs.dart';
import 'features/home/share_intake.dart';
import 'features/onboarding/welcome_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  // Remember that the first-run notice was accepted.
  firstRunAccepted.value = prefs.getBool('first_run_accepted') ?? false;
  firstRunAccepted.addListener(() => prefs.setBool('first_run_accepted', firstRunAccepted.value));

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: AppColors.surfaceNav,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  runApp(ProviderScope(
    overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    child: const NexbyteApp(),
  ));

  ShareIntake.init();
}
