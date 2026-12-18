import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/app_config.dart';
import 'core/messenger.dart';
import 'core/router.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/system_bars.dart';
import 'features/settings/app_info_provider.dart';
import 'features/settings/engine_boot_provider.dart';
import 'features/settings/settings_provider.dart';
import 'features/settings/update_provider.dart';
import 'shared/widgets/nx_backdrop.dart';
import 'shared/widgets/update_gate.dart';

class NexbyteApp extends ConsumerStatefulWidget {
  const NexbyteApp({super.key});

  @override
  ConsumerState<NexbyteApp> createState() => _NexbyteAppState();
}

class _NexbyteAppState extends ConsumerState<NexbyteApp> with WidgetsBindingObserver {
  Brightness? _applied;

  /// True while the tab shell (Home, Downloads, Library, Settings) is the page on top. The
  /// other routes draw their own backdrop or an opaque screen (Player), so the shell's glow
  /// under them is covered and does not need to keep drifting.
  final _shellOnTop = ValueNotifier<bool>(true);

  static bool _shellIsOnTop() {
    final config = appRouter.routerDelegate.currentConfiguration;
    // An imperative push (Format, About, Player) keeps the shell's location in `uri` and sits
    // on top as an extra match; a tab change or go() replaces the match list instead.
    if (config.matches.isNotEmpty && config.matches.last is ImperativeRouteMatch) return false;
    final path = config.uri.path;
    return path == '/' || path == '/downloads' || path == '/library' || path == '/settings';
  }

  void _onRouteChanged() {
    if (!mounted) return;
    final onTop = _shellIsOnTop();
    if (onTop == _shellOnTop.value) return;
    // A route can change in the middle of a build (a redirect): apply it after the frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _shellOnTop.value = onTop;
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _shellOnTop.value = _shellIsOnTop();
    appRouter.routerDelegate.addListener(_onRouteChanged);
  }

  @override
  void dispose() {
    appRouter.routerDelegate.removeListener(_onRouteChanged);
    _shellOnTop.dispose();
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
    final update = ref.watch(updateProvider);
    final version = ref.watch(appVersionProvider).value ?? AppConfig.fallbackVersion;
    final brightness = _brightnessFor(ref.watch(settingsProvider.select((s) => s.themeMode)));

    // The palette must be set before anything below is built.
    AppColors.use(brightness);
    final changed = _applied != null && _applied != brightness;
    _applied = brightness;
    if (changed) {
      // Mark the whole subtree dirty right now, not after the frame: a post-frame
      // callback paints the new palette over the old one for a single frame (the
      // const parts of the tree, such as the backdrop, keep their old colors).
      // Descendants of the element that is building are allowed to be marked
      // dirty during build, so they rebuild in this very frame.
      _rebuildEverything();
    }

    final isDark = brightness == Brightness.dark;
    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(AppPalette.light),
      darkTheme: buildTheme(AppPalette.dark),
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      scaffoldMessengerKey: rootMessengerKey,
      routerConfig: appRouter,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemBarsStyle(brightness, MediaQuery.viewPaddingOf(context)),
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
            Positioned.fill(
              child: RepaintBoundary(
                child: ValueListenableBuilder<bool>(
                  valueListenable: _shellOnTop,
                  builder: (context, onTop, _) => NxBackdrop(active: onTop),
                ),
              ),
            ),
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
          ],
          ),
        ),
      ),
    );
  }
}
