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

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  String _query = '';
  MediaKind? _filter; // null = All

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(libraryProvider.notifier).refreshExistence());
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(libraryProvider);
    final items = all
        .where((i) => _filter == null || i.kind == _filter)
        .where((i) => i.title.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return ScreenScaffold(
      title: 'Library',
      children: [
        NxCard(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              const Icon(Icons.search_rounded, color: AppColors.muted),
              const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  label: 'Search saved files',
                  textField: true,
                  child: TextField(
                    style: AppText.body,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: const InputDecoration(
                      hintText: 'Search saved files',
                      hintStyle: AppText.meta,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 14),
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
          ],
        ),
        const SizedBox(height: 8),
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
              child: _LibraryRow(item: items[i]),
            ),
          ),
      ],
    );
  }
}

class _LibraryRow extends ConsumerWidget {
  const _LibraryRow({required this.item});

  final LibraryItem item;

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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meta = item.missing
        ? 'File missing'
        : (item.sizeBytes != null ? '${item.meta} · ${formatBytes(item.sizeBytes!)}' : item.meta);
    return NxCard(
      child: InkWell(
        onTap: () => _open(ref),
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
                    Text(meta, style: AppText.metaSmall.copyWith(color: item.missing ? AppColors.error : AppColors.muted)),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'More',
                color: AppColors.surface,
                icon: const Icon(Icons.more_vert_rounded, color: AppColors.muted),
                onSelected: (v) {
                  if (v == 'share') _share(ref);
                  if (v == 'delete') ref.read(libraryProvider.notifier).delete(item);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'share', child: Text('Share')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
