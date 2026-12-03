import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/supported_sites.dart';
import '../../shared/widgets/widgets.dart';

/// The size of the list in whole hundreds, for the card on Home: "1,000+".
String moreSitesCountLabel() {
  final n = (kMoreSites.length ~/ 100) * 100;
  if (n < 1000) return '$n+';
  return '${n ~/ 1000},${(n % 1000).toString().padLeft(3, '0')}+';
}

/// Bottom sheet with every other site yt-dlp can read, and a search box.
/// Completes with true when the person tapped "Paste a link" (shown when the search finds
/// nothing), so the caller can paste from the clipboard; otherwise with null.
Future<bool?> showMoreSitesSheet(BuildContext context) {
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: AppColors.scrim,
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (ctx, _, __) => const _MoreSitesSheet(),
    transitionBuilder: (ctx, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero).animate(curved),
        child: child,
      );
    },
  );
}

class _MoreSitesSheet extends StatefulWidget {
  const _MoreSitesSheet();

  @override
  State<_MoreSitesSheet> createState() => _MoreSitesSheetState();
}

class _MoreSitesSheetState extends State<_MoreSitesSheet> {
  final _controller = TextEditingController();
  String _query = '';

  /// How far the sheet has been pulled down with a finger on its top part (handle and title).
  double _drag = 0;
  bool _dragging = false;

  /// Pulled down further than this, or flicked down, closes the sheet. Otherwise it springs back.
  static const _closeDistance = 120.0;
  static const _closeVelocity = 700.0;

  void _dragStart(DragStartDetails _) => FocusScope.of(context).unfocus();

  void _dragUpdate(DragUpdateDetails d) {
    setState(() {
      _dragging = true;
      _drag = math.max(0, _drag + d.delta.dy);
    });
  }

  void _dragEnd(DragEndDetails d) {
    if ((d.primaryVelocity ?? 0) > _closeVelocity || _drag > _closeDistance) {
      Navigator.of(context).maybePop(); // _dragging stays true, so it does not spring back while closing
      return;
    }
    setState(() {
      _dragging = false;
      _drag = 0;
    });
  }

  void _dragCancel() {
    if (_drag == 0) return;
    setState(() {
      _dragging = false;
      _drag = 0;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<String> get _results {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return kMoreSites;
    return [for (final s in kMoreSites) if (s.toLowerCase().contains(q)) s];
  }

  void _clear() => setState(() {
        _controller.clear();
        _query = '';
      });

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final inset = media.viewInsets.bottom;
    // Never taller than the room that is left above the keyboard (no minimum: on a short landscape
    // screen a fixed minimum would push the sheet off the screen).
    final room = media.size.height - inset - media.padding.top - 24;
    final height = math.max(0.0, math.min(media.size.height * 0.78, room));
    // Very little room: the explanation and the count are left out so the search box and list fit.
    final compact = height < 320;
    final results = _results;
    final hasText = _query.isNotEmpty;

    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.only(bottom: inset),
        child: AnimatedContainer(
          duration: _dragging ? Duration.zero : const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          transform: Matrix4.translationValues(0, _drag, 0),
          child: SizedBox(
          width: math.min(media.size.width, 560.0),
          height: height,
          child: Material(
            color: AppColors.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              side: BorderSide(color: AppColors.border),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // The top part (handle, title, note) can be pulled down to close the sheet.
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onVerticalDragStart: _dragStart,
                    onVerticalDragUpdate: _dragUpdate,
                    onVerticalDragEnd: _dragEnd,
                    onVerticalDragCancel: _dragCancel,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Container(
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text('More sites', style: AppText.title.copyWith(fontSize: 19, letterSpacing: -0.2)),
                          if (!compact) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Sites yt-dlp supports. A site can still fail if it needs a login or changes.',
                              style: AppText.metaSmall,
                            ),
                          ],
                          SizedBox(height: compact ? 10 : 14),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: EdgeInsets.fromLTRB(14, 0, hasText ? 2 : 14, 0),
                    decoration: BoxDecoration(
                      color: AppColors.field,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.search_rounded, color: AppColors.muted, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Semantics(
                            label: 'Search sites',
                            textField: true,
                            child: TextField(
                              controller: _controller,
                              style: AppText.body,
                              onChanged: (v) => setState(() => _query = v),
                              decoration: InputDecoration(
                                hintText: 'Search sites',
                                hintStyle: AppText.meta,
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                            ),
                          ),
                        ),
                        if (hasText)
                          IconButton(
                            tooltip: 'Clear',
                            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                            onPressed: _clear,
                            icon: Icon(Icons.close_rounded, color: AppColors.muted, size: 20),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (!compact) ...[
                    // Hidden (not removed) when nothing matches, so the list below does not jump.
                    Visibility(
                      visible: results.isNotEmpty,
                      maintainSize: true,
                      maintainAnimation: true,
                      maintainState: true,
                      child: Text(
                        hasText ? 'Showing ${results.length} of ${kMoreSites.length}' : '${kMoreSites.length} sites',
                        style: AppText.metaSmall.copyWith(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(height: 2),
                  ],
                  Expanded(
                    child: results.isEmpty
                        ? SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'No match here. Paste the link anyway and Nexbyte will try it.',
                                  style: AppText.meta,
                                ),
                                const SizedBox(height: 14),
                                // Closes the sheet; Home then pastes from the clipboard.
                                NxButton(
                                  label: 'Paste a link',
                                  expand: false,
                                  onPressed: () => Navigator.of(context).pop(true),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: EdgeInsets.only(bottom: 18 + media.padding.bottom),
                            itemExtent: 52,
                            itemCount: results.length,
                            itemBuilder: (context, i) => _SiteRow(name: results[i]),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
        ),
      ),
    );
  }
}

class _SiteRow extends StatelessWidget {
  const _SiteRow({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    // A row only names a site (it does nothing when tapped), so a screen reader gets one clear label.
    return Semantics(
      label: '$name, supported site',
      excludeSemantics: true,
      child: Container(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.limeSoft, borderRadius: BorderRadius.circular(8)),
              child: Icon(Icons.public_rounded, size: 17, color: AppColors.lime),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(name, style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
    );
  }
}
