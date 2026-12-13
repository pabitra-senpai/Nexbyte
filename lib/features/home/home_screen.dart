import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_config.dart';
import '../../core/messenger.dart';
import '../../core/motion.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text.dart';
import '../../data/models/media_models.dart';
import '../../data/platforms/platform_handler.dart';
import '../../data/platforms/platform_registry.dart';
import '../../shared/widgets/widgets.dart';
import '../downloads/downloads_provider.dart';
import '../settings/settings_provider.dart';
import 'home_prefill.dart';
import 'home_recent.dart';
import 'more_sites_sheet.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final _controller = TextEditingController();

  /// A short side-to-side shake of the link field when "Go" is pressed on a link that cannot be used.
  late final AnimationController _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));

  LinkResult get _result => resolveLink(_controller.text);

  /// A supported link found on the clipboard, offered above the input field. It stays until the
  /// person uses it, closes it, or starts typing; a link that was closed is not offered again.
  String? _clipLink;

  /// The last clipboard text that was offered, used or dismissed, so it is not offered again.
  String? _clipSeen;

  Timer? _clipTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    homePrefill.addListener(_takePrefill);
    // A link that was shared into the app before Home was built is waiting in [homePrefill].
    WidgetsBinding.instance.addPostFrameCallback((_) => _takePrefill());
    _scheduleClipCheck();
  }

  @override
  void dispose() {
    _clipTimer?.cancel();
    homePrefill.removeListener(_takePrefill);
    WidgetsBinding.instance.removeObserver(this);
    _shake.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _scheduleClipCheck();
  }

  /// Puts text that was shared into the app (but is not a usable link) in the field, so it can be
  /// fixed or checked. See share_intake.dart.
  void _takePrefill() {
    final text = homePrefill.value;
    if (text == null || !mounted) return;
    homePrefill.value = null;
    setState(() {
      _clipLink = null;
      _controller.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
    });
  }

  /// Android only lets an app read the clipboard once its window has focus, which happens a
  /// moment after the app opens, so the check waits a little.
  void _scheduleClipCheck() {
    _clipTimer?.cancel();
    _clipTimer = Timer(const Duration(milliseconds: 400), _checkClipboard);
  }

  /// Reads the clipboard. [failed] means the system did not allow it right now (as opposed to an
  /// empty clipboard). Both clipboard paths on this screen go through here.
  Future<({String? text, bool failed})> _readClipboard() async {
    try {
      final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
      return (text: text, failed: false);
    } catch (_) {
      return (text: null, failed: true);
    }
  }

  /// Looks at the clipboard when the app opens or comes back. Only a link of a supported
  /// site is offered, and only while the field is empty. The text is kept in memory only.
  Future<void> _checkClipboard() async {
    if (!mounted || !ref.read(settingsProvider).clipboardSuggest) {
      if (mounted && _clipLink != null) setState(() => _clipLink = null);
      return;
    }
    final read = await _readClipboard();
    if (!mounted || read.failed) return; // nothing to say: the person did not ask for this
    final text = read.text;
    if (text == null || text.isEmpty || text == _clipSeen || _controller.text.trim().isNotEmpty) return;
    // Only the curated sites are suggested; any other web link is still accepted when pasted.
    final r = resolveLink(text);
    if (r.isOk && !(r.handler?.isGeneric ?? false)) setState(() => _clipLink = text);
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

  /// "Don't show again" on the copied-link offer: turns the Settings switch off and says where it is.
  void _stopClipSuggestions() {
    ref.read(settingsProvider.notifier).setClipboardSuggest(false);
    _dismissClip();
    showToast('Copied-link offers are off. You can turn them on in Settings.');
  }

  /// Empty field: paste from the clipboard and fetch right away if it is a supported link.
  Future<void> _pasteAndFetch() async {
    final read = await _readClipboard();
    if (!mounted) return;
    if (read.failed) {
      showToast("Couldn't read the clipboard. Paste the link into the field instead.");
      return;
    }
    final text = read.text;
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
    if (!r.isOk) {
      // The hint line under the field already says what is wrong; this adds a quick shake and a
      // tick so the refusal is felt too (nothing important is shown by the shake alone).
      if (_controller.text.trim().isNotEmpty) {
        nxHaptic(NxHaptic.error);
        if (!MediaQuery.disableAnimationsOf(context)) _shake.forward(from: 0);
      }
      return;
    }
    FocusScope.of(context).unfocus();
    // The link is on its way to the Format screen, so the field is empty when the person comes
    // back. It is marked as seen so the same link is not offered again as a "copied link".
    _clipSeen = _controller.text.trim();
    context.push('/format', extra: r.uri.toString());
    setState(() => _controller.clear());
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
    // The line under the field always takes at least the same space, so nothing below it moves
    // for a short text: an empty field shows a tip, a valid link names its site, a bad one says what is wrong.
    final hint = hasText ? (result.message ?? _detectedText(result)) : 'Other sites work too. Just paste the link.';
    final calm = !hasText || result.status == LinkStatus.ok || soon;
    final showHintIcon = hasText && result.status != LinkStatus.ok;
    // The copied-link offer floats over the page; it never takes room in the layout.
    final showClip = _clipLink != null && !hasText;
    // The line keeps room for one line of the (scaled) system font, and grows to two when the text needs it.
    final hintMinHeight = 20 * MediaQuery.textScalerOf(context).scale(1);

    // Only the count is watched: progress ticks do not change it, so Home is not rebuilt
    // on every percent of a running download (it stays alive behind the other tabs).
    final activeCount = ref.watch(downloadsProvider.select((tasks) => tasks
        .where((t) => t.status == DownloadStatus.downloading || t.status == DownloadStatus.queued)
        .length));

    // bottom: false = the list runs behind the glass navigation bar; its bottom padding carries
    // the bar's height instead, so the last item can still scroll clear of it.
    final inset = MediaQuery.paddingOf(context);
    return Stack(
      children: [
        SafeArea(
          top: false, // scrolls under the status bar; the glass strip (NxTopGlass) blurs it
          bottom: false,
          child: ListView(
            // No side padding here: the sideways rows (Recent, sites) run to the screen edge, so each
            // block below adds the 24 itself.
            padding: EdgeInsets.fromLTRB(0, 16 + inset.top, 0, 24 + inset.bottom),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: kHomeSide),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                      TextSpan(text: 'Paste a link.\n', style: AppText.largeTitle.copyWith(color: AppColors.muted)),
                      const TextSpan(text: 'Get the file.'),
                    ]),
                    style: AppText.largeTitle,
                  ),
                  const SizedBox(height: 20),
                  // Card: a small label above the field, all inside one rounded card.
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(color: AppColors.border, width: 0.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(left: 6, bottom: 10),
                          // The field below already announces itself as "Share link".
                          child: ExcludeSemantics(child: Text('SHARE LINK', style: AppText.sectionLabel)),
                        ),
                        AnimatedBuilder(
                          animation: _shake,
                          builder: (context, child) => Transform.translate(
                            offset: Offset(math.sin(_shake.value * math.pi * 4) * 8 * (1 - _shake.value), 0),
                            child: child,
                          ),
                          child: Container(
                          constraints: const BoxConstraints(minHeight: 56),
                          padding: const EdgeInsets.fromLTRB(16, 0, 6, 0),
                          decoration: BoxDecoration(
                            color: AppColors.field,
                            borderRadius: BorderRadius.circular(AppRadius.sheet),
                            border: Border.all(color: AppColors.border, width: 0.5),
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
                                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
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
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: hintMinHeight),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (showHintIcon) ...[
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Icon(
                                soon ? Icons.schedule_rounded : Icons.info_outline_rounded,
                                size: 14,
                                color: calm ? AppColors.muted : AppColors.warn,
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Text(
                              hint,
                              style: AppText.metaSmall.copyWith(fontSize: AppText.small, color: calm ? AppColors.muted : AppColors.warn),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const HomeRecent(),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: kHomeSide),
                child: Text('SUPPORTED', style: AppText.sectionLabel),
              ),
              const SizedBox(height: 12),
              _SupportedChips(handlers: platformRegistry.listed, onPasteLink: _pasteAndFetch),
            ],
          ),
        ),
        // Floats just above the navigation bar (inset.bottom is the bar's height).
        Positioned(
          left: 12,
          right: 12,
          bottom: inset.bottom + 12,
          child: AnimatedSwitcher(
            duration: nxMotion(context, 220),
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
                    onNever: _stopClipSuggestions,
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
                nxHaptic(NxHaptic.light);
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

/// "Link copied" offer. It floats above the navigation bar and stays until the person uses it or
/// closes it; the close button hides it for this link and "Don't show again" turns the offer off.
class _ClipboardPopup extends StatelessWidget {
  const _ClipboardPopup({
    super.key,
    required this.link,
    required this.onUse,
    required this.onDismiss,
    required this.onNever,
  });

  final String link;
  final VoidCallback onUse;
  final VoidCallback onDismiss;
  final VoidCallback onNever;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.brightness == Brightness.dark;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 4),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF141416) : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: isDark ? const Color(0x52FFFFFF) : AppColors.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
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
                  // One label with the whole link, so a screen reader reads it all (the text is cut short on screen).
                  child: Semantics(
                    label: 'Link copied. $link',
                    excludeSemantics: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Link copied', style: AppText.bodyStrong.copyWith(fontSize: AppText.compact)),
                        Text(link, style: AppText.metaSmall.copyWith(fontSize: AppText.small), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // "Continue", not "Download": this opens the Format screen; nothing is downloaded yet.
                FilledButton(
                  onPressed: () {
                    nxHaptic(NxHaptic.light);
                    onUse();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.lime,
                    foregroundColor: AppColors.onLime,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: const StadiumBorder(),
                    textStyle: AppText.button.copyWith(fontSize: AppText.compact),
                  ),
                  child: const Text('Continue'),
                ),
                IconButton(
                  tooltip: 'Dismiss',
                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                  onPressed: onDismiss,
                  icon: Icon(Icons.close_rounded, size: 18, color: AppColors.muted),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: TextButton(
                  onPressed: onNever,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.muted,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    textStyle: AppText.metaSmall.copyWith(fontSize: AppText.small, fontWeight: FontWeight.w600),
                  ),
                  child: const Text("Don't show again"),
                ),
              ),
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
    return NxRowSemantics(
      button: true,
      label: '$count active downloads',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        // 44 px touch area around a 30 px pill with a small green "running" dot.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            widthFactor: 1,
            child: Container(
              constraints: const BoxConstraints(minHeight: 30),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.limeSoft,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  Text('$count active', style: AppText.chip.copyWith(fontSize: AppText.small, color: AppColors.text)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The supported sites as one sideways row of chips, with the "1,000+ more" chip under it.
class _SupportedChips extends StatelessWidget {
  const _SupportedChips({required this.handlers, required this.onPasteLink});

  final List<PlatformHandler> handlers;

  /// The "Paste a link" button of the More sites sheet asks Home to paste from the clipboard.
  final VoidCallback onPasteLink;

  @override
  Widget build(BuildContext context) {
    // Every chip sits in a 44 high touch area (_ChipArea). The sites scroll sideways in one row
    // that runs to the screen edge; the "more" chip stays under it, always in reach.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // No fixed height: the row grows with the text size.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: kHomeSide),
          child: Row(
            children: [
              for (var i = 0; i < handlers.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                _SiteChip(handler: handlers[i]),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kHomeSide),
          child: _MoreSitesChip(onPasteLink: onPasteLink),
        ),
      ],
    );
  }
}

/// Gives a chip a touch area at least 44 high without changing how the chip looks. With [onTap]
/// it also shrinks a little while pressed.
class _ChipArea extends StatelessWidget {
  const _ChipArea({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final area = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Center(widthFactor: 1, child: child),
    );
    if (onTap == null) return area;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: NxPressable(child: area),
    );
  }
}

/// Last chip: opens the searchable list of the other sites yt-dlp can read.
class _MoreSitesChip extends StatelessWidget {
  const _MoreSitesChip({required this.onPasteLink});

  final VoidCallback onPasteLink;

  @override
  Widget build(BuildContext context) {
    final label = moreSitesCountLabel();
    return NxRowSemantics(
      button: true,
      label: '$label more sites',
      excludeSemantics: true,
      child: _ChipArea(
        onTap: () async {
          nxHaptic(NxHaptic.selection);
          final paste = await showMoreSitesSheet(context);
          if (paste == true) onPasteLink();
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.pill),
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
    final chip = Container(
      // A site that is ready carries this key (tests look for it).
      key: on ? const ValueKey('site-ready') : null,
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.border, width: 0.5),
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
            Text('Soon', style: AppText.metaSmall.copyWith(fontSize: AppText.caption, color: AppColors.muted)),
          ],
        ],
      ),
    );
    if (on) return _ChipArea(child: chip);
    // A site that is not ready yet: tapping it says so, and a screen reader hears the same.
    final name = handler.displayName;
    return NxRowSemantics(
      button: true,
      label: '$name, coming soon',
      excludeSemantics: true,
      child: _ChipArea(onTap: () => showToast('$name support is coming soon'), child: chip),
    );
  }
}
