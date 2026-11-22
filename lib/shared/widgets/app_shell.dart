import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/engine/engine_channel.dart';
import '../../features/downloads/downloads_provider.dart';
import '../../features/settings/update_provider.dart';
import 'nx_backdrop.dart';
import 'nx_bottom_nav.dart';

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
      unawaited(ref.read(engineProvider).requestNotificationPermission().catchError((_) {}));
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

  @override
  Widget build(BuildContext context) {
    return NxBackdropPage(
      child: Scaffold(
        backgroundColor: const Color(0x00000000),
        body: _TabTransition(index: widget.shell.currentIndex, child: widget.shell),
        bottomNavigationBar: NxBottomNav(
          currentIndex: widget.shell.currentIndex,
          onTap: (i) => widget.shell.goBranch(i, initialLocation: i == widget.shell.currentIndex),
        ),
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
  double _dir = 1;

  @override
  void didUpdateWidget(_TabTransition old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      _dir = widget.index > old.index ? 1 : -1;
      _c.forward(from: 0);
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
    return AnimatedBuilder(
      animation: _curve,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: 0.2 + 0.8 * _curve.value,
        child: Transform.translate(offset: Offset(_dir * 24 * (1 - _curve.value), 0), child: child),
      ),
    );
  }
}
