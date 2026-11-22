import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/platforms/platform_registry.dart';
import '../../shared/widgets/widgets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _controller = TextEditingController();
  String? _clip; // supported link found in the clipboard
  String? _dismissed;

  LinkResult get _result => resolveLink(_controller.text);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkClipboard();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkClipboard();
  }

  Future<void> _checkClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (!mounted || text == null || text.isEmpty) return;
    if (text == _dismissed || text == _controller.text.trim()) return;
    if (resolveLink(text).isOk) setState(() => _clip = text);
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) return;
    setState(() {
      _controller.text = text;
      _clip = null;
    });
  }

  void _clear() {
    setState(() => _controller.clear());
  }

  void _fetch() {
    final r = _result;
    if (!r.isOk) return;
    FocusScope.of(context).unfocus();
    context.push('/format', extra: r.uri.toString());
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final hasText = _controller.text.trim().isNotEmpty;
    final hint = hasText ? result.message : null;
    final soon = result.status == LinkStatus.soon;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        children: [
          const Row(
            children: [
              NxBrandMark(),
              SizedBox(width: 10),
              Text(AppConfig.appName, style: AppText.appName),
            ],
          ),
          const SizedBox(height: 40),
          Text.rich(
            TextSpan(children: [
              const TextSpan(text: 'Paste a link.\n'),
              TextSpan(text: 'Get the file.', style: AppText.headline.copyWith(color: AppColors.lime)),
            ]),
            style: AppText.headline,
          ),
          const SizedBox(height: 12),
          const Text(
            'Videos, audio, images and thumbnails from a share link, saved to your phone.',
            style: AppText.meta,
          ),
          const SizedBox(height: 32),
          if (_clip != null) ...[
            NxCard(
              padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Link found in clipboard', style: AppText.bodyStrong),
                        const SizedBox(height: 2),
                        Text(_clip!, style: AppText.metaSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _controller.text = _clip!;
                      _clip = null;
                    }),
                    style: TextButton.styleFrom(minimumSize: const Size(44, 44), foregroundColor: AppColors.lime),
                    child: const Text('Use it'),
                  ),
                  IconButton(
                    tooltip: 'Dismiss',
                    onPressed: () => setState(() {
                      _dismissed = _clip;
                      _clip = null;
                    }),
                    icon: const Icon(Icons.close_rounded, color: AppColors.muted, size: 20),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          NxCard(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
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
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: hasText ? _clear : _paste,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    foregroundColor: hasText ? AppColors.muted : AppColors.lime,
                    backgroundColor: AppColors.bg,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    textStyle: AppText.chip.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: hasText
                        ? const Row(
                            key: ValueKey('clear'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.close_rounded, size: 18),
                              SizedBox(width: 4),
                              Text('Clear'),
                            ],
                          )
                        : const Text('Paste', key: ValueKey('paste')),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          NxButton(label: 'Fetch', onPressed: result.isOk ? _fetch : null),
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
          const SizedBox(height: 32),
          const Text('SUPPORTED', style: AppText.sectionLabel),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final h in platformRegistry.handlers)
                NxChip(
                  label: h.enabled ? h.displayName : '${h.displayName} · Soon',
                  active: h.enabled,
                  muted: !h.enabled,
                ),
            ],
          ),
          const SizedBox(height: 28),
          const NxCard(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tip', style: AppText.bodyStrong),
                SizedBox(height: 4),
                Text(
                  'In any app, tap Share, then choose Nexbyte. The link opens here automatically.',
                  style: AppText.meta,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
