import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../features/downloads/downloads_screen.dart';
import '../features/format/format_screen.dart';
import '../features/home/home_screen.dart';
import '../features/library/library_screen.dart';
import '../features/onboarding/welcome_screen.dart';
import '../features/settings/settings_screen.dart';
import '../shared/widgets/app_shell.dart';
import '../shared/widgets/nx_backdrop.dart';

final _rootKey = GlobalKey<NavigatorState>();

/// Tabs: Home, Downloads, Library, Settings. Format and Welcome are full-screen routes.
final appRouter = GoRouter(
  navigatorKey: _rootKey,
  initialLocation: '/',
  refreshListenable: firstRunAccepted,
  redirect: (context, state) {
    final onWelcome = state.matchedLocation == '/welcome';
    if (!firstRunAccepted.value && !onWelcome) return '/welcome';
    if (firstRunAccepted.value && onWelcome) return '/';
    return null;
  },
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => AppShell(shell: shell),
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(path: '/', builder: (c, s) => const HomeScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/downloads', builder: (c, s) => const DownloadsScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/library', builder: (c, s) => const LibraryScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/settings', builder: (c, s) => const SettingsScreen()),
        ]),
      ],
    ),
    GoRoute(
      path: '/format',
      parentNavigatorKey: _rootKey,
      pageBuilder: (c, s) => _slideUpPage(s, FormatScreen(url: (s.extra as String?) ?? '')),
    ),
    GoRoute(
      path: '/welcome',
      parentNavigatorKey: _rootKey,
      pageBuilder: (c, s) => _slideUpPage(s, const WelcomeScreen()),
    ),
  ],
);

/// Full-screen routes slide up a little and fade in.
CustomTransitionPage<void> _slideUpPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    // Own backdrop: the Scaffolds are transparent, so without it the page underneath
    // shows through (and overlaps the text) while this one fades in.
    child: NxBackdropPage(child: child),
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    transitionsBuilder: (context, animation, secondary, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      // The page becomes solid in the first half, so the two screens never show at once.
      final fade = CurvedAnimation(parent: animation, curve: const Interval(0, 0.55, curve: Curves.easeOut));
      return FadeTransition(
        opacity: fade,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero).animate(curved),
          child: child,
        ),
      );
    },
  );
}
