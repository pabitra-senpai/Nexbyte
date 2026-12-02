import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_config.dart';
import '../../core/messenger.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/models/media_models.dart';
import '../../data/platforms/platform_handler.dart';
import '../../data/platforms/platform_registry.dart';
import '../../shared/widgets/widgets.dart';
import '../downloads/downloads_provider.dart';
import '../library/library_provider.dart';
import '../player/open_media.dart';
import '../settings/settings_provider.dart';
import 'more_sites_sheet.dart';

/// Not used any more: the Supported list is a still set of chips now and no longer scrolls on its
/// own. The flag stays so that tests which still set it keep compiling.
bool kSupportedAutoScroll = true;

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> with WidgetsBindingObserver {
  final _controller = TextEditingController();

  LinkResult get _result => resolveLink(_controller.text);

  /// A supported link found on the clipboard, offered above the input field.
  String? _clipLink;

  /// The last clipboard text that was offered or dismissed, so it is not offered again.
  String? _clipSeen;

  Timer? _clipTimer;

  /// Hides the copied-link popup by itself after a while (see [_showClip]).
  Timer? _clipHideTimer;
  static const _clipHideAfter = Duration(seconds: 8);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleClipCheck();
  }

  @override
  void dispose() {
    _clipTimer?.cancel();
    _clipHideTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _scheduleClipCheck();
  }

  /// Android only lets an app read the clipboard once its window has focus, which happens a
  /// moment after the app opens, so the check waits a little.
  void _scheduleClipCheck() {
    _clipTimer?.cancel();
    _clipTimer = Timer(const Duration(milliseconds: 400), _checkClipboard);
  }

  /// Looks at the clipboard when the app opens or comes back. Only a link of a supported
  /// site is offered, and only while the field is empty. The text is kept in memory only.
  Future<void> _checkClipboard() async {
    if (!mounted || !ref.read(settingsProvider).clipboardSuggest) {
      _clipHideTimer?.cancel();
      if (mounted && _clipLink != null) setState(() => _clipLink = null);
      return;
    }
    String? text;
    try {
      text = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    } catch (_) {
      return; // the system did not allow reading it right now
    }
    if (!mounted) return;
    if (text == null || text.isEmpty || text == _clipSeen || _controller.text.trim().isNotEmpty) return;
    // Only the curated sites are suggested; any other web link is still accepted when pasted.
    final r = resolveLink(text);
    if (r.isOk && !(r.handler?.isGeneric ?? false)) _showClip(text);
  }

  /// Floats the copied-link popup up. It hides itself after [_clipHideAfter] unless the person
  /// uses or closes it first; a link that was hidden is not offered again.
  void _showClip(String text) {
    _clipHideTimer?.cancel();
    setState(() => _clipLink = text);
    _clipHideTimer = Timer(_clipHideAfter, () {
      if (mounted) _dismissClip();
    });
  }

  void _dismissClip() {
    _clipHideTimer?.cancel();
    setState(() {
      _clipSeen = _clipLink;
      _clipLink = null;
    });
  }

  void _useClip() {
    final link = _clipLink;
    if (link == null) return;
    _clipHideTimer?.cancel();
    setState(() {
      _clipSeen = link;
      _clipLink = null;
      _controller.text = link;
    });
    _fetch();
  }

  /// Empty field: paste from the clipboard and fetch right away if it is a supported link.
  Future<void> _pasteAndFetch() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (!mounted) return;
    if (text == null || text.isEmpty) {
      showToast('Clipboard is empty');
      return;
    }
    setState(() => _controller.text = text);
    if (_result.isOk) _fetch();
  }

  void _clear() => setState(() => _controller.clear());

  void _fetch() {
    final r = _result;
    if (!r.isOk) return;
    FocusScope.of(context).unfocus();
    context.push('/format', extra: r.uri.toString());
  }

  Future<void> _openRecent(LibraryItem item) async {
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
  Widget build(BuildContext context) {
    // Turning the Clipboard suggestion switch on looks at the clipboard right away (off hides the offer).
    ref.listen<bool>(settingsProvider.select((s) => s.clipboardSuggest), (prev, next) {
      if (prev != next) _scheduleClipCheck();
    });
    final result = _result;
    final hasText = _controller.text.trim().isNotEmpty;
    final soon = result.status == LinkStatus.soon;
    // The line under the field always takes the same space, so nothing below it ever moves:
    // an empty field shows a tip, a valid link names its site, a bad one says what is wrong.
    final hint = hasText ? (result.message ?? _detectedText(result)) : 'Other sites work too. Just paste the link.';
    final calm = !hasText || result.status == LinkStatus.ok || soon;
    final showHintIcon = hasText && result.status != LinkStatus.ok;
    // The copied-link offer floats over the page; it never takes room in the layout.
    final showClip = _clipLink != null && !hasText;
    // A big system font makes the line taller, but always by the same amount, so it still never moves.
    final hintHeight = 20 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.4);

    // Only the count is watched: progress ticks do not change it, so Home is not rebuilt
    // on every percent of a running download (it stays alive behind the other tabs).
    final activeCount = ref.watch(downloadsProvider.select((tasks) => tasks
        .where((t) => t.status == DownloadStatus.downloading || t.status == DownloadStatus.queued)
        .length));
    final recent = ref.watch(libraryProvider).where((i) => !i.missing).take(2).toList();

    // bottom: false = the list runs behind the glass navigation bar; its bottom padding carries
    // the bar's height instead, so the last item can still scroll clear of it.
    final inset = MediaQuery.paddingOf(context);
    return Stack(
      children: [
        SafeArea(
          top: false, // scrolls under the status bar; the glass strip (NxTopGlass) blurs it
          bottom: false,
          child: ListView(
            padding: EdgeInsets.fromLTRB(24, 16 + inset.top, 24, 24 + inset.bottom),
            children: [
              Row(
                children: [
                  const NxBrandMark(size: 32),
                  const SizedBox(width: 10),
                  Expanded(child: Text(AppConfig.appName, style: AppText.appName)),
                  if (activeCount > 0) _ActivePill(count: activeCount, onTap: () => context.go('/downloads')),
                ],
              ),
              const SizedBox(height: 28),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: 'Paste a link.\n', style: AppText.title.copyWith(color: AppColors.muted)),
                  const TextSpan(text: 'Get the file.'),
                ]),
                style: AppText.title,
              ),
              const SizedBox(height: 20),
              Container(
                height: 56,
                padding: const EdgeInsets.fromLTRB(16, 0, 6, 0),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Icon(Icons.link_rounded, size: 20, color: AppColors.muted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Semantics(
                        label: 'Share link',
                        textField: true,
                        child: TextField(
                          controller: _controller,
                          keyboardType: TextInputType.url,
                          textInputAction: TextInputAction.go,
                          style: AppText.body,
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) => _fetch(),
                          decoration: InputDecoration(
                            hintText: 'Paste share link here',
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
                        constraints: const BoxConstraints(minWidth: 40, minHeight: 44),
                        onPressed: _clear,
                        icon: Icon(Icons.close_rounded, color: AppColors.muted, size: 20),
                      ),
                    _GoButton(
                      hasText: hasText,
                      onPressed: hasText ? (result.isOk ? _fetch : null) : _pasteAndFetch,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: hintHeight,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Row(
                    children: [
                      if (showHintIcon) ...[
                        Icon(
                          soon ? Icons.schedule_rounded : Icons.info_outline_rounded,
                          size: 14,
                          color: calm ? AppColors.muted : AppColors.warn,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          hint,
                          style: AppText.metaSmall.copyWith(fontSize: 12, color: calm ? AppColors.muted : AppColors.warn),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Text('SUPPORTED', style: AppText.sectionLabel),
              const SizedBox(height: 12),
              _SupportedChips(handlers: platformRegistry.listed),
              // Recent appears after the first download, below everything else, so nothing
              // above it moves. The step-by-step guide lives on the first-run "Before you start"
              // screen, so Home stays empty until then.
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                // Keep full width and top alignment while the two sections cross-fade.
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topCenter,
                  fit: StackFit.passthrough,
                  children: [...previous, if (current != null) current],
                ),
                child: recent.isEmpty
                    ? const SizedBox(key: ValueKey('empty'), width: double.infinity)
                    : Column(
                        key: const ValueKey('recent'),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(child: Text('RECENT', style: AppText.sectionLabel)),
                              TextButton(
                                onPressed: () => context.go('/library'),
                                style: TextButton.styleFrom(foregroundColor: AppColors.lime, minimumSize: const Size(44, 44)),
                                child: const Text('See all'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          for (final item in recent) _RecentRow(item: item, onTap: () => _openRecent(item)),
                        ],
                      ),
              ),
            ],
          ),
        ),
        // Floats just above the navigation bar (inset.bottom is the bar's height).
        Positioned(
          left: 12,
          right: 12,
          bottom: inset.bottom + 12,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(begin: const Offset(0, 0.25), end: Offset.zero).animate(animation),
                child: child,
              ),
            ),
            child: showClip
                ? _ClipboardPopup(
                    key: ValueKey(_clipLink),
                    link: _clipLink!,
                    onUse: _useClip,
                    onDismiss: _dismissClip,
                  )
                : const SizedBox.shrink(key: ValueKey('no-clip')),
          ),
        ),
      ],
    );
  }
}

