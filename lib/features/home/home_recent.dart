import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/messenger.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text.dart';
import '../../data/models/media_models.dart';
import '../../shared/widgets/widgets.dart';
import '../library/library_provider.dart';
import '../player/open_media.dart';

/// Side padding of the Home page. The blocks of Home add it themselves, so the sideways rows
/// (Recent, sites) can run to the screen edge.
const double kHomeSide = 24;

/// How many saved files the Recent strip on Home shows at most.
const int kHomeRecentMax = 8;

const double _cardWidth = 148;
const double _thumbHeight = 104;

/// The files shown in the Recent strip: newest first, without caption files (they have no
/// picture) and without files the Library already knows are gone.
List<LibraryItem> homeRecentItems(List<LibraryItem> all, {int max = kHomeRecentMax}) {
  final shown = [
    for (final i in all)
      if (!i.isSubtitle && !i.missing) i,
  ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return shown.length > max ? shown.sublist(0, max) : shown;
}

/// "RECENT" on Home: the latest saved files as a row of cards, or a quiet placeholder with the
/// same height while the Library is empty, so nothing on Home moves when the first file arrives.
class HomeRecent extends ConsumerWidget {
  const HomeRecent({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = homeRecentItems(ref.watch(libraryProvider));
    // Room for the title and the details line under a picture; it grows with the system font.
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final height = _thumbHeight + 8 + 36 * textScale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The header keeps one height with or without "See all", so the page never shifts.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kHomeSide),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Text('RECENT', style: AppText.sectionLabel),
                const Spacer(),
                if (items.isNotEmpty)
                  TextButton(
                    onPressed: () {
                      nxHaptic(NxHaptic.selection);
                      context.go('/library');
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.muted,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      textStyle: AppText.metaSmall.copyWith(fontSize: AppText.small, fontWeight: FontWeight.w600),
                    ),
                    child: const Text('See all'),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kHomeSide),
            child: _EmptyRecent(minHeight: height),
          )
        else
          SizedBox(
            height: height,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: kHomeSide),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final item in items)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: _RecentCard(key: ValueKey('recent-${item.id}'), item: item),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _RecentCard extends ConsumerWidget {
  const _RecentCard({super.key, required this.item});

  final LibraryItem item;

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    nxHaptic(NxHaptic.light);
    // Same check as a Library row: a file deleted since the list was made is caught here.
    if (item.missing || !await ref.read(libraryProvider.notifier).ensureExists(item)) {
      showToast('File not found. It may have been deleted.');
      return;
    }
    if (!context.mounted) return;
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return NxRowSemantics(
      button: true,
      label: '${item.title}, ${item.meta}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _open(context, ref),
        child: NxPressable(
          child: SizedBox(
            width: _cardWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                NxThumb(
                  width: _cardWidth,
                  height: _thumbHeight,
                  kind: item.kind,
                  radius: 18,
                  url: item.thumbnailUrl,
                  localUri: item.uri,
                  localPath: item.path,
                ),
                const SizedBox(height: 8),
                Text(
                  item.title,
                  style: AppText.itemTitle.copyWith(fontSize: AppText.compact),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  item.meta,
                  style: AppText.metaSmall.copyWith(fontSize: AppText.small),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown while nothing has been saved yet. It is as tall as the strip of cards.
class _EmptyRecent extends StatelessWidget {
  const _EmptyRecent({required this.minHeight});

  final double minHeight;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.folder_open_rounded, size: 26, color: AppColors.muted),
            const SizedBox(height: 8),
            Text('Saved files appear here', style: AppText.itemTitle.copyWith(fontSize: AppText.base), textAlign: TextAlign.center),
            const SizedBox(height: 2),
            Text(
              'Your recent downloads will show up in this spot.',
              style: AppText.metaSmall.copyWith(fontSize: AppText.small),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
