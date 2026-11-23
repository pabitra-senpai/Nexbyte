import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/app_config.dart';
import 'core/messenger.dart';
import 'core/router.dart';
import 'core/theme/app_theme.dart';
import 'features/settings/app_info_provider.dart';
import 'features/settings/engine_boot_provider.dart';
import 'features/settings/update_provider.dart';
import 'shared/widgets/nx_backdrop.dart';
import 'shared/widgets/nx_splash.dart';
import 'shared/widgets/update_gate.dart';

class NexbyteApp extends ConsumerWidget {
  const NexbyteApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(engineBootProvider, (_, __) {}); // warm up + auto-update yt-dlp
    final update = ref.watch(updateProvider);
    final version = ref.watch(appVersionProvider).valueOrNull ?? AppConfig.fallbackVersion;

    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: buildDarkTheme(),
      themeMode: ThemeMode.dark, // v1.0 is dark only
      scaffoldMessengerKey: rootMessengerKey,
      routerConfig: appRouter,
      builder: (context, child) => Stack(
        children: [
          const Positioned.fill(child: RepaintBoundary(child: NxBackdrop())),
          if (child != null) child,
          if (update.blocksApp)
            Positioned.fill(
              child: UpdateGate(
                state: update,
                current: version,
                onUpdate: () => ref.read(updateProvider.notifier).startUpdate(),
                onInstall: () => ref.read(updateProvider.notifier).install(),
                onDismiss: () => ref.read(updateProvider.notifier).dismiss(),
              ),
            ),
          const NxSplash(key: ValueKey('nx-splash')),
        ],
      ),
    );
  }
}