/// "YouTube link detected" for a supported site, "Link detected" for any other web link.
String _detectedText(LinkResult r) {
  final h = r.handler;
  final uri = r.uri;
  if (h == null || uri == null || h.isGeneric) return 'Link detected';
  return '${h.platformNameFor(uri)} link detected';
}

/// The round button at the end of the link field: paste (empty field) or fetch (a link is typed).
/// Dimmed while the typed text is not a usable link.
class _GoButton extends StatelessWidget {
  const _GoButton({required this.hasText, required this.onPressed});

  final bool hasText;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final onPressed = this.onPressed;
    return Tooltip(
      message: hasText ? 'Fetch' : 'Paste & fetch',
      child: FilledButton(
        onPressed: onPressed == null
            ? null
            : () {
                HapticFeedback.lightImpact();
                onPressed();
              },
        style: FilledButton.styleFrom(
          fixedSize: const Size(44, 44),
          padding: EdgeInsets.zero,
          shape: const CircleBorder(),
          backgroundColor: AppColors.lime,
          foregroundColor: AppColors.onLime,
          // Like NxButton: a disabled button still reads as a button.
          disabledBackgroundColor: AppColors.limeSoft,
          disabledForegroundColor: AppColors.lime.withAlpha(0x99),
          side: onPressed == null ? BorderSide(color: AppColors.limeBorder) : null,
        ),
        child: Icon(hasText ? Icons.arrow_forward_rounded : Icons.content_paste_rounded, size: 20),
      ),
    );
  }
}

