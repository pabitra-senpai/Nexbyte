import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui show FontFeature;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/messenger.dart';
import '../../core/motion.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/media_models.dart';
import '../../shared/widgets/nx_appear.dart';
import '../../shared/widgets/widgets.dart';
import 'download_details.dart';
import 'downloads_provider.dart';

/// Digits of equal width, so a speed or a percent that changes does not make its text jump.
const _tabular = [ui.FontFeature.tabularFigures()];

/// Downloads, grouped: In progress / Needs attention / Completed, with a live speed card on top.
class DownloadsScreen extends ConsumerWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only the list's shape (which downloads, in which state) rebuilds this screen. A progress tick
    // is picked up by the speed card, the playlist cards and the one row it belongs to.
    ref.watch(downloadsProvider.select((list) => [for (final t in list) '${t.id}:${t.status.index}'].join(',')));
    final tasks = ref.read(downloadsProvider);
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
          Text('Downloads', style: AppText.largeTitle),
          const SizedBox(height: 8),
          if (tasks.isEmpty)
            NxEmptyState(
              icon: Icons.arrow_circle_down_outlined,
              title: 'No downloads yet',
              subtitle: 'Paste a link on Home to start.',
              actionLabel: 'Go to Home',
              onAction: () => context.go('/'),
              aboveHeight: 55,
            ),
          if (active.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: _SpeedCard(),
            ),
          if (batches.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 18, 0, 10),
              child: Text('PLAYLISTS · ${batches.length}', style: AppText.sectionLabel),
            ),
            for (final b in batches) _BatchCard(batchId: b.id),
          ],
          _Section(label: 'IN PROGRESS', tasks: active),
          _Section(
            label: 'NEEDS ATTENTION',
            tasks: failed,
            actions: [
              // Shown for one failure too, so the way to try again is always in the same place.
              if (failed.isNotEmpty)
                _HeaderButton(
                  label: failed.length > 1 ? 'Retry all' : 'Retry',
                  semanticLabel: failed.length > 1 ? 'Retry all failed downloads' : 'Retry the failed download',
                  color: AppColors.lime,
                  onPressed: () => ref.read(downloadsProvider.notifier).retryAllFailed(),
                ),
              _HeaderButton(
                label: 'Clear',
                semanticLabel: 'Clear failed downloads',
                color: AppColors.muted,
                onPressed: () => _clearWithUndo(context, ref, DownloadStatus.failed),
              ),
            ],
          ),
          _Section(
            label: 'COMPLETED',
            tasks: done,
            // A labeled button in the header (it used to be an icon with only a tooltip).
            actions: [
              _HeaderButton(
                label: 'Clear',
                semanticLabel: 'Clear finished downloads',
                color: AppColors.muted,
                onPressed: () => _clearWithUndo(context, ref, DownloadStatus.completed),
              ),
            ],
            // The list keeps only the latest finished downloads; say so instead of dropping the rest quietly.
            note: done.length >= DownloadsNotifier.keepCompleted
                ? 'This list keeps the latest ${DownloadsNotifier.keepCompleted} finished downloads. '
                    'Older ones are not shown here, but all your files stay in Library.'
                : null,
          ),
        ],
      ),
    );
  }
}

/// "Clear" of a section: asks first, then removes the rows with an Undo toast.
/// Only the list entries go; files already saved on the phone stay.
Future<void> _clearWithUndo(BuildContext context, WidgetRef ref, DownloadStatus status) async {
  final notifier = ref.read(downloadsProvider.notifier);
  final count = ref.read(downloadsProvider).where((t) => t.status == status).length;
  if (count == 0) return;
  final failed = status == DownloadStatus.failed;
  final noun = '$count ${failed ? 'failed' : 'finished'} download${count == 1 ? '' : 's'}';
  final ok = await showNxConfirm(
    context,
    title: failed ? 'Clear failed downloads?' : 'Clear finished downloads?',
    message: failed
        ? 'This removes $noun from the list. You can undo it for a few seconds.'
        : 'This removes $noun from the list. Your files stay on your phone, and you can undo it for a few seconds.',
    confirmLabel: 'Clear',
    destructive: true,
  );
  if (!ok) return;
  final token = notifier.clearWithUndo(status);
  if (token == null) return;
  showUndoToast('Cleared $noun', () {
    if (!notifier.undoClear(token)) showToast('Too late to undo');
  }, undoWindow: DownloadsNotifier.undoWindow);
}

