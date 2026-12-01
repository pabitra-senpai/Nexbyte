import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/messenger.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/formatters.dart';
import '../../data/engine/engine_channel.dart';
import '../../data/models/media_models.dart';
import '../../shared/widgets/nx_appear.dart';
import '../../shared/widgets/widgets.dart';
import '../player/open_media.dart';
import 'download_details.dart';
import 'downloads_provider.dart';

/// Downloads, grouped: In progress / Needs attention / Completed.
class DownloadsScreen extends ConsumerWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(downloadsProvider);
    final active = [
      for (final t in tasks)
        if (t.status == DownloadStatus.downloading ||
            t.status == DownloadStatus.paused ||
            t.status == DownloadStatus.queued)
          t,
    ];
    final failed = [for (final t in tasks) if (t.status == DownloadStatus.failed) t];
    final done = [for (final t in tasks) if (t.status == DownloadStatus.completed) t];
    final batches = BatchSummary.from(tasks);

    // bottom: false = the list runs behind the glass navigation bar; its bottom padding carries
    // the bar's height instead, so the last item can still scroll clear of it.
    final inset = MediaQuery.paddingOf(context);
    return SafeArea(
      top: false, // scrolls under the status bar; the glass strip (NxTopGlass) blurs it
      bottom: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(24, 16 + inset.top, 24, 24 + inset.bottom),
        children: [
          Row(
            children: [
              Expanded(child: Text('Downloads', style: AppText.title)),
              if (done.isNotEmpty)
                TextButton(
                  onPressed: () => ref.read(downloadsProvider.notifier).clearFinished(),
                  style: TextButton.styleFrom(foregroundColor: AppColors.muted, minimumSize: const Size(44, 44)),
                  child: const Text('Clear finished'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (tasks.isEmpty)
            const NxEmptyState(
              icon: Icons.download_outlined,
              title: 'No downloads yet',
              subtitle: 'Paste a link on Home to start.',
            ),
          if (batches.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 18, 0, 4),
              child: Text('PLAYLISTS · ${batches.length}', style: AppText.sectionLabel),
            ),
            for (final b in batches) _BatchCard(batch: b),
          ],
          _Section(label: 'IN PROGRESS', tasks: active),
          _Section(
            label: 'NEEDS ATTENTION',
            tasks: failed,
            actions: [
              if (failed.length > 1)
                TextButton(
                  onPressed: () => ref.read(downloadsProvider.notifier).retryAllFailed(),
                  style: TextButton.styleFrom(foregroundColor: AppColors.lime, minimumSize: const Size(44, 44)),
                  child: const Text('Retry all'),
                ),
              TextButton(
                onPressed: () => ref.read(downloadsProvider.notifier).clearFailed(),
                style: TextButton.styleFrom(foregroundColor: AppColors.muted, minimumSize: const Size(44, 44)),
                child: const Text('Clear'),
              ),
            ],
          ),
          _Section(label: 'COMPLETED', tasks: done),
        ],
      ),
    );
  }
}

/// One card per playlist / channel download: total progress, counts and controls for the whole list.
class _BatchCard extends ConsumerWidget {
  const _BatchCard({required this.batch});

