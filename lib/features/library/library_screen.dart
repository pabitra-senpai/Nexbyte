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
import 'library_provider.dart';

/// Most files one "Share" sends at once (some apps struggle with very long lists).
const _maxShareFiles = 50;

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  String _query = '';
  MediaKind? _filter; // null = All

  /// Ids of the selected files. Selection mode is on while this is not empty.
  final Set<String> _selected = {};
  bool get _selecting => _selected.isNotEmpty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(libraryProvider.notifier).refreshExistence());
  }

  void _toggle(String id) => setState(() {
        if (!_selected.remove(id)) _selected.add(id);
      });

  void _clearSelection() => setState(_selected.clear);

  List<LibraryItem> _chosen(List<LibraryItem> all) => [for (final i in all) if (_selected.contains(i.id)) i];

  Future<void> _chooseSort() async {
    final current = ref.read(librarySortProvider);
    final v = await showChoiceSheet<LibrarySort>(
      context,
      title: 'Sort by',
      selected: current,
      options: [for (final s in LibrarySort.values) (librarySortLabel(s), s)],
    );
    if (v != null) ref.read(librarySortProvider.notifier).set(v);
  }

  Future<void> _shareSelected(List<LibraryItem> all) async {
    final chosen = _chosen(all);
    final present = [for (final i in chosen) if (!i.missing) i];
    if (present.isEmpty) {
      showToast('These files are missing, so they cannot be shared');
      return;
    }
    final send = present.take(_maxShareFiles).toList();
    try {
      final engine = ref.read(engineProvider);
      if (send.length == 1) {
        await engine.shareFile(send.first.uri, send.first.mime);
      } else {
        await engine.shareFiles([for (final i in send) (uri: i.uri, mime: i.mime)]);
      }
    } catch (_) {
      showToast('Could not share these files');
      return;
    }
    if (present.length > send.length) {
      showToast('Shared the first $_maxShareFiles files');
    } else if (chosen.length > present.length) {
      showToast('Missing files were skipped');
    }
  }

  Future<void> _deleteSelected(List<LibraryItem> all) async {
    final chosen = _chosen(all);
    if (chosen.isEmpty) return;
    final ok = await showNxConfirm(
      context,
      title: chosen.length == 1 ? 'Delete this file?' : 'Delete ${chosen.length} files?',
      message: 'They will be deleted from your phone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final notifier = ref.read(libraryProvider.notifier);
    final ids = [for (final i in chosen) i.id];
    notifier.deleteMany(chosen);
    _clearSelection();
    showUndoToast(ids.length == 1 ? 'File deleted' : '${ids.length} files deleted', () {
      final back = notifier.undoDeleteMany(ids);
      if (back == 0) {
        showToast('Too late to undo');
      } else if (back < ids.length) {
        showToast('Some files could not be restored');
      }
    });
  }

  void _removeMissing() {
    final n = ref.read(libraryProvider.notifier).removeMissing();
    if (n > 0) showToast(n == 1 ? 'Removed 1 missing file from the list' : 'Removed $n missing files from the list');
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(libraryProvider);
    final sort = ref.watch(librarySortProvider);

    // Files that disappeared (deleted, cleared) can no longer be selected.
    final liveIds = {for (final i in all) i.id};
    _selected.removeWhere((id) => !liveIds.contains(id));

    final items = sortLibrary(
      all
          .where((i) => _filter == null || i.kind == _filter)
          .where((i) => i.title.toLowerCase().contains(_query.toLowerCase()))
          .toList(),
      sort,
    );
    final stats = libraryStats(all);
    final allVisibleSelected = items.isNotEmpty && items.every((i) => _selected.contains(i.id));

    return Stack(
      children: [
        ScreenScaffold(
          title: 'Library',
          children: [
            NxCard(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, color: AppColors.muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Semantics(
                      label: 'Search saved files',
                      textField: true,
                      child: TextField(
                        style: AppText.body,
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          hintText: 'Search saved files',
                          hintStyle: AppText.meta,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: [
                NxChip(label: 'All', active: _filter == null, onTap: () => setState(() => _filter = null)),
                NxChip(label: 'Video', active: _filter == MediaKind.video, onTap: () => setState(() => _filter = MediaKind.video)),
                NxChip(label: 'Audio', active: _filter == MediaKind.audio, onTap: () => setState(() => _filter = MediaKind.audio)),
                NxChip(label: 'Image', active: _filter == MediaKind.image, onTap: () => setState(() => _filter = MediaKind.image)),
                NxChip(label: 'Sort: ${librarySortLabel(sort)}', muted: true, onTap: _chooseSort),
              ],
            ),
            const SizedBox(height: 8),
            if (all.isNotEmpty) ...[
              _StorageCard(stats: stats, onRemoveMissing: _removeMissing),
              const SizedBox(height: 12),
            ],
            if (items.isEmpty)
              NxEmptyState(
                icon: Icons.video_library_outlined,
                title: all.isEmpty ? 'Nothing saved yet' : 'No matches',
                subtitle: all.isEmpty ? 'Finished downloads appear here.' : 'Try another search or filter.',
              ),
            for (var i = 0; i < items.length; i++)
              NxAppear(
                key: ValueKey(items[i].id),
                index: i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _LibraryRow(
                    item: items[i],
                    selecting: _selecting,
                    selected: _selected.contains(items[i].id),
                    onToggle: () => _toggle(items[i].id),
                  ),
                ),
              ),
            // Room so the selection bar never covers the last file.
            if (_selecting) const SizedBox(height: 76),
          ],
        ),
        if (_selecting)
          Positioned(
            left: 24,
            right: 24,
            bottom: 12,
            child: _SelectionBar(
              count: _selected.length,
              allSelected: allVisibleSelected,
              onClose: _clearSelection,
              onToggleAll: () => setState(() {
                if (allVisibleSelected) {
                  _selected.removeAll([for (final i in items) i.id]);
                } else {
                  _selected.addAll([for (final i in items) i.id]);
                }
              }),
              onShare: () => _shareSelected(all),
              onDelete: () => _deleteSelected(all),
            ),
          ),
      ],
    );
  }
}

/// Bar shown at the bottom while files are selected.
class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.count,
    required this.allSelected,
    required this.onClose,
    required this.onToggleAll,
    required this.onShare,
    required this.onDelete,
  });

  final int count;
  final bool allSelected;
  final VoidCallback onClose;
  final VoidCallback onToggleAll;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return NxCard(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Cancel selection',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 48),
            icon: Icon(Icons.close_rounded, color: AppColors.muted),
            onPressed: onClose,
          ),
          Expanded(child: Text('$count selected', style: AppText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis)),
          TextButton(
            onPressed: onToggleAll,
            style: TextButton.styleFrom(foregroundColor: AppColors.lime, minimumSize: const Size(44, 44)),
            child: Text(allSelected ? 'None' : 'All'),
          ),
          IconButton(
            tooltip: 'Share selected',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 48),
            icon: Icon(Icons.share_outlined, color: AppColors.text),
            onPressed: onShare,
          ),
          IconButton(
            tooltip: 'Delete selected',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 48),
            icon: Icon(Icons.delete_outline_rounded, color: AppColors.error),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