// ---------------------------------------------------------------- shared look

/// A layered glass card: a faint white gradient with a thin light edge (a plain surface in the
/// light theme). The same language as the glass navigation bar.
class _GlassCard extends StatelessWidget {
  const _GlassCard({required this.child, this.radius = 20, this.padding = EdgeInsets.zero, this.borderColor});

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;

  /// Replaces the thin edge color (a failed download gets a faint red one).
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        // A solid iOS-style card (same as Home and Settings), with a hairline edge.
        color: AppColors.surface,
        border: Border.all(color: borderColor ?? AppColors.border, width: 0.5),
      ),
      child: child,
    );
  }
}

/// 5 px progress line: a plain accent fill on a thin grey track (iOS style).
class _GlowBar extends StatelessWidget {
  const _GlowBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    return Semantics(
      label: 'Progress',
      value: '${(v * 100).round()}%',
      child: Container(
        height: 5,
        decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(3)),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: v),
            duration: nxMotion(context, NxMotion.settle),
            curve: Curves.easeOutCubic,
            builder: (context, w, _) => FractionallySizedBox(
              widthFactor: w.clamp(0.0, 1.0),
              child: Container(decoration: BoxDecoration(color: AppColors.lime, borderRadius: BorderRadius.circular(3))),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round glass icon button (44 px touch area, 38 px circle).
class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return NxPressable(scale: 0.9, child: IconButton(
      tooltip: tooltip,
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      padding: EdgeInsets.zero,
      onPressed: onPressed,
      icon: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.field,
        ),
        child: Icon(icon, size: 18, color: AppColors.text),
      ),
    ));
  }
}

/// A small text button in a section header ("Clear", "Retry all"). 44 px high, and it reads out
/// what it acts on ("Clear finished downloads"), because two sections can each have a "Clear".
class _HeaderButton extends StatelessWidget {
  const _HeaderButton({required this.label, required this.semanticLabel, required this.color, required this.onPressed});

  final String label;
  final String semanticLabel;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(foregroundColor: color, minimumSize: const Size(44, 44)),
      child: Semantics(label: semanticLabel, excludeSemantics: true, child: Text(label)),
    );
  }
}

/// Plain round icon button without the glass circle (for the quiet "cancel" cross).
class _QuietIconButton extends StatelessWidget {
  const _QuietIconButton({required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return NxPressable(scale: 0.9, child: IconButton(
      tooltip: tooltip,
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      padding: EdgeInsets.zero,
      icon: Icon(icon, size: 20, color: AppColors.muted),
      onPressed: onPressed,
    ));
  }
}

/// Small outlined label, like "1080p · MP4".
class _Tag extends StatelessWidget {
  const _Tag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 120),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          text,
          style: AppText.metaSmall.copyWith(fontSize: AppText.caption),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- speed card

/// "4.20MiB/s" or "850KiB/s" (what the engine reports) as bytes per second. 0 when unknown.
double _bytesPerSecond(String? text) {
  if (text == null) return 0;
  final m = RegExp(r'([\d.]+)\s?([KMGT]?)(i?)B/s', caseSensitive: false).firstMatch(text);
  if (m == null) return 0;
  final n = double.tryParse(m.group(1)!) ?? 0;
  final base = m.group(3)!.isEmpty ? 1000.0 : 1024.0;
  final power = switch (m.group(2)!.toUpperCase()) {
    'K' => 1,
    'M' => 2,
    'G' => 3,
    'T' => 4,
    _ => 0,
  };
  return n * math.pow(base, power).toDouble();
}

double _totalSpeed(List<DownloadTask> tasks) {
  var sum = 0.0;
  for (final t in tasks) {
    if (t.status == DownloadStatus.downloading) sum += _bytesPerSecond(t.speed);
  }
  return sum;
}

/// "4.2" + "MB/s", or "850" + "KB/s". A dash while there is no speed yet.
(String, String) _speedParts(double bps) {
  if (bps <= 0) return ('—', '');
  final mb = bps / 1048576;
  if (mb >= 1) return (mb.toStringAsFixed(1), 'MB/s');
  return ((bps / 1024).round().toString(), 'KB/s');
}

String _shortEta(int seconds) {
  if (seconds < 60) return '$seconds sec';
  final m = seconds ~/ 60;
  if (m < 60) return '$m min';
  final h = m ~/ 60;
  final rest = m % 60;
  return rest == 0 ? '$h hr' : '$h hr $rest min';
}

/// The big card on top: the speed of everything that is downloading now, a small graph of the
/// recent speed, the time left, and pause / cancel for all of it.
class _SpeedCard extends ConsumerStatefulWidget {
  const _SpeedCard();

