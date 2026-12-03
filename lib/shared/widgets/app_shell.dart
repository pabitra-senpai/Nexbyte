import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/layout.dart';
import '../../features/downloads/downloads_provider.dart';
import '../../features/settings/update_provider.dart';
import 'nx_backdrop.dart';
import 'nx_bottom_nav.dart';
import 'nx_top_glass.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(downloadsProvider); // starts the queue and listens to engine events
      unawaited(ref.read(updateProvider.notifier).autoCheck());
      // The notification permission is asked for in DownloadsNotifier.add(),
      // the first time a download actually needs it — not when the app opens.
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(updateProvider.notifier).autoCheck());
    }
  }

  void _goTab(int i) => widget.shell.goBranch(i, initialLocation: i == widget.shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    final index = widget.shell.currentIndex;
    // Wide screen (tablet, or a phone held sideways): tabs on the left and the content
    // in a column of readable width. Narrow screen: exactly as before.
    final wide = MediaQuery.sizeOf(context).width >= kRailBreakpoint;
    // The glass strip over the status bar fades in when a tab scrolls beneath it (see NxTopGlass).
    final content = NxTopGlass(
      index: index,
      child: NxContentFrame(child: _TabTransition(index: index, child: widget.shell)),
    );
    if (!wide) {
      return Scaffold(
        // The page runs on behind the rounded navigation bar, so the glass blurs real content
        // and outside the bar's rounded corners the page is simply visible. Each tab adds the bar's
        // height to its bottom padding (MediaQuery.padding.bottom), so the last item can scroll clear.
        extendBody: true,
        body: content,
        bottomNavigationBar: NxBottomNav(currentIndex: index, onTap: _goTab),
      );
    }
    return Scaffold(
      body: Row(
        children: [
          NxSideNav(currentIndex: index, onTap: _goTab),
          Expanded(child: content),
        ],
      ),
    );
  }
}

/// Soft fade and slide whenever the selected tab changes.
class _TabTransition extends StatefulWidget {
  const _TabTransition({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_TabTransition> createState() => _TabTransitionState();
}

class _TabTransitionState extends State<_TabTransition> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );
  late final CurvedAnimation _curve = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  late final Animation<double> _fade = Tween<double>(begin: 0.2, end: 1).animate(_curve);
  double _dir = 1;

  @override
  void didUpdateWidget(_TabTransition old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      _dir = widget.index > old.index ? 1 : -1;
      // The background holds still while the tab slides in.
      BackdropMotion.pauseFor(const Duration(milliseconds: 320));
      if (MediaQuery.disableAnimationsOf(context)) {
        _c.value = 1;
      } else {
        _c.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The tab is drawn once into its own layer; the slide and the fade then only move and
    // blend that finished picture instead of drawing the whole page again in every frame.
    return FadeTransition(
      opacity: _fade,
      child: AnimatedBuilder(
        animation: _curve,
        child: RepaintBoundary(child: widget.child),
        builder: (context, child) => Transform.translate(
          offset: Offset(_dir * 24 * (1 - _curve.value), 0),
          child: child,
        ),
      ),
    );
  }
}
