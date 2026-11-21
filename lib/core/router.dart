import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../features/downloads/downloads_screen.dart';
import '../features/format/format_screen.dart';
import '../features/home/home_screen.dart';
import '../features/library/library_screen.dart';
import '../features/onboarding/welcome_screen.dart';
import '../features/settings/settings_screen.dart';
import '../shared/widgets/app_shell.dart';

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
      builder: (c, s) => FormatScreen(url: (s.extra as String?) ?? ''),
    ),
    GoRoute(
      path: '/welcome',
      parentNavigatorKey: _rootKey,
      builder: (c, s) => const WelcomeScreen(),
    ),
  ],
);
