import 'package:material_ui/material_ui.dart';

import 'core/app_config.dart';
import 'core/messenger.dart';
import 'core/router.dart';
import 'core/theme/app_theme.dart';

class NexbyteApp extends StatelessWidget {
  const NexbyteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: buildDarkTheme(),
      themeMode: ThemeMode.dark, // v1.0 is dark only
      scaffoldMessengerKey: rootMessengerKey,
      routerConfig: appRouter,
    );
  }
}
