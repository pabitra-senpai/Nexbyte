import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/engine/engine_channel.dart';
import '../../data/repositories/update_repository.dart';
import '../../features/downloads/downloads_provider.dart';
import '../../features/settings/update_provider.dart';
import 'nx_bottom_nav.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  bool _dialogShown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(downloadsProvider); // starts the queue and listens to engine events
      unawaited(ref.read(updateProvider.notifier).autoCheck());
      unawaited(ref.read(engineProvider).requestNotificationPermission().catchError((_) {}));
    });
  }

  void _showUpdateDialog(ReleaseInfo release) {
    final notes = release.notes.trim();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Update available · v${release.version}', style: AppText.itemTitle),
        content: SingleChildScrollView(
          child: Text(
            notes.isEmpty ? 'A new version of Nexbyte is ready.' : (notes.length > 500 ? '${notes.substring(0, 500)}…' : notes),
            style: AppText.meta,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Later', style: TextStyle(color: AppColors.muted)),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.shell.goBranch(3);
              ref.read(updateProvider.notifier).startUpdate();
            },
            child: const Text('Update now', style: TextStyle(color: AppColors.lime)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<UpdateState>(updateProvider, (prev, next) {
      final release = next.release;
      if (next.status == UpdateStatus.available && release != null && !_dialogShown) {
        _dialogShown = true;
        _showUpdateDialog(release);
      }
    });

    return Scaffold(
      body: widget.shell,
      bottomNavigationBar: NxBottomNav(
        currentIndex: widget.shell.currentIndex,
        onTap: (i) => widget.shell.goBranch(i, initialLocation: i == widget.shell.currentIndex),
      ),
    );
  }
}
