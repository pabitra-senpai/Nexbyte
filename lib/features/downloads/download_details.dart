import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/messenger.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/media_models.dart';
import '../../shared/widgets/widgets.dart';
import 'downloads_provider.dart';

/// Opens a card for one download that updates while you look at it: a large picture of the
/// video, the percentage, speed and time left, with pause / resume and cancel.
///
/// The picture is the thumbnail of the link, not the partly downloaded file: yt-dlp saves
/// video and audio as separate pieces and joins them at the end, so there is nothing
/// playable before the download is finished.
Future<void> showDownloadDetails(BuildContext context, String taskId) {
  return showNxPopup<void>(context, builder: (ctx) => _DetailsBody(taskId: taskId));
}

class _DetailsBody extends ConsumerWidget {
  const _DetailsBody({required this.taskId});

  final String taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final task = ref.watch(downloadsProvider.select((list) => list.where((t) => t.id == taskId).firstOrNull));
    final notifier = ref.read(downloadsProvider.notifier);

    if (task == null) {
      // Canceled or removed while the card was open.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
      });
      return const SizedBox(height: 120);
    }

    final pct = (task.progress * 100).round();
    final active = task.status == DownloadStatus.downloading;
    final paused = task.status == DownloadStatus.paused;
    final queued = task.status == DownloadStatus.queued;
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
                    Navigator.of(context).pop();
                    if (!notifier.cancel(id)) return;
                    showUndoToast('Download canceled', () {
                      if (!notifier.undoCancel(id)) showToast('Too late to undo');
                    }, undoWindow: DownloadsNotifier.undoWindow);
                  },
                  style: TextButton.styleFrom(foregroundColor: AppColors.error, minimumSize: const Size(44, 48)),
                  child: const Text('Cancel download'),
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