  @override
  ConsumerState<_SpeedCard> createState() => _SpeedCardState();
}

class _SpeedCardState extends ConsumerState<_SpeedCard> {
  static const _keep = 40;

  /// The total speed each time it changed; drawn as the graph. Starts empty with the card.
  final _samples = <double>[];
  double _last = -1;

  void _record(List<DownloadTask> tasks) {
    final v = _totalSpeed(tasks);
    if (v == _last) return;
    _last = v;
    _samples.add(v);
    if (_samples.length > _keep) _samples.removeAt(0);
  }

  @override
  Widget build(BuildContext context) {
    final tasks = [
      for (final t in ref.watch(downloadsProvider))
        if (t.status == DownloadStatus.downloading ||
            t.status == DownloadStatus.paused ||
            t.status == DownloadStatus.queued)
          t,
    ];
    _record(tasks);
    final notifier = ref.read(downloadsProvider.notifier);
    final downloading = tasks.where((t) => t.status == DownloadStatus.downloading).length;
    final queued = tasks.where((t) => t.status == DownloadStatus.queued).length;
    final paused = tasks.where((t) => t.status == DownloadStatus.paused).length;
    final running = downloading + queued > 0;

    var eta = 0;
    for (final t in tasks) {
      final s = t.etaSeconds;
      if (t.status == DownloadStatus.downloading && s != null && s > eta) eta = s;
    }
    final (speedNumber, speedUnit) = _speedParts(_last);
    final summary = [
      if (downloading > 0) '$downloading downloading',
      if (queued > 0) '$queued queued',
      if (paused > 0) '$paused paused',
    ].join(' · ');
    final label = AppText.sectionLabel.copyWith(fontSize: AppText.caption);
    const buttonShape = StadiumBorder();

    return _GlassCard(
      radius: AppRadius.card,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Side by side while they fit; with large text the ETA moves under the speed.
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 8,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('SPEED', style: label),
                    const SizedBox(height: 4),
                    // Shrinks instead of breaking when the big number is wider than the card.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          NxAnimatedNumber(
                            key: ValueKey(speedUnit),
                            text: speedNumber,
                            style: AppText.title.copyWith(
                              fontSize: AppText.heroNumber,
                              fontWeight: FontWeight.w500,
                              letterSpacing: -2,
                              height: 1,
                              fontFeatures: _tabular,
                            ),
                          ),
                          if (speedUnit.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            Text(speedUnit, style: AppText.meta.copyWith(fontSize: AppText.bodySize)),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('SLOWEST ETA', style: label),
                    const SizedBox(height: 6),
                    Text(
                      eta > 0 ? _shortEta(eta) : '—',
                      style: AppText.bodyStrong.copyWith(fontSize: AppText.sheetTitle, fontFeatures: _tabular),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 44,
            width: double.infinity,
            child: Semantics(
              label: 'Download speed over the last few moments',
              // The graph itself cannot be read aloud: give the number it ends on.
              value: speedUnit.isEmpty ? 'No speed yet' : '$speedNumber $speedUnit',
              child: CustomPaint(painter: _SparkPainter(List<double>.of(_samples), AppColors.text)),
            ),
          ),
          const SizedBox(height: 12),
          Text(summary, style: AppText.metaSmall.copyWith(fontSize: AppText.small), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => running ? notifier.pauseAll() : notifier.resumeAll(),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.lime,
                    foregroundColor: AppColors.onLime,
                    minimumSize: const Size(0, 44),
                    shape: buttonShape,
                    textStyle: AppText.button.copyWith(fontSize: AppText.compact),
                  ),
                  child: Text(running ? 'Pause all' : 'Resume all'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  // One Undo in the snackbar brings them all back (same as a playlist's "Cancel all").
                  onPressed: () => notifier.cancelBatch([for (final t in tasks) t.id]),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: BorderSide(color: AppColors.border, width: 0.5),
                    minimumSize: const Size(0, 44),
                    shape: buttonShape,
                    textStyle: AppText.button.copyWith(fontSize: AppText.compact),
                  ),
                  child: const Text('Cancel all'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The speed graph: a smooth line with a soft fade under it. Before there are two samples it is
/// a flat line at the bottom.
class _SparkPainter extends CustomPainter {
  const _SparkPainter(this.samples, this.color);

  final List<double> samples;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final pts = samples.length < 2 ? <double>[0, 0] : samples;
    final top = pts.fold<double>(1, math.max);
    final dx = size.width / (pts.length - 1);
    double yOf(double v) => size.height - 2 - (v / top) * (size.height - 6);

    final line = Path()..moveTo(0, yOf(pts.first));
    for (var i = 1; i < pts.length; i++) {
      final x0 = (i - 1) * dx;
      final x1 = i * dx;
      final mid = (x0 + x1) / 2;
      line.cubicTo(mid, yOf(pts[i - 1]), mid, yOf(pts[i]), x1, yOf(pts[i]));
    }

    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withAlpha(0x47), color.withAlpha(0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_SparkPainter old) {
    // The list is a fresh copy on every build, so compare the values, not the object.
    if (old.color != color || old.samples.length != samples.length) return true;
    for (var i = 0; i < samples.length; i++) {
      if (old.samples[i] != samples[i]) return true;
    }
    return false;
  }
}

// ---------------------------------------------------------------- playlists

class _BatchCard extends ConsumerWidget {
  const _BatchCard({required this.batchId});

  final String batchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final found = BatchSummary.from(ref.watch(downloadsProvider)).where((x) => x.id == batchId);
    if (found.isEmpty) return const SizedBox.shrink();
    final b = found.first;
    final notifier = ref.read(downloadsProvider.notifier);
    final pct = ((b.isFinished ? 1.0 : b.progress) * 100).round();
    final stat = AppText.metaSmall;
    final isDark = AppColors.brightness == Brightness.dark;
    final buttonStyle = TextButton.styleFrom(
      foregroundColor: AppColors.lime,
      minimumSize: const Size(44, 40),
      padding: const EdgeInsets.symmetric(horizontal: 10),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // A faint second layer under the card: this is a collection of downloads.
          Positioned(
            left: 10,
            right: 10,
            bottom: -5,
            height: 22,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
                color: isDark ? const Color(0x05FFFFFF) : null,
                border: Border.all(color: isDark ? const Color(0x12FFFFFF) : AppColors.border),
              ),
            ),
          ),
          _GlassCard(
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
                      NxAnimatedNumber(text: '$pct', suffix: '%', style: stat.copyWith(fontFeatures: _tabular)),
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
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _GlowBar(value: b.isFinished ? 1 : b.progress),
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
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- sections and rows

class _Section extends StatelessWidget {
  const _Section({required this.label, required this.tasks, this.actions = const [], this.note});

  final String label;
  final List<DownloadTask> tasks;
  final List<Widget> actions;

  /// A line of small text under the header (for example why older rows are not listed).
  final String? note;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 18, 0, 4),
          child: Row(
            children: [
              Expanded(child: Text('$label · ${tasks.length}', style: AppText.sectionLabel)),
              ...actions,
            ],
          ),
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(note!, style: AppText.metaSmall),
          ),
        for (var i = 0; i < tasks.length; i++)
          NxAppear(
            key: ValueKey(tasks[i].id),
            index: i,
            // No size animation at all with "Remove animations".
            child: _SizeSettle(
              // Own layer: a progress update repaints this row, not the whole list.
              child: RepaintBoundary(child: _TaskRow(taskId: tasks[i].id)),
            ),
          ),
      ],
    );
  }
}

class _SizeSettle extends StatelessWidget {
  const _SizeSettle({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: child,
    );
  }
}

/// One row of the list. It follows its own download, so a progress tick rebuilds this row only.
class _TaskRow extends ConsumerWidget {
  const _TaskRow({required this.taskId});