/// "Link copied" offer. It floats above the navigation bar and hides itself after a few seconds;
/// the close button hides it for this link.
class _ClipboardPopup extends StatelessWidget {
  const _ClipboardPopup({super.key, required this.link, required this.onUse, required this.onDismiss});

  final String link;
  final VoidCallback onUse;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.brightness == Brightness.dark;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF141416) : AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: isDark ? const Color(0x52FFFFFF) : AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.field, shape: BoxShape.circle),
              child: Icon(Icons.content_paste_rounded, size: 18, color: AppColors.text),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Link copied', style: AppText.bodyStrong.copyWith(fontSize: 13)),
                  Text(link, style: AppText.metaSmall.copyWith(fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () {
                HapticFeedback.lightImpact();
                onUse();
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.lime,
                foregroundColor: AppColors.onLime,
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: const StadiumBorder(),
                textStyle: AppText.button.copyWith(fontSize: 13),
              ),
              child: const Text('Download'),
            ),
            IconButton(
              tooltip: 'Dismiss',
              constraints: const BoxConstraints(minWidth: 40, minHeight: 44),
              onPressed: onDismiss,
              icon: Icon(Icons.close_rounded, size: 18, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivePill extends StatelessWidget {
  const _ActivePill({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$count active downloads',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.limeSoft,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.limeBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.download_rounded, size: 16, color: AppColors.lime),
              const SizedBox(width: 6),
              Text('$count active', style: AppText.chip.copyWith(color: AppColors.lime)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The supported sites as a still set of chips, ending with the "1,000+ more" chip.
class _SupportedChips extends StatelessWidget {
  const _SupportedChips({required this.handlers});

  final List<PlatformHandler> handlers;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final h in handlers) _SiteChip(handler: h),
        const _MoreSitesChip(),
      ],
    );
  }
}

/// Last chip: opens the searchable list of the other sites yt-dlp can read.
class _MoreSitesChip extends StatelessWidget {
  const _MoreSitesChip();

  @override
  Widget build(BuildContext context) {
    final label = moreSitesCountLabel();
    return Semantics(
      button: true,
      label: '$label more sites',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showMoreSitesSheet(context),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.lime),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_rounded, size: 18, color: AppColors.lime),
              const SizedBox(width: 7),
              Text('$label more', style: AppText.chip.copyWith(color: AppColors.text), maxLines: 1),
            ],
          ),
        ),
      ),
    );
  }
}

class _SiteChip extends StatelessWidget {
  const _SiteChip({required this.handler});

  final PlatformHandler handler;

  @override
  Widget build(BuildContext context) {
    final on = handler.enabled;
    return Container(
      // A site that is ready carries this key (tests look for it).
      key: on ? const ValueKey('site-ready') : null,
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          NxPlatformIcon(
            platformId: handler.id,
            fallbackLabel: handler.displayName,
            size: 18,
            fallbackColor: on ? AppColors.text : AppColors.muted,
          ),
          const SizedBox(width: 7),
          Text(
            handler.displayName,
            style: AppText.chip.copyWith(fontWeight: FontWeight.w500, color: on ? AppColors.text : AppColors.muted),
            maxLines: 1,
          ),
          if (!on) ...[
            const SizedBox(width: 6),
            Text('Soon', style: AppText.metaSmall.copyWith(fontSize: 11, color: AppColors.muted)),
          ],
        ],
      ),
    );
  }
}

class _RecentRow extends StatelessWidget {
  const _RecentRow({required this.item, required this.onTap});

  final LibraryItem item;
  final VoidCallback onTap;

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  static String _when(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    if (diff <= 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return '${d.day} ${_months[d.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            NxThumb(
              width: 44,
              height: 44,
              kind: item.kind,
              url: item.thumbnailUrl,
              localUri: item.uri,
              localPath: item.path,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: AppText.bodyStrong.copyWith(fontSize: 14.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${item.meta} · ${_when(item.createdAt)}',
                    style: AppText.metaSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
