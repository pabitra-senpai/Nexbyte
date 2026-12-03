import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/messenger.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/formatters.dart';
import '../../data/engine/engine_channel.dart';
import '../../data/models/media_models.dart';
import '../../shared/widgets/widgets.dart';
import '../player/open_media.dart';
import 'downloads_provider.dart';

/// Opens a card for one download that updates while you look at it: a large picture of the
/// video, the percentage, speed and time left, with pause / resume and cancel.
///
/// The picture is the thumbnail of the link, not the partly downloaded file: yt-dlp saves
/// video and audio as separate pieces and joins them at the end, so there is nothing
/// playable before the download is finished.
///
/// When the download is finished the card offers Open and Share; when it failed, Retry and Remove.
Future<void> showDownloadDetails(BuildContext context, String taskId) {
  return showNxPopup<void>(context, builder: (ctx) => _DetailsBody(taskId: taskId, host: context));
}

/// Opens the saved file of a finished download: video and audio in the built-in player,
/// everything else in another app.
Future<void> openFinishedDownload(BuildContext context, WidgetRef ref, DownloadTask task) async {
  final uri = task.outputUri;
  if (uri == null || uri.isEmpty) {
    showToast('File not found');
    return;
  }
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

/// Shares the saved file of a finished download.
Future<void> shareFinishedDownload(WidgetRef ref, DownloadTask task) async {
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

/// Closes the card, but only if it is still the screen on top. Two callers can ask for this at
/// nearly the same time (the Cancel button, and the card noticing its download is gone); the second
/// one must not close another screen underneath.
void _closeIfCurrent(BuildContext context) {
  final route = ModalRoute.of(context);
  if (route != null && route.isCurrent) Navigator.of(context).pop();
}

class _DetailsBody extends ConsumerWidget {
  const _DetailsBody({required this.taskId, required this.host});

  final String taskId;

  /// The screen the card was opened from. Still alive after the card closes, so Open can use it.
  final BuildContext host;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final task = ref.watch(downloadsProvider.select((list) => list.where((t) => t.id == taskId).firstOrNull));
    final notifier = ref.read(downloadsProvider.notifier);

    if (task == null) {
      // Canceled or removed while the card was open.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) _closeIfCurrent(context);
      });
      return const SizedBox(height: 120);
    }

    final pct = (task.progress * 100).round();
    final active = task.status == DownloadStatus.downloading;
    final paused = task.status == DownloadStatus.paused;
    final queued = task.status == DownloadStatus.queued;
    final completed = task.status == DownloadStatus.completed;
    final failed = task.status == DownloadStatus.failed;
    final eta = formatEta(task.etaSeconds == -1 ? null : task.etaSeconds);

    final statusText = switch (task.status) {
      DownloadStatus.downloading => 'Downloading',
      DownloadStatus.paused => 'Paused',
      DownloadStatus.queued => 'Waiting in queue',
      DownloadStatus.completed => 'Saved',
      DownloadStatus.failed => 'Failed',
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: LayoutBuilder(
            builder: (context, box) => ExcludeSemantics(
              child: NxThumb(
                width: box.maxWidth,
                height: box.maxHeight,
                kind: task.kind,
                radius: 0,
                url: task.request.thumbnailUrl,
                icon: task.request.subtitlesOnly ? Icons.subtitles_rounded : null,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(task.title, style: AppText.itemTitle, maxLines: 3, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 4),
              Text(
                [if (task.request.platformName.isNotEmpty) task.request.platformName, task.formatLabel].join(' · '),
                style: AppText.metaSmall,
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('$pct%', style: AppText.title.copyWith(color: AppColors.lime)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(statusText, style: AppText.meta, textAlign: TextAlign.end)),
                ],
              ),
              const SizedBox(height: 10),
              NxProgressBar(value: task.progress),
              const SizedBox(height: 14),
              if (active && task.speed != null) _Stat(label: 'Speed', value: task.speed!),
              if (active && eta != null) _Stat(label: 'Time left', value: eta),
              if ((task.message?.isNotEmpty ?? false)) _Stat(label: 'Now', value: task.message!),
              if (task.status == DownloadStatus.failed && task.error != null)
                _Stat(label: 'Problem', value: task.error!, color: AppColors.error),
              const SizedBox(height: 14),
              if (active || paused)
                NxButton(
                  label: paused ? 'Resume' : 'Pause',
                  onPressed: () => notifier.togglePause(task.id),
                ),
              if (active || paused || queued) ...[
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () {
                    final id = task.id;
                    // Cancel first, then close the card (if it is still the top screen).
                    final canceled = notifier.cancel(id);
                    _closeIfCurrent(context);
                    if (!canceled) return;
                    showUndoToast('Download canceled', () {
                      if (!notifier.undoCancel(id)) showToast('Too late to undo');
                    }, undoWindow: DownloadsNotifier.undoWindow);
                  },
                  style: TextButton.styleFrom(foregroundColor: AppColors.error, minimumSize: const Size(44, 48)),
                  child: const Text('Cancel download'),
                ),
              ],
              if (completed) ...[
                NxButton(
                  label: 'Open',
                  onPressed: () {
                    // Close the card first, then open from the screen behind it (the file may
                    // start the player, which must not end up under this card).
                    Navigator.of(context).pop();
                    if (!host.mounted) return;
                    openFinishedDownload(host, ref, task);
                  },
                ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () => shareFinishedDownload(ref, task),
                  style: TextButton.styleFrom(foregroundColor: AppColors.lime, minimumSize: const Size(44, 48)),
                  child: const Text('Share'),
                ),
              ],
              if (failed) ...[
                NxButton(
                  label: 'Retry',
                  onPressed: () => notifier.retry(task.id),
                ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () {
                    final token = notifier.removeWithUndo(task.id);
                    _closeIfCurrent(context);
                    if (token == null) return;
                    showUndoToast('Download removed from the list', () {
                      if (!notifier.undoClear(token)) showToast('Too late to undo');
                    }, undoWindow: DownloadsNotifier.undoWindow);
                  },
                  style: TextButton.styleFrom(foregroundColor: AppColors.error, minimumSize: const Size(44, 48)),
                  child: const Text('Remove from list'),
                ),
              ],
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(foregroundColor: AppColors.muted, minimumSize: const Size(44, 48)),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.metaSmall),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              style: AppText.metaSmall.copyWith(color: color ?? AppColors.text, fontWeight: FontWeight.w600),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}