  final BatchSummary batch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = batch;
    final notifier = ref.read(downloadsProvider.notifier);
    final pct = ((b.isFinished ? 1.0 : b.progress) * 100).round();
    final stat = AppText.metaSmall;
    final buttonStyle = TextButton.styleFrom(
      foregroundColor: AppColors.lime,
      minimumSize: const Size(44, 40),
      padding: const EdgeInsets.symmetric(horizontal: 10),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: NxCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Row(
                children: [
                  Expanded(child: Text(b.title, style: AppText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: 8),
                  Text('$pct%', style: stat),
                ],
              ),
            ),
            const SizedBox(height: 3),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: 'Completed ${b.completed}/${b.total}'),
                    TextSpan(text: ' · Downloading ${b.downloading}'),
                    TextSpan(text: ' · Waiting ${b.queued}'),
                    if (b.paused > 0) TextSpan(text: ' · Paused ${b.paused}'),
                    if (b.failed > 0)
                      TextSpan(text: ' · Failed ${b.failed}', style: TextStyle(color: AppColors.error)),
                  ],
                ),
                style: stat,
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: NxProgressBar(value: b.isFinished ? 1 : b.progress),
            ),
            Wrap(
              children: [
                if (b.hasActive)
                  TextButton(
                    onPressed: () => notifier.pauseAll(only: {...b.downloadingIds, ...b.queuedIds}),
                    style: buttonStyle,
                    child: const Text('Pause all'),
                  )
                else if (b.paused > 0)
                  TextButton(
                    onPressed: () => notifier.resumeAll(only: b.pausedIds.toSet()),
                    style: buttonStyle,
                    child: const Text('Resume all'),
                  ),
                if (b.cancelableIds.isNotEmpty)
                  TextButton(
                    onPressed: () => notifier.cancelBatch(b.cancelableIds),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.error,
                      minimumSize: const Size(44, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: const Text('Cancel all'),
                  ),
                if (b.failed > 0)
                  TextButton(
                    onPressed: () {
                      for (final id in b.failedIds) {
                        notifier.retry(id);
                      }
                    },
                    style: buttonStyle,
                    child: const Text('Retry failed'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.label, required this.tasks, this.actions = const []});

  final String label;
  final List<DownloadTask> tasks;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 0, 4),
          child: Row(
            children: [
              Expanded(child: Text('$label · ${tasks.length}', style: AppText.sectionLabel)),
              ...actions,
            ],
          ),
        ),
        NxCard(
          child: Column(
            children: [
              for (var i = 0; i < tasks.length; i++)
                NxAppear(
                  key: ValueKey(tasks[i].id),
                  index: i,
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    // Own layer: a progress update repaints this row, not the whole card.
                    child: RepaintBoundary(child: _TaskRow(task: tasks[i], isLast: i == tasks.length - 1)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TaskRow extends ConsumerWidget {
  const _TaskRow({required this.task, required this.isLast});

  final DownloadTask task;
  final bool isLast;

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final uri = task.outputUri;
    if (uri == null || uri.isEmpty) {
      showToast('File not found');
      return;
    }
    // Video and audio play in the app's own player, other files open in another app.
    await openSavedFile(
      context,
      ref,
      uri: uri,
      mime: task.outputMime ?? '*/*',
      title: task.title,
      kind: task.kind,
      thumbnailUrl: task.request.thumbnailUrl,
    );
  }

  Future<void> _share(WidgetRef ref) async {
    final uri = task.outputUri;
    if (uri == null || uri.isEmpty) {
      showToast('File not found');
      return;
    }
    try {
      await ref.read(engineProvider).shareFile(uri, task.outputMime ?? '*/*');
    } catch (_) {
      showToast('Could not share this file');
    }
  }

  /// No confirmation: the cross is one tap, and "Undo" in the snackbar brings the download back.
  void _cancel(DownloadsNotifier notifier) {
    final id = task.id;
    if (!notifier.cancel(id)) return;
    showUndoToast('Download canceled', () {
      if (!notifier.undoCancel(id)) showToast('Too late to undo');
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(downloadsProvider.notifier);
    final thumbUrl = task.request.thumbnailUrl;
    final pct = (task.progress * 100).round();

    Widget leading = NxThumb(
      width: 48,
      height: 48,
      kind: task.kind,
      url: thumbUrl,
      icon: task.request.subtitlesOnly ? Icons.subtitles_rounded : null,
    );
    String sub = '';
    Color subColor = AppColors.muted;
    var showBar = false;
    var actions = const <Widget>[];
    VoidCallback? onTap;

    final cancelAction = _IconAction(
      icon: Icons.close_rounded,
      tooltip: 'Cancel',
      onPressed: () => _cancel(notifier),
    );

    switch (task.status) {
      case DownloadStatus.downloading:
        final parts = <String>[task.formatLabel, '$pct%'];
        if ((task.message?.isNotEmpty ?? false)) {
          parts.add(task.message!);
        } else if (task.speed != null) {
          parts.add(task.speed!);
        }
        final eta = formatEta(task.etaSeconds == -1 ? null : task.etaSeconds);
        if (eta != null) parts.add(eta);
        sub = parts.join(' · ');
        showBar = true;
        onTap = () => showDownloadDetails(context, task.id);
        actions = [
          _IconAction(icon: Icons.pause_rounded, tooltip: 'Pause', onPressed: () => notifier.togglePause(task.id)),
          cancelAction,
        ];
      case DownloadStatus.paused:
        sub = '${task.formatLabel} · $pct% · Paused';
        showBar = true;
        onTap = () => showDownloadDetails(context, task.id);
        actions = [
          _IconAction(
            icon: Icons.play_arrow_rounded,
            tooltip: 'Resume',
            color: AppColors.lime,
            onPressed: () => notifier.togglePause(task.id),
          ),
          cancelAction,
        ];
      case DownloadStatus.queued:
        sub = (task.message?.isNotEmpty ?? false) ? task.message! : 'Waiting in queue';
        onTap = () => showDownloadDetails(context, task.id);
        actions = [cancelAction];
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
            child: Icon(Icons.check_rounded, color: AppColors.lime),
          ),
        );
        sub = 'Saved · Tap to open';
        onTap = () => _open(context, ref);
        actions = [
          _IconAction(
            icon: Icons.share_rounded,
            tooltip: 'Share',
            onPressed: () => _share(ref),
          ),
        ];
      case DownloadStatus.failed:
        sub = task.error ?? 'Download failed';
        subColor = AppColors.error;
        actions = [
          _IconAction(
            icon: Icons.refresh_rounded,
            tooltip: 'Retry',
            color: AppColors.lime,
            onPressed: () => notifier.retry(task.id),
          ),
        ];
    }

    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: isLast ? null : Border(bottom: BorderSide(color: AppColors.border)),
        ),
        padding: EdgeInsets.fromLTRB(14, 12, actions.isEmpty ? 14 : 4, 12),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(task.title, style: AppText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  Text(
                    sub,
                    style: AppText.metaSmall.copyWith(color: subColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (showBar) ...[
                    const SizedBox(height: 8),
                    NxProgressBar(value: task.progress),
                  ],
                ],
              ),
            ),
            ...actions,
          ],
        ),
      ),
    );
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction({required this.icon, required this.tooltip, required this.onPressed, this.color});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  /// Defaults to the muted theme color.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      padding: EdgeInsets.zero,
      icon: Icon(icon, color: color ?? AppColors.muted),
      onPressed: onPressed,
    );
  }
}
