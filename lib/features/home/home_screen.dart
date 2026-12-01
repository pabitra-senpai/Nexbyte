import 'dart:async';

import 'package:flutter/scheduler.dart';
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

/// Turn the Supported row's auto-scroll off (tests set this to false so pumpAndSettle can finish).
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleClipCheck();
  }

  @override
  void dispose() {
    _clipTimer?.cancel();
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
    if (r.isOk && !(r.handler?.isGeneric ?? false)) {
      setState(() => _clipLink = text);
    }
  }

  void _dismissClip() {
    setState(() {
      _clipSeen = _clipLink;
      _clipLink = null;
    });
  }

  void _useClip() {
    final link = _clipLink;
    if (link == null) return;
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
    final hint = hasText ? result.message : null;
    final soon = result.status == LinkStatus.soon;
    // With an empty field a short tip says that sites without a card work too.
    final tip = !hasText && hint == null;
    final shownHint = hint ?? (tip ? 'Other sites work too. Just paste the link.' : null);
    final calm = soon || tip;

    // Only the count is watched: progress ticks do not change it, so Home is not rebuilt
    // on every percent of a running download (it stays alive behind the other tabs).
    final activeCount = ref.watch(downloadsProvider.select((tasks) => tasks
        .where((t) => t.status == DownloadStatus.downloading || t.status == DownloadStatus.queued)
        .length));
    final recent = ref.watch(libraryProvider).where((i) => !i.missing).take(2).toList();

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
              const NxBrandMark(size: 32),
              const SizedBox(width: 10),
              Expanded(child: Text(AppConfig.appName, style: AppText.appName)),
              if (activeCount > 0) _ActivePill(count: activeCount, onTap: () => context.go('/downloads')),
            ],
          ),
          const SizedBox(height: 28),
          Text.rich(
            TextSpan(children: [
              const TextSpan(text: 'Paste a link.\n'),
              TextSpan(text: 'Get the file.', style: AppText.title.copyWith(color: AppColors.lime)),
            ]),
            style: AppText.title,
          ),
          const SizedBox(height: 20),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: (_clipLink == null || hasText)
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _ClipboardCard(link: _clipLink!, onUse: _useClip, onDismiss: _dismissClip),
                  ),
          ),
          NxCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: EdgeInsets.fromLTRB(14, 0, hasText ? 2 : 14, 0),
                  decoration: BoxDecoration(
                    color: AppColors.field,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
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
                          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                          onPressed: _clear,
                          icon: Icon(Icons.close_rounded, color: AppColors.muted, size: 20),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: NxButton(
                        label: hasText ? 'Fetch' : 'Paste & fetch',
                        onPressed: hasText ? (result.isOk ? _fetch : null) : _pasteAndFetch,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: shownHint == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: calm ? AppColors.surface : AppColors.warnSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: calm ? AppColors.border : AppColors.warnBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            soon ? Icons.schedule_rounded : Icons.info_outline_rounded,
                            size: 18,
                            color: calm ? AppColors.muted : AppColors.warn,
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(shownHint, style: AppText.metaSmall)),
                        ],
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 26),
          Text('SUPPORTED', style: AppText.sectionLabel),
          const SizedBox(height: 12),
          _SupportedRow(handlers: platformRegistry.listed),
          // Recent appears after the first download. The step-by-step guide now lives
          // on the first-run "Before you start" screen, so Home stays empty until then.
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
                      NxCard(
                        child: Column(
                          children: [
                            for (var i = 0; i < recent.length; i++)
                              _RecentRow(
                                item: recent[i],
                                isLast: i == recent.length - 1,
                                onTap: () => _openRecent(recent[i]),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// "You copied a link" card with a one-tap button. The close button hides it for this link.
class _ClipboardCard extends StatelessWidget {
  const _ClipboardCard({required this.link, required this.onUse, required this.onDismiss});

  final String link;
  final VoidCallback onUse;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
      decoration: BoxDecoration(
        color: AppColors.limeSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.limeBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.content_paste_rounded, size: 18, color: AppColors.lime),
              const SizedBox(width: 8),
              Expanded(child: Text('Link copied', style: AppText.bodyStrong.copyWith(color: AppColors.lime))),
              IconButton(
                tooltip: 'Dismiss',
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                onPressed: onDismiss,
                icon: Icon(Icons.close_rounded, size: 20, color: AppColors.muted),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Text(link, style: AppText.metaSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: NxButton(label: 'Paste & Download', onPressed: onUse),
          ),
        ],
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

/// One horizontal row of site cards. It drifts left on its own, loops forever,
/// pauses while touched or swiped, and resumes shortly after.
class _SupportedRow extends StatefulWidget {
  const _SupportedRow({required this.handlers});

  final List<PlatformHandler> handlers;

  @override
  State<_SupportedRow> createState() => _SupportedRowState();
}

class _SupportedRowState extends State<_SupportedRow> with SingleTickerProviderStateMixin {
  static const double _gap = 10;
  static const double _speed = 26; // logical px per second
  static const int _cycles = 1000;
  static const Duration _resumeDelay = Duration(milliseconds: 1500);

  ScrollController? _scroll;
  double _extent = 0;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  Timer? _resume;
  bool _down = false;
  bool _dragging = false;
  bool _paused = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    if (kSupportedAutoScroll) _ticker.start();
  }

  @override
  void dispose() {
    _resume?.cancel();
    _ticker.dispose();
    _scroll?.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    final c = _scroll;
    if (_paused || c == null || !c.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    c.jumpTo(c.offset + _speed * dt);
  }

  void _hold() {
    _resume?.cancel();
    _paused = true;
  }

  void _release() {
    _resume?.cancel();
    _resume = Timer(_resumeDelay, () {
      if (!_down && !_dragging) _paused = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.handlers;
    if (items.isEmpty) return const SizedBox.shrink();
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.4);

    return LayoutBuilder(
      builder: (context, c) {
        // Whole pixels only: a fractional itemExtent times a huge itemCount trips
        // Flutter's debug check (scroll extent must be an exact multiple).
        final extent = ((c.maxWidth - 2 * _gap) / 3 + _gap).floorToDouble();
        if (_scroll == null || _extent != extent) {
          final old = _scroll;
          if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
          _extent = extent;
          // Start on a whole cycle so YouTube is the first card.
          _scroll = ScrollController(initialScrollOffset: extent * (items.length + 1) * (_cycles ~/ 2));
        }
        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => const LinearGradient(
            colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
            stops: [0, 0.03, 0.97, 1],
          ).createShader(r),
          child: Listener(
            onPointerDown: (_) {
              _down = true;
              _hold();
            },
            onPointerUp: (_) {
              _down = false;
              if (!_dragging) _release();
            },
            onPointerCancel: (_) {
              _down = false;
              if (!_dragging) _release();
            },
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n is ScrollStartNotification && n.dragDetails != null) {
                  _dragging = true;
                  _hold();
                } else if (n is ScrollEndNotification && _dragging) {
                  _dragging = false;
                  _release();
                }
                return false;
              },
              child: SizedBox(
                height: 120 * scale,
                child: ListView.builder(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  itemExtent: extent,
                  itemCount: (items.length + 1) * _cycles, // the sites, then the "more sites" card
                  itemBuilder: (context, i) {
                    final k = i % (items.length + 1);
                    return Padding(
                      padding: const EdgeInsets.only(right: _gap),
                      child: k == items.length ? const _MoreSitesCard() : _SiteCard(handler: items[k]),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Last card of every round: opens the searchable list of the other sites yt-dlp can read.
class _MoreSitesCard extends StatelessWidget {
  const _MoreSitesCard();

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
        child: NxCard(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.limeSoft, borderRadius: BorderRadius.circular(10)),
                child: Icon(Icons.add_rounded, size: 22, color: AppColors.lime),
              ),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(label, style: AppText.bodyStrong.copyWith(fontSize: 14), maxLines: 1),
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'more sites',
                  style: AppText.metaSmall.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted),
                  maxLines: 1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SiteCard extends StatelessWidget {
  const _SiteCard({required this.handler});

  final PlatformHandler handler;

  @override
  Widget build(BuildContext context) {
    final on = handler.enabled;
    final card = NxCard(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? AppColors.limeSoft : AppColors.bg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Opacity(
              opacity: on ? 1.0 : 0.85,
              child: NxPlatformIcon(
                platformId: handler.id,
                fallbackLabel: handler.displayName,
                size: 28,
                fallbackColor: on ? AppColors.lime : AppColors.muted,
              ),
            ),
          ),
          const SizedBox(height: 10),
          // The whole name always shows: a long one shrinks a little instead of ending in "…".
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              handler.displayName,
              style: AppText.bodyStrong.copyWith(fontSize: 14),
              maxLines: 1,
            ),
          ),
          const SizedBox(height: 6),
          if (on)
            // A small lime dot says "ready" without repeating a word on every card.
            Semantics(
              label: 'Ready',
              excludeSemantics: true,
              child: Container(
                key: const ValueKey('site-ready'),
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: AppColors.lime, shape: BoxShape.circle),
              ),
            )
          else
            Text(
              'Soon',
              style: AppText.metaSmall.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted),
            ),
        ],
      ),
    );
    return card;
  }
}

class _RecentRow extends StatelessWidget {
  const _RecentRow({required this.item, required this.isLast, required this.onTap});

  final LibraryItem item;
  final bool isLast;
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
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          border: isLast ? null : Border(bottom: BorderSide(color: AppColors.border)),
        ),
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
