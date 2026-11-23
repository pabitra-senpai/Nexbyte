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
import '../../data/engine/engine_channel.dart';
import '../../data/models/media_models.dart';
import '../../data/platforms/platform_handler.dart';
import '../../data/platforms/platform_registry.dart';
import '../../shared/widgets/widgets.dart';
import '../downloads/downloads_provider.dart';
import '../library/library_provider.dart';

/// Turn the Supported row's auto-scroll off (tests set this to false so pumpAndSettle can finish).
bool kSupportedAutoScroll = true;

/// Soft lime tint used for "ready / active" accents (12% and 20% lime).
const _limeTint = Color(0x1FC6FF3D);
const _limeTintBorder = Color(0x33C6FF3D);

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _controller = TextEditingController();

  LinkResult get _result => resolveLink(_controller.text);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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
    try {
      await ref.read(engineProvider).openFile(item.uri, item.mime);
    } catch (_) {
      showToast('No app can open this file');
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final hasText = _controller.text.trim().isNotEmpty;
    final hint = hasText ? result.message : null;
    final soon = result.status == LinkStatus.soon;

    final activeCount = ref
        .watch(downloadsProvider)
        .where((t) => t.status == DownloadStatus.downloading || t.status == DownloadStatus.queued)
        .length;
    final recent = ref.watch(libraryProvider).where((i) => !i.missing).take(2).toList();

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        children: [
          Row(
            children: [
              const NxBrandMark(size: 32),
              const SizedBox(width: 10),
              const Expanded(child: Text(AppConfig.appName, style: AppText.appName)),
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
          NxCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: EdgeInsets.fromLTRB(14, 0, hasText ? 2 : 14, 0),
                  decoration: BoxDecoration(
                    color: AppColors.bg,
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
                            decoration: const InputDecoration(
                              hintText: 'Paste share link here',
                              hintStyle: AppText.meta,
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                      ),
                      if (hasText)
                        IconButton(
                          tooltip: 'Clear',
                          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                          onPressed: _clear,
                          icon: const Icon(Icons.close_rounded, color: AppColors.muted, size: 20),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                NxButton(
                  label: hasText ? 'Fetch' : 'Paste & fetch',
                  onPressed: hasText ? (result.isOk ? _fetch : null) : _pasteAndFetch,
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: hint == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: soon ? AppColors.surface : const Color(0x14FFC45A),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: soon ? AppColors.border : const Color(0x33FFC45A)),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            soon ? Icons.schedule_rounded : Icons.info_outline_rounded,
                            size: 18,
                            color: soon ? AppColors.muted : const Color(0xFFFFC45A),
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(hint, style: AppText.metaSmall)),
                        ],
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 26),
          const Text('SUPPORTED', style: AppText.sectionLabel),
          const SizedBox(height: 12),
          _SupportedRow(handlers: platformRegistry.handlers),
          // Until there is something in Recent, show a short guide instead.
          // The first download replaces it with Recent.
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
                ? const _HowItWorks(key: ValueKey('how-it-works'))
                : Column(
                    key: const ValueKey('recent'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Expanded(child: Text('RECENT', style: AppText.sectionLabel)),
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

/// Short guide shown on Home while Recent is empty.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks({super.key});

  static const _steps = [
    (Icons.content_paste_rounded, 'Copy a link', 'Or share it to Nexbyte from YouTube or Instagram.'),
    (Icons.tune_rounded, 'Pick a format', 'Video, audio or image, in the quality you want.'),
    (Icons.download_rounded, 'Follow the download', 'Progress and pause live in the Downloads tab.'),
    (Icons.play_circle_outline_rounded, 'Open it from Library', 'Every finished file is saved there.'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 22),
        const Text('HOW IT WORKS', style: AppText.sectionLabel),
        const SizedBox(height: 12),
        NxCard(
          child: Column(
            children: [
              for (var i = 0; i < _steps.length; i++)
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(
                    border: i == _steps.length - 1 ? null : const Border(bottom: BorderSide(color: AppColors.border)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(color: _limeTint, borderRadius: BorderRadius.circular(10)),
                        child: Icon(_steps[i].$1, size: 20, color: AppColors.lime),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_steps[i].$2, style: AppText.bodyStrong.copyWith(fontSize: 14.5)),
                            const SizedBox(height: 2),
                            Text(_steps[i].$3, style: AppText.metaSmall),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Tip: YouTube playlists and channels work too. Choose Video or Audio once and pick the videos you want.',
            style: AppText.metaSmall,
          ),
        ),
      ],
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
            color: _limeTint,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _limeTintBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.download_rounded, size: 16, color: AppColors.lime),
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
          _scroll = ScrollController(initialScrollOffset: extent * items.length * (_cycles ~/ 2));
        }
        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => const LinearGradient(
            colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
            stops: [0, 0.05, 0.95, 1],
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
                  itemCount: items.length * _cycles,
                  itemBuilder: (context, i) => Padding(
                    padding: const EdgeInsets.only(right: _gap),
                    child: _SiteCard(handler: items[i % items.length]),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SiteCard extends StatelessWidget {
  const _SiteCard({required this.handler});

  final PlatformHandler handler;

  @override
  Widget build(BuildContext context) {
    final on = handler.enabled;
    return NxCard(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? _limeTint : AppColors.bg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Opacity(
              opacity: on ? 1.0 : 0.55,
              child: NxPlatformIcon(
                platformId: handler.id,
                fallbackLabel: handler.displayName,
                size: 20,
                fallbackColor: on ? AppColors.lime : AppColors.muted,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            handler.displayName,
            style: AppText.bodyStrong.copyWith(fontSize: 14),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            on ? 'Ready' : 'Soon',
            style: AppText.metaSmall.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: on ? AppColors.lime : AppColors.muted,
            ),
          ),
        ],
      ),
    );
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
          border: isLast ? null : const Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            NxThumb(width: 44, height: 44, kind: item.kind, url: item.thumbnailUrl),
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
