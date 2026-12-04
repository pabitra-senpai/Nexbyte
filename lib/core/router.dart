import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'motion.dart';
import '../data/repositories/docs_repository.dart';
import '../features/about/doc_screen.dart';
import '../features/downloads/downloads_screen.dart';
import '../features/format/format_screen.dart';
import '../features/home/home_screen.dart';
import '../features/library/library_screen.dart';
import '../features/onboarding/welcome_screen.dart';
import '../features/player/open_media.dart';
import '../features/player/player_screen.dart';
import '../features/settings/settings_screen.dart';
import '../shared/widgets/app_shell.dart';
import '../shared/widgets/nx_backdrop.dart';

final _rootKey = GlobalKey<NavigatorState>();

/// Tabs: Home, Downloads, Library, Settings. Format, Player, Welcome and the About pages are
/// full-screen routes.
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
      // Fades in. The default page transition zooms, which looked wrong right after the welcome notice.
      pageBuilder: (context, state, shell) => CustomTransitionPage<void>(
        key: state.pageKey,
        child: AppShell(shell: shell),
        transitionDuration: nxMotion(context, 300),
        reverseTransitionDuration: nxMotion(context, 200),
        transitionsBuilder: (context, animation, secondary, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: child,
        ),
      ),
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
      // extra is not restored when Android recreates the app on this route: go Home
      // instead of opening the Format screen with an empty link.
      redirect: (c, s) => s.extra is String ? null : '/',
      pageBuilder: (c, s) => _slideUpPage(c, s, FormatScreen(url: s.extra as String)),
    ),
    GoRoute(
      path: '/about/:doc',
      parentNavigatorKey: _rootKey,
      // An unknown page name goes back to Settings.
      redirect: (c, s) => AppDoc.bySlug(s.pathParameters['doc']) == null ? '/settings' : null,
      pageBuilder: (c, s) => _slideUpPage(c, s, DocScreen(doc: AppDoc.bySlug(s.pathParameters['doc'])!)),
    ),
    GoRoute(
      path: '/player',
      parentNavigatorKey: _rootKey,
      // Opened with a PlayerArgs. Without one (the app was restored on this route) go back to the Library.
      redirect: (c, s) => s.extra is PlayerArgs ? null : '/library',
      pageBuilder: (c, s) => CustomTransitionPage<void>(
        key: s.pageKey,
        child: PlayerScreen(args: s.extra! as PlayerArgs),
        transitionDuration: nxMotion(c, 220),
        reverseTransitionDuration: nxMotion(c, 180),
        transitionsBuilder: (context, animation, secondary, child) => FadeTransition(opacity: animation, child: child),
      ),
    ),
    GoRoute(
      path: '/welcome',
      parentNavigatorKey: _rootKey,
      // The notice fades itself out before the route changes (see WelcomeScreen),
      // so this page can simply disappear when it is replaced.
      pageBuilder: (c, s) => CustomTransitionPage<void>(
        key: s.pageKey,
        child: const NxBackdropPage(child: WelcomeScreen()),
        transitionDuration: nxMotion(c, 250),
        reverseTransitionDuration: Duration.zero,
        transitionsBuilder: (context, animation, secondary, child) => FadeTransition(opacity: animation, child: child),
      ),
    ),
  ],
);

/// Full-screen routes slide up a little and fade in.
CustomTransitionPage<void> _slideUpPage(BuildContext context, GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    // Own backdrop: the Scaffolds are transparent, so without it the page underneath
    // shows through (and overlaps the text) while this one fades in.
    child: NxBackdropPage(child: child),
    transitionDuration: nxMotion(context, 320),
    reverseTransitionDuration: nxMotion(context, 240),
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