  final String taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final task = ref.watch(downloadsProvider.select((list) => list.where((t) => t.id == taskId).firstOrNull));
    if (task == null) return const SizedBox.shrink();
    return _SwipeToRemove(task: task, child: _TaskRowBody(task: task));
  }
}

class _TaskRowBody extends ConsumerWidget {
  const _TaskRowBody({required this.task});

  final DownloadTask task;

  /// No confirmation: the cross is one tap, and "Undo" in the snackbar brings the download back.
  void _cancel(DownloadsNotifier notifier) {
    final id = task.id;
    if (!notifier.cancel(id)) return;
    showUndoToast('Download canceled', () {
      if (!notifier.undoCancel(id)) showToast('Too late to undo');
    }, undoWindow: DownloadsNotifier.undoWindow);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(downloadsProvider.notifier);
    final thumbUrl = task.request.thumbnailUrl;
    final pct = (task.progress * 100).round();

    Widget leading = NxThumb(
      width: 60,
      height: 60,
      radius: 14,
      kind: task.kind,
      url: thumbUrl,
      icon: task.request.subtitlesOnly ? Icons.subtitles_rounded : null,
    );
    String? tag;
    String sub = '';
    String? hint; // a second small line under [sub] (failed rows: how to see the whole error)
    RetryInfo? retry; // queued and waiting for an automatic retry: the line counts down by itself
    Color subColor = AppColors.muted;
    var showBar = false;
    var actions = const <Widget>[];
    VoidCallback? onTap;

    final cancelAction = _QuietIconButton(
      icon: Icons.close_rounded,
      tooltip: 'Cancel',
      onPressed: () => _cancel(notifier),
    );

    switch (task.status) {
      case DownloadStatus.downloading:
        final parts = <String>['$pct%'];
        if ((task.message?.isNotEmpty ?? false)) {
          parts.add(task.message!);
        } else if (task.speed != null) {
          parts.add(task.speed!);
        }
        final eta = formatEta(task.etaSeconds == -1 ? null : task.etaSeconds);
        if (eta != null) parts.add('$eta left');
        tag = task.formatLabel;
        sub = parts.join(' · ');
        showBar = true;
        onTap = () => showDownloadDetails(context, task.id);
        actions = [
          _GlassIconButton(icon: Icons.pause_rounded, tooltip: 'Pause', onPressed: () => notifier.togglePause(task.id)),
          cancelAction,
        ];
      case DownloadStatus.paused:
        tag = task.formatLabel;
        sub = '$pct% · Paused';
        showBar = true;
        onTap = () => showDownloadDetails(context, task.id);
        actions = [
          _GlassIconButton(
            icon: Icons.play_arrow_rounded,
            tooltip: 'Resume',
            onPressed: () => notifier.togglePause(task.id),
          ),
          cancelAction,
        ];
      case DownloadStatus.queued:
        retry = notifier.retryInfo(task.id);
        sub = (task.message?.isNotEmpty ?? false) ? task.message! : 'Waiting in queue';
        onTap = () => showDownloadDetails(context, task.id);
        actions = [cancelAction];
      case DownloadStatus.completed:
        // The picture stays; a small green check marks it as saved.
        leading = Stack(
          clipBehavior: Clip.none,
          children: [
            leading,
            Positioned(
              right: -5,
              bottom: -5,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: 1),
                duration: nxMotion(context, 500), // none when the phone asks for no animations
                curve: Curves.elasticOut,
                builder: (context, v, child) => Transform.scale(scale: v, child: child),
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.surface, width: 2),
                  ),
                  child: Icon(Icons.check_rounded, size: 13, color: AppColors.onSuccess),
                ),
              ),
            ),
          ],
        );
        tag = task.formatLabel;
        sub = 'Saved · Tap to open';
        onTap = () => openFinishedDownload(context, ref, task);
        actions = [
          _GlassIconButton(
            icon: Icons.share_rounded,
            tooltip: 'Share',
            onPressed: () => shareFinishedDownload(ref, task),
          ),
        ];
      case DownloadStatus.failed:
        sub = task.error ?? 'Download failed';
        subColor = AppColors.error;
        hint = 'Tap for details';
        onTap = () => showDownloadDetails(context, task.id);
        actions = [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: FilledButton(
              onPressed: () => notifier.retry(task.id),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.lime,
                foregroundColor: AppColors.onLime,
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: const StadiumBorder(),
                textStyle: AppText.button.copyWith(fontSize: AppText.compact),
              ),
              child: const Text('Retry'),
            ),
          ),
        ];
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _GlassCard(
        borderColor: task.status == DownloadStatus.failed ? AppColors.error.withAlpha(0x59) : null,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, 12, actions.isEmpty ? 12 : 4, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    leading,
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(task.title, style: AppText.bodyStrong.copyWith(fontSize: AppText.bodySize), maxLines: 1, overflow: TextOverflow.ellipsis),
                          if (showBar) ...[
                            const SizedBox(height: 8),
                            _GlowBar(value: task.progress),
                            const SizedBox(height: 7),
                          ] else
                            const SizedBox(height: 4),
                          Row(
                            children: [
                              if (tag != null) ...[
                                _Tag(tag),
                                const SizedBox(width: 6),
                              ],
                              Expanded(
                                child: retry != null
                                    ? _RetryCountdown(
                                        retry: retry,
                                        style: AppText.metaSmall.copyWith(fontSize: AppText.small, color: subColor, fontFeatures: _tabular),
                                      )
                                    : Text(
                                        sub,
                                        style: AppText.metaSmall.copyWith(fontSize: AppText.small, color: subColor, fontFeatures: _tabular),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                              ),
                            ],
                          ),
                          if (hint != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              hint,
                              style: AppText.metaSmall.copyWith(fontSize: AppText.caption, color: AppColors.muted),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                    ...actions,
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Connection lost. Trying again in 8 s (1 of 3)", counting down every second until the retry starts.
class _RetryCountdown extends StatefulWidget {
  const _RetryCountdown({required this.retry, required this.style});

  final RetryInfo retry;
  final TextStyle style;

  @override
  State<_RetryCountdown> createState() => _RetryCountdownState();
}

class _RetryCountdownState extends State<_RetryCountdown> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ms = widget.retry.at.difference(DateTime.now()).inMilliseconds;
    // Round up, so the line never shows "0 s" while there is still a moment to wait.
    final seconds = ms <= 0 ? 0 : (ms / 1000).ceil();
    return Text(
      DownloadsNotifier.retryMessage(Duration(seconds: seconds), widget.retry.attempt, widget.retry.total),
      style: widget.style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// A finished or failed row can be swiped away. Only the list entry goes (a saved file stays), and
/// the same Undo as "Remove from list" brings it back. A running row is not swipeable: it has
/// its own cross, which cancels it.
class _SwipeToRemove extends ConsumerWidget {
  const _SwipeToRemove({required this.task, required this.child});

  final DownloadTask task;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (task.status != DownloadStatus.completed && task.status != DownloadStatus.failed) return child;
    final notifier = ref.read(downloadsProvider.notifier);
    Widget hint(Alignment align) => Container(
          alignment: align,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Icon(Icons.delete_outline_rounded, color: AppColors.muted),
        );
    return Dismissible(
      key: ValueKey('swipe-${task.id}'),
      background: hint(Alignment.centerLeft),
      secondaryBackground: hint(Alignment.centerRight),
      dismissThresholds: const {DismissDirection.startToEnd: 0.4, DismissDirection.endToStart: 0.4},
      onDismissed: (_) {
        nxHaptic(NxHaptic.light);
        final token = notifier.removeWithUndo(task.id);
        if (token == null) return;
        showUndoToast('Download removed from the list', () {
          if (!notifier.undoClear(token)) showToast('Too late to undo');
        }, undoWindow: DownloadsNotifier.undoWindow);
      },
      child: child,
    );
  }
}