/// How much space the saved files take, in total and per type.
class _StorageCard extends StatelessWidget {
  const _StorageCard({required this.stats, required this.onRemoveMissing});

  final LibraryStats stats;
  final VoidCallback onRemoveMissing;

  static Color _color(MediaKind k) => switch (k) {
        MediaKind.video => AppColors.lime,
        MediaKind.audio => AppColors.warn,
        MediaKind.image => AppColors.muted,
      };

  static String _label(MediaKind k) => switch (k) {
        MediaKind.video => 'Video',
        MediaKind.audio => 'Audio',
        MediaKind.image => 'Image',
      };

  @override
  Widget build(BuildContext context) {
    final total = stats.totalBytes;
    return NxCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.storage_rounded, color: AppColors.muted, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text('Storage used', style: AppText.meta)),
              Text(formatBytes(total), style: AppText.bodyStrong),
            ],
          ),
          if (total > 0) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                height: 8,
                child: ColoredBox(
                  color: AppColors.limeTrack,
                  child: Row(
                    children: [
                      for (final k in MediaKind.values)
                        if ((stats.bytes[k] ?? 0) > 0)
                          Expanded(
                            flex: ((stats.bytes[k]! * 1000) ~/ total).clamp(1, 1000).toInt(),
                            child: ColoredBox(color: _color(k)),
                          ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              for (final k in MediaKind.values)
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: _color(k), shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_label(k), style: AppText.metaSmall),
                            Text(
                              '${formatBytes(stats.bytes[k] ?? 0)} · ${stats.counts[k] ?? 0}',
                              style: AppText.meta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (stats.unknownSize > 0) ...[
            const SizedBox(height: 8),
            Text(
              stats.unknownSize == 1 ? '1 file has no size recorded' : '${stats.unknownSize} files have no size recorded',
              style: AppText.metaSmall,
            ),
          ],
          if (stats.missing > 0) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    stats.missing == 1 ? '1 file is missing' : '${stats.missing} files are missing',
                    style: AppText.metaSmall.copyWith(color: AppColors.error),
                  ),
                ),
                TextButton(
                  onPressed: onRemoveMissing,
                  style: TextButton.styleFrom(foregroundColor: AppColors.lime, minimumSize: const Size(44, 44)),
                  child: const Text('Remove from list'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _LibraryRow extends ConsumerWidget {
  const _LibraryRow({
    required this.item,
    required this.selecting,
    required this.selected,
    required this.onToggle,
  });

  final LibraryItem item;
  final bool selecting;
  final bool selected;
  final VoidCallback onToggle;

  Future<void> _open(WidgetRef ref) async {
    if (item.missing) {
      showToast('File not found. It may have been deleted.');
      return;
    }
    try {
      await ref.read(engineProvider).openFile(item.uri, item.mime);
    } catch (_) {
      showToast('No app can open this file');
    }
  }

  Future<void> _share(WidgetRef ref) async {
    if (item.missing) {
      showToast('File not found. It may have been deleted.');
      return;
    }
    try {
      await ref.read(engineProvider).shareFile(item.uri, item.mime);
    } catch (_) {
      showToast('Could not share this file');
    }
  }

  void _delete(WidgetRef ref) {
    final notifier = ref.read(libraryProvider.notifier);
    notifier.delete(item);
    showUndoToast('File deleted', () {
      if (!notifier.undoDelete(item.id)) showToast('Too late to undo');
    });
  }

  Future<void> _showActions(BuildContext context, WidgetRef ref) async {
    final choice = await showNxPopup<String>(
      context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Text(item.title, style: AppText.itemTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          if (item.missing) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('This file is no longer on your phone.', style: AppText.metaSmall.copyWith(color: AppColors.error)),
            ),
            _SheetAction(
              icon: Icons.playlist_remove_rounded,
              label: 'Remove from list',
              color: AppColors.error,
              onTap: () => Navigator.of(ctx).pop('remove'),
            ),
          ] else ...[
            _SheetAction(icon: Icons.share_outlined, label: 'Share', onTap: () => Navigator.of(ctx).pop('share')),
            _SheetAction(icon: Icons.check_circle_outline_rounded, label: 'Select', onTap: () => Navigator.of(ctx).pop('select')),
            _SheetAction(
              icon: Icons.delete_outline_rounded,
              label: 'Delete',
              color: AppColors.error,
              onTap: () => Navigator.of(ctx).pop('delete'),
            ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
    if (choice == 'share') await _share(ref);
    if (choice == 'select') onToggle();
    if (choice == 'remove') {
      ref.read(libraryProvider.notifier).removeRecords([item.id]);
      showToast('Removed from the list');
    }
    if (choice == 'delete') {
      if (!context.mounted) return;
      final ok = await showNxConfirm(
        context,
        title: 'Delete this file?',
        message: 'It will be deleted from your phone.',
        confirmLabel: 'Delete',
        destructive: true,
      );
      if (ok) _delete(ref);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meta = item.sizeBytes != null ? '${item.meta} · ${formatBytes(item.sizeBytes!)}' : item.meta;
    final card = NxCard(
      child: InkWell(
        onTap: selecting ? onToggle : () => _open(ref),
        onLongPress: selecting ? null : onToggle,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: Row(
            children: [
              NxThumb(width: 72, height: 54, kind: item.kind, radius: 10, url: item.thumbnailUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title, style: AppText.bodyStrong, maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    if (item.missing)
                      Row(
                        children: [
                          Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 14),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text('File missing', style: AppText.metaSmall.copyWith(color: AppColors.error)),
                          ),
                        ],
                      )
                    else
                      Text(meta, style: AppText.metaSmall.copyWith(color: AppColors.muted)),
                  ],
                ),
              ),
              if (selecting)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Icon(
                    selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                    color: selected ? AppColors.lime : AppColors.radioOff,
                  ),
                )
              else
                IconButton(
                  tooltip: 'More',
                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                  icon: Icon(Icons.more_vert_rounded, color: AppColors.muted),
                  onPressed: () => _showActions(context, ref),
                ),
            ],
          ),
        ),
      ),
    );
    return Semantics(
      selected: selected,
      child: Opacity(
        opacity: item.missing ? 0.6 : 1,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: selected ? Border.all(color: AppColors.lime, width: 1.5) : null,
          ),
          child: card,
        ),
      ),
    );
  }
}

class _SheetAction extends StatelessWidget {
  const _SheetAction({required this.icon, required this.label, required this.onTap, this.color});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            Icon(icon, color: color ?? AppColors.muted),
            const SizedBox(width: 16),
            Text(label, style: color == null ? AppText.body : AppText.body.copyWith(color: color)),
          ],
        ),
      ),
    );
  }
}
