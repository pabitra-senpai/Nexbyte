import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/messenger.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/engine/engine_channel.dart';
import '../../data/models/media_models.dart';
import '../../shared/widgets/nx_appear.dart';
import '../../shared/widgets/widgets.dart';
import 'downloads_provider.dart';

class DownloadsScreen extends ConsumerWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(downloadsProvider);
    final hasFinished = tasks.any((t) => t.status == DownloadStatus.completed);
    return ScreenScaffold(
      title: 'Downloads',
      children: [
        if (hasFinished)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => ref.read(downloadsProvider.notifier).clearFinished(),
              style: TextButton.styleFrom(foregroundColor: AppColors.muted, minimumSize: const Size(44, 44)),
              child: const Text('Clear finished'),
            ),
          ),
        if (tasks.isEmpty)
          const NxEmptyState(
            icon: Icons.download_outlined,
            title: 'No downloads yet',
            subtitle: 'Paste a link on Home to start.',
          ),
        for (var i = 0; i < tasks.length; i++)
          NxAppear(
            key: ValueKey(tasks[i].id),
            index: i,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AnimatedSize(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: _TaskCard(task: tasks[i]),
              ),
            ),
          ),
      ],
    );
  }
}

class _TaskCard extends ConsumerWidget {
  const _TaskCard({required this.task});

  final DownloadTask task;

  Future<void> _open(WidgetRef ref) async {
    final uri = task.outputUri;
    if (uri == null || uri.isEmpty) {
      showToast('File not found');
      return;
    }
    try {
      await ref.read(engineProvider).openFile(uri, task.outputMime ?? '*/*');
    } catch (_) {
      showToast('No app can open this file');
    }
  }

  Future<void> _cancel(BuildContext context, DownloadsNotifier notifier) async {
    final id = task.id;
    // A download already in progress asks first; one still waiting in the queue does not.
    if (task.status != DownloadStatus.queued) {
      final ok = await showNxConfirm(
        context,
        title: 'Cancel download?',
        message: 'The download will stop and be removed from the list.',
        confirmLabel: 'Cancel download',
        cancelLabel: 'Keep',
        destructive: true,
      );
      if (!ok) return;
    }
    if (!notifier.cancel(id)) return;
    showUndoToast('Download canceled', () {
      if (!notifier.undoCancel(id)) showToast('Too late to undo');
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(downloadsProvider.notifier);
    final thumbUrl = task.request.thumbnailUrl;

    if (task.status == DownloadStatus.downloading || task.status == DownloadStatus.paused) {
      final paused = task.status == DownloadStatus.paused;
      final info = paused
          ? 'Paused'
          : ((task.message?.isNotEmpty ?? false)
              ? task.message!
              : (task.speed != null ? 'Downloading · ${task.speed}' : 'Downloading'));
      return NxCard(
        padding: const EdgeInsets.fromLTRB(16, 16, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(
                children: [
                  NxThumb(width: 64, height: 64, kind: task.kind, url: thumbUrl),
                  const SizedBox(width: 12),
                  Expanded(child: _TitleBlock(title: task.title, subtitle: '${task.formatLabel} · $info')),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: NxProgressBar(value: task.progress),
            ),
            Row(
              children: [
                Text(
                  '${(task.progress * 100).round()}%',
                  style: AppText.metaSmall.copyWith(color: AppColors.lime, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                _ActionButton(label: paused ? 'Resume' : 'Pause', onPressed: () => notifier.togglePause(task.id)),
                _ActionButton(label: 'Cancel', onPressed: () => _cancel(context, notifier)),
              ],
            ),
          ],
        ),
      );
    }

    final Widget leading;
    final String subtitle;
    Color subColor = AppColors.muted;
    Widget? trailing;
    VoidCallback? onTap;

    switch (task.status) {
      case DownloadStatus.queued:
        leading = NxThumb(width: 48, height: 48, kind: task.kind, url: thumbUrl);
        subtitle = (task.message?.isNotEmpty ?? false) ? task.message! : 'Waiting in queue';
        trailing = _ActionButton(label: 'Cancel', onPressed: () => _cancel(context, notifier));
      case DownloadStatus.completed:
        leading = Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(12)),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 1),
            duration: const Duration(milliseconds: 500),
            curve: Curves.elasticOut,
            builder: (context, v, child) => Transform.scale(scale: v, child: child),
            child: const Icon(Icons.check_rounded, color: AppColors.lime),
          ),
        );
        subtitle = 'Saved · Tap to open';
        onTap = () => _open(ref);
      default:
        leading = NxThumb(width: 48, height: 48, kind: task.kind, url: thumbUrl);
        subtitle = task.error ?? 'Download failed';
        subColor = AppColors.error;
        trailing = _ActionButton(label: 'Retry', color: AppColors.lime, onPressed: () => notifier.retry(task.id));
    }

    return NxCard(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(child: _TitleBlock(title: task.title, subtitle: subtitle, subtitleColor: subColor)),
              if (trailing != null) trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _TitleBlock extends StatelessWidget {
  const _TitleBlock({required this.title, required this.subtitle, this.subtitleColor = AppColors.muted});

  final String title;
  final String subtitle;
  final Color subtitleColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppText.bodyStrong, maxLines: 2, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 4),
        Text(subtitle, style: AppText.metaSmall.copyWith(color: subtitleColor), maxLines: 2, overflow: TextOverflow.ellipsis),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.label, required this.onPressed, this.color = AppColors.muted});

  final String label;
  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(44, 44),
        foregroundColor: color,
        textStyle: AppText.metaSmall.copyWith(fontWeight: FontWeight.w600),
      ),
      child: Text(label),
    );
  }
}
