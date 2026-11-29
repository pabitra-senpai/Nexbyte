import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/app_config.dart';
import 'core/messenger.dart';
import 'core/router.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'features/settings/app_info_provider.dart';
import 'features/settings/cookies_provider.dart';
import 'features/settings/engine_boot_provider.dart';
import 'features/settings/settings_provider.dart';
import 'features/settings/update_provider.dart';
import 'shared/widgets/nx_backdrop.dart';
import 'shared/widgets/nx_splash.dart';
import 'shared/widgets/update_gate.dart';

class NexbyteApp extends ConsumerStatefulWidget {
  const NexbyteApp({super.key});

  @override
  ConsumerState<NexbyteApp> createState() => _NexbyteAppState();
}

class _NexbyteAppState extends ConsumerState<NexbyteApp> with WidgetsBindingObserver {
  Brightness? _applied;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The phone switched between light and dark (matters when the theme is "System").
  @override
  void didChangePlatformBrightness() {
    if (mounted) setState(() {});
  }

  Brightness _brightnessFor(String mode) => switch (mode) {
        'light' => Brightness.light,
        'system' => WidgetsBinding.instance.platformDispatcher.platformBrightness,
        _ => Brightness.dark,
      };

  /// AppColors / AppText are plain static values, so widgets that do not look at the Theme
  /// (most of them) would keep their old colors. After a theme change every element is
  /// marked dirty once, so the whole tree is rebuilt with the new palette.
  void _rebuildEverything() {
    void visit(Element e) {
      e.markNeedsBuild();
      e.visitChildren(visit);
    }

    (context as Element).visitChildren(visit);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(engineBootProvider, (_, __) {}); // warm up + auto-update yt-dlp
    ref.listen(cookiesProvider, (_, __) {}); // optional login cookies: sync the switch with the native side
    final update = ref.watch(updateProvider);
    final version = ref.watch(appVersionProvider).valueOrNull ?? AppConfig.fallbackVersion;
    final brightness = _brightnessFor(ref.watch(settingsProvider.select((s) => s.themeMode)));

    // The palette must be set before anything below is built.
    AppColors.use(brightness);
    final changed = _applied != null && _applied != brightness;
    _applied = brightness;
    if (changed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _rebuildEverything();
      });
    }

    final isDark = brightness == Brightness.dark;
    final overlay = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: AppColors.surfaceNav,
      systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    );

    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(AppPalette.light),
      darkTheme: buildTheme(AppPalette.dark),
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      scaffoldMessengerKey: rootMessengerKey,
      routerConfig: appRouter,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlay,
        // While any page scrolls up or down the drifting background holds still (see
        // BackdropMotion), so every frame of the scroll is spent on the list. Sideways
        // scrolling does not count: the site carousel on Home moves by itself.
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.axis == Axis.vertical) {
              BackdropMotion.pauseFor(const Duration(milliseconds: 160));
            }
            return false;
          },
          child: Stack(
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
        ),
      ),
    );
  }
}
