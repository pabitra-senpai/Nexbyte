import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/messenger.dart';
import '../../core/motion.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/formatters.dart';
import '../../data/engine/engine_channel.dart';
import '../../data/models/media_models.dart';
import '../../data/repositories/prefs.dart';
import '../../shared/widgets/nx_appear.dart';
import '../../shared/widgets/nx_glass.dart';
import '../../shared/widgets/widgets.dart';
import '../player/open_media.dart';
import 'library_provider.dart';

/// Most files one "Share" sends at once (some apps struggle with very long lists).
const _maxShareFiles = 50;

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> with WidgetsBindingObserver {
  static const _hintSeenKey = 'library_select_hint_seen';

  final _search = TextEditingController();
  String _query = '';
  MediaKind? _filter; // null = All
  bool _subtitleFilter = false; // true = only caption files (.srt / .vtt)

  /// Ids of the selected files. Selection mode is on while this is not empty.
  /// Files that are gone from the list are dropped in the listener in [build].
  final Set<String> _selected = {};

  bool _tabActive = false;

  /// The "touch and hold to select" line is shown until it is dismissed or selection was used once.
  bool _hintSeen = true;

  /// Room used above the empty message (title, search, chips). The first frame uses this guess; after
  /// that the real height is measured (see [_measureAbove]), so it follows large fonts and wrapped chips.
  double _emptyAbove = 225;
  final _emptyAnchor = GlobalKey();

  @override
  void initState() {
    super.initState();
    try {
      _hintSeen = ref.read(sharedPrefsProvider).getBool(_hintSeenKey) ?? false;
    } catch (_) {
      _hintSeen = true; // no preferences: no hint
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(libraryProvider.notifier).refreshExistence());
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _search.dispose();
    super.dispose();
  }

  void _markHintSeen() {
    if (_hintSeen) return;
    setState(() => _hintSeen = true);
    try {
      unawaited(ref.read(sharedPrefsProvider).setBool(_hintSeenKey, true));
    } catch (_) {}
  }

  /// Measures how much room the empty message really has above it.
  void _measureAbove() {
    final anchor = _emptyAnchor.currentContext;
    final render = anchor?.findRenderObject();
    if (!mounted || anchor == null || render == null || !render.attached) return;
    // A list that was scrolled would give a shifted answer.
    final scrolled = (Scrollable.maybeOf(anchor)?.position.pixels ?? 0) > 0.5;
    if (scrolled) return;
    final top = render.getTransformTo(null).getTranslation().y; // distance from the top of the screen
    final above = top - MediaQuery.paddingOf(context).top;
    if (above > 0 && (above - _emptyAbove).abs() > 1) setState(() => _emptyAbove = above);
  }

  /// The tab keeps its state while another tab is shown, so initState runs only once.
  /// Check the files again whenever this tab becomes visible (its tickers switch on).
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = TickerMode.valuesOf(context).enabled;
    if (active && !_tabActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(libraryProvider.notifier).refreshExistence();
      });
    }
    _tabActive = active;
  }

  /// Files may have been deleted in a file manager while the app was in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) ref.read(libraryProvider.notifier).refreshExistence();
  }

  void _toggle(String id) {
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
    if (_selected.isNotEmpty) _markHintSeen(); // they found it
  }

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
    await ref.read(libraryProvider.notifier).refreshExistence();
    if (!mounted) return;
    final fresh = ref.read(libraryProvider);
    final chosen = _chosen(fresh);
    final present = [for (final i in chosen) if (!i.missing) i];
    if (present.isEmpty) {
      showToast('These files are missing, so they cannot be shared');
      return;
    }
    if (present.length > _maxShareFiles) {
      final ok = await showNxConfirm(
        context,
        title: 'Share the first $_maxShareFiles files?',
        message: 'You selected ${present.length} files. Nexbyte shares up to $_maxShareFiles at once, '
            'because some apps struggle with longer lists. Choose fewer files if you want to pick which ones go.',
        confirmLabel: 'Share first $_maxShareFiles',
      );
      if (!ok || !mounted) return;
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
      // The files that did not go are one tap away, so the next share is not a hunt through the list.
      final rest = {for (final i in present.skip(send.length)) i.id};
      showToast(
        'Shared ${send.length} of ${present.length} files',
        actionLabel: 'Select the rest',
        onAction: () {
          if (!mounted) return;
          setState(() {
            _selected
              ..clear()
              ..addAll(rest);
          });
        },
      );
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
    }, undoWindow: LibraryNotifier.undoWindow);
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(libraryProvider);
    final sort = ref.watch(librarySortProvider);

    // Files that disappeared (deleted, cleared) can no longer be selected. The set is cleaned when
    // the list changes (not here, while building); this frame already counts only files that exist.
    ref.listen<List<LibraryItem>>(libraryProvider, (_, next) {
      final live = {for (final i in next) i.id};
      if (mounted && _selected.any((id) => !live.contains(id))) {
        setState(() => _selected.removeWhere((id) => !live.contains(id)));
      }
    });
    final liveIds = {for (final i in all) i.id};
    final selection = {for (final id in _selected) if (liveIds.contains(id)) id};
    final selecting = selection.isNotEmpty;

    final items = sortLibrary(
      all
          .where((i) => _subtitleFilter
              ? i.isSubtitle
              : (_filter == null || (i.kind == _filter && !i.isSubtitle)))
          .where((i) => i.title.toLowerCase().contains(_query.toLowerCase()))
          .toList(),
      sort,
    );
    final shownSelected = items.where((i) => selection.contains(i.id)).length;
    final allVisibleSelected = items.isNotEmpty && shownSelected == items.length;

    if (items.isEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => _measureAbove());

    return Stack(
      children: [
        ScreenScaffold(
          title: 'Library',
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          // Pull down to check every file again (for example after deleting some in a file manager).
          onRefresh: () => ref.read(libraryProvider.notifier).refreshExistence(force: true),
          children: [
            NxSearchField(
              controller: _search,
              hint: 'Search saved files',
              semanticsLabel: 'Search saved files',
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 4),
            // One sideways row (scrolls when the chips do not fit), like an iOS filter bar.
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
              children: [
                NxChip(label: 'All', active: _filter == null && !_subtitleFilter, onTap: () => setState(() {
                      _filter = null;
                      _subtitleFilter = false;
                    })),
                const SizedBox(width: 8),
                NxChip(label: 'Video', active: _filter == MediaKind.video && !_subtitleFilter, onTap: () => setState(() {
                      _filter = MediaKind.video;
                      _subtitleFilter = false;
                    })),
                const SizedBox(width: 8),
                NxChip(label: 'Audio', active: _filter == MediaKind.audio && !_subtitleFilter, onTap: () => setState(() {
                      _filter = MediaKind.audio;
                      _subtitleFilter = false;
                    })),
                const SizedBox(width: 8),
                NxChip(label: 'Image', active: _filter == MediaKind.image && !_subtitleFilter, onTap: () => setState(() {
                      _filter = MediaKind.image;
                      _subtitleFilter = false;
                    })),
                const SizedBox(width: 8),
                NxChip(label: 'Subtitle', active: _subtitleFilter, onTap: () => setState(() {
                      _filter = null;
                      _subtitleFilter = true;
                    })),
                const SizedBox(width: 8),
                NxChip(label: 'Sort: ${librarySortLabel(sort)}', muted: true, onTap: _chooseSort),
              ],
            ),
            ),
            const SizedBox(height: 8),
            // Selecting several files starts with a long press; say so once.
            if (!_hintSeen && !selecting && items.length > 1)
              _SelectHint(onDismiss: _markHintSeen),
            // Zero-size marker: its position tells how much room the empty message has above it.
            if (items.isEmpty) SizedBox.shrink(key: _emptyAnchor),
            if (items.isEmpty)
              NxEmptyState(
                icon: all.isEmpty ? Icons.play_arrow_outlined : Icons.video_library_outlined,
                title: all.isEmpty ? 'Nothing saved yet' : 'No matches',
                subtitle: all.isEmpty ? 'Finished downloads appear here.' : 'Try another search or filter.',
                // Only when the Library itself is empty; "No matches" has nothing to go and do.
                actionLabel: all.isEmpty ? 'See downloads' : null,
                onAction: all.isEmpty ? () => context.go('/downloads') : null,
                aboveHeight: _emptyAbove,
              ),
            for (var i = 0; i < items.length; i++)
              NxAppear(
                key: ValueKey(items[i].id),
                index: i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _LibraryRow(
                    item: items[i],
                    selecting: selecting,
                    selected: selection.contains(items[i].id),
                    onToggle: () => _toggle(items[i].id),
                  ),
                ),
              ),
            // Room under the last row for the floating selection bar (taller when it is stacked).
            if (selecting)
              SizedBox(
                height: _SelectionBar.stacks(context) ? 76 + 48 * _textScale(context) : 76,
              ),
          ],
        ),
        if (selecting)
          Positioned(
            left: 24,
            right: 24,
            bottom: 12 + math.max(MediaQuery.paddingOf(context).bottom, MediaQuery.viewInsetsOf(context).bottom), // above the navigation bar and the keyboard
            child: _SelectionBar(
              shownSelected: shownSelected,
              shownTotal: items.length,
              hiddenSelected: selection.length - shownSelected,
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
double _textScale(BuildContext context) => MediaQuery.textScalerOf(context).scale(14) / 14;

class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.shownSelected,
    required this.shownTotal,
    required this.hiddenSelected,
    required this.allSelected,
    required this.onClose,
    required this.onToggleAll,
    required this.onShare,
    required this.onDelete,
  });

  /// Selected files among the ones the list shows now, how many the list shows, and selected
  /// files that the current search or filter hides.
  final int shownSelected;
  final int shownTotal;
  final int hiddenSelected;
  final bool allSelected;
  final VoidCallback onClose;
  final VoidCallback onToggleAll;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  /// With large text or on a very narrow screen the count and the buttons do not fit in one row,
  /// so the bar puts the buttons under the count.
  static bool stacks(BuildContext context) =>
      _textScale(context) > 1.15 || MediaQuery.sizeOf(context).width < 340;

  @override
  Widget build(BuildContext context) {
    final close = IconButton(
      tooltip: 'Cancel selection',
      constraints: const BoxConstraints(minWidth: 44, minHeight: 48),
      icon: Icon(Icons.close_rounded, color: AppColors.muted),
      onPressed: onClose,
    );
    final count = Text(
      '$shownSelected of $shownTotal selected${hiddenSelected > 0 ? ' · +$hiddenSelected hidden' : ''}',
      style: AppText.bodyStrong.copyWith(fontSize: AppText.base),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
    final toggle = TextButton(
      onPressed: onToggleAll,
      style: TextButton.styleFrom(foregroundColor: AppColors.lime, minimumSize: const Size(44, 44)),
      // "Shown" = the files the list shows now (a search or filter may hide others).
      child: Semantics(
        label: allSelected ? 'Deselect all shown files' : 'Select all shown files',
        excludeSemantics: true,
        child: Text(allSelected ? 'None shown' : 'All shown'),
      ),
    );
    final actions = [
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
    ];
    // Floats over the list: frosted, lifted by a soft shadow, and it rises into place.
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: nxMotion(context, 220),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * 14), child: child),
      ),
      child: NxGlass(
        radius: AppRadius.sheet,
        blur: 14,
        lifted: true,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: stacks(context)
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(children: [close, Expanded(child: count), const SizedBox(width: 12)]),
                  Row(
                    children: [
                      Expanded(child: Align(alignment: Alignment.centerLeft, child: toggle)),
                      ...actions,
                    ],
                  ),
                ],
              )
            : Row(children: [close, Expanded(child: count), toggle, ...actions]),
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

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    // The list is checked when the tab opens, so a file deleted since then is caught here.
    if (item.missing || !await ref.read(libraryProvider.notifier).ensureExists(item)) {
      showToast('File not found. It may have been deleted.');
      return;
    }
    if (!context.mounted) return;
    // Video and audio play in the app's own player, other files open in another app.
    await openSavedFile(
      context,
      ref,
      uri: item.uri,
      mime: item.mime,
      title: item.title,
      kind: item.kind,
      thumbnailUrl: item.thumbnailUrl,
    );
  }

  Future<void> _share(WidgetRef ref) async {
    if (item.missing || !await ref.read(libraryProvider.notifier).ensureExists(item)) {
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
    }, undoWindow: LibraryNotifier.undoWindow);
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
      final notifier = ref.read(libraryProvider.notifier);
      notifier.removeRecords([item.id]);
      // Only the list entry goes (the file is already gone), so Undo alone is enough, no question first.
      showUndoToast('Removed from the list', () => notifier.merge([item]), undoWindow: LibraryNotifier.undoWindow);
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
        onTap: selecting ? onToggle : () => _open(context, ref),
        onLongPress: selecting ? null : onToggle,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: Row(
            children: [
              NxThumb(
                width: 68,
                height: 68,
                kind: item.kind,
                radius: 16,
                url: item.thumbnailUrl,
                localUri: item.uri,
                localPath: item.path,
                icon: item.isSubtitle ? Icons.subtitles_rounded : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: (item.missing ? AppText.bodyStrong.copyWith(color: AppColors.muted) : AppText.bodyStrong).copyWith(fontSize: AppText.bodySize),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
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
                  child: NxSelectMark(selected: selected),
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
    // A missing file is not faded (that would also fade its text and the "More" button). It is
    // marked with the warning icon, red words and a red edge instead, and says so aloud.
    return NxRowSemantics(
      button: null,
      selected: selected,
      hint: selecting
          ? null
          : (item.missing ? 'File missing. Use More to remove it from the list' : 'Touch and hold to select'),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: selected
              ? Border.all(color: AppColors.lime, width: 1.5)
              : (item.missing ? Border.all(color: AppColors.error.withAlpha(0x66), width: 1.2) : null),
        ),
        child: card,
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
    return NxRowSemantics(
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Row(
            children: [
              Icon(icon, color: color ?? AppColors.muted),
              const SizedBox(width: 16),
              Expanded(child: Text(label, style: color == null ? AppText.body : AppText.body.copyWith(color: color))),
            ],
          ),
        ),
      ),
    );
  }
}

/// One line above the list: how to select several files. Gone for good once it is dismissed or
/// selection was used.
class _SelectHint extends StatelessWidget {
  const _SelectHint({required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(Icons.touch_app_outlined, size: 18, color: AppColors.muted),
          const SizedBox(width: 8),
          Expanded(child: Text('Touch and hold a file to select several.', style: AppText.metaSmall)),
          IconButton(
            tooltip: 'Dismiss hint',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            icon: Icon(Icons.close_rounded, size: 18, color: AppColors.muted),
            onPressed: onDismiss,
          ),
        ],
      ),
    );
  }
}
