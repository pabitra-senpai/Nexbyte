import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/formatters.dart';
import '../../data/engine/engine_errors.dart';
import '../../data/models/media_models.dart';
import '../../data/platforms/platform_registry.dart';
import '../../shared/widgets/widgets.dart';
import '../downloads/downloads_provider.dart';
import '../settings/settings_provider.dart';
import 'media_info_provider.dart';

/// Preview + choose Video / Audio / Image + quality, then Download.
class FormatScreen extends ConsumerWidget {
  const FormatScreen({super.key, required this.url});

  final String url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(mediaInfoProvider(url));
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 24, 0),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => context.pop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(width: 4),
                  const Text('Download', style: AppText.appName),
                ],
              ),
            ),
            Expanded(
              child: async.when(
                data: (info) => info.kinds.isEmpty
                    ? const _ErrorView(message: 'Nothing to download from this link', onRetry: null)
                    : _FormatBody(info: info),
                loading: () => const _Skeleton(),
                error: (e, _) => _ErrorView(
                  message: friendlyError(e),
                  onRetry: () => ref.invalidate(mediaInfoProvider(url)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormatBody extends ConsumerStatefulWidget {
  const _FormatBody({required this.info});

  final MediaInfo info;

  @override
  ConsumerState<_FormatBody> createState() => _FormatBodyState();
}

class _FormatBodyState extends ConsumerState<_FormatBody> {
  MediaInfo get info => widget.info;
  late MediaKind kind = info.kinds.first;
  late final Map<MediaKind, int> _choice = {
    MediaKind.video: _initialVideoChoice(),
    MediaKind.audio: 0,
    MediaKind.image: 0,
  };
  final Set<int> _selectedImages = {0};

  /// Uses the default quality from Settings when possible.
  int _initialVideoChoice() {
    final q = ref.read(settingsProvider).quality;
    if (q == 'Best') return 0;
    final opts = info.optionsFor(MediaKind.video);
    final target = int.tryParse(q.replaceAll('p', ''));
    if (target == null) return 0;
    final i = opts.indexWhere((o) => (o.height ?? 0) <= target && o.height != null);
    return i < 0 ? 0 : i;
  }

  List<FormatOption> get _options => info.optionsFor(kind);

  bool get _canDownload => kind != MediaKind.image || _selectedImages.isNotEmpty;

  /// e.g. "Video · 1080p · MP4"
  String get _summary {
    const names = {MediaKind.video: 'Video', MediaKind.audio: 'Audio', MediaKind.image: 'Image'};
    final opt = _options[_choice[kind]!];
    final tag = opt.tag;
    return [names[kind]!, opt.label, if (tag != null && tag.isNotEmpty) tag].join(' · ');
  }

  String get _buttonLabel {
    if (kind != MediaKind.image) return 'Download';
    final n = _selectedImages.length;
    return 'Download $n image${n == 1 ? '' : 's'}';
  }

  void _download() {
    final opt = _options[_choice[kind]!];
    final handler = platformRegistry.find(Uri.parse(info.sourceUrl));
    final indexes = _selectedImages.toList()..sort();

    final added = ref.read(downloadsProvider.notifier).add(
          DownloadRequest(
            url: info.sourceUrl,
            title: info.title,
            platformId: info.platformId,
            platformName: info.platformName,
            kind: kind,
            optionLabel: opt.label,
            thumbnailUrl: info.thumbnailUrl,
            height: opt.height,
            audioFormat: opt.audioFormat,
            audioQuality: opt.audioQuality,
            imageUrls: kind == MediaKind.image
                ? [for (final i in indexes) info.images[i].urlFor(opt.imageQuality ?? ImageQuality.original)]
                : const [],
            isThumbnail: info.hasVideo,
            extraArgs: handler?.downloadArgs ?? const [],
          ),
        );

    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    router.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(added ? 'Added to downloads' : 'Already in your downloads'),
        action: SnackBarAction(label: 'View', textColor: AppColors.lime, onPressed: () => router.go('/downloads')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kinds = info.kinds;
    const labels = {MediaKind.video: 'Video', MediaKind.audio: 'Audio', MediaKind.image: 'Image'};

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            children: [
              NxCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Preview(info: info, showPlay: kind != MediaKind.image),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(info.title, style: AppText.itemTitle, maxLines: 3, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 4),
                          Text(
                            [if (info.author.isNotEmpty) info.author, info.platformName].join(' · '),
                            style: AppText.meta,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (kinds.length > 1) ...[
                NxSegmented(
                  labels: [for (final k in kinds) labels[k]!],
                  index: kinds.indexOf(kind),
                  onChanged: (i) => setState(() => kind = kinds[i]),
                ),
                const SizedBox(height: 16),
              ],
              if (kind == MediaKind.image) ...[
                const Text('SELECT IMAGES', style: AppText.sectionLabel),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 3,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (var i = 0; i < info.images.length; i++)
                      _ImageTile(
                        index: i,
                        url: info.images[i].preview,
                        selected: _selectedImages.contains(i),
                        onTap: () => setState(() {
                          _selectedImages.contains(i) ? _selectedImages.remove(i) : _selectedImages.add(i);
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              NxCard(
                child: Column(
                  children: [
                    for (var i = 0; i < _options.length; i++)
                      NxRadioRow(
                        label: _options[i].label,
                        tag: _options[i].tag,
                        selected: i == _choice[kind],
                        showDivider: i < _options.length - 1,
                        onTap: () => setState(() => _choice[kind] = i),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_summary, style: AppText.metaSmall, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              NxButton(label: _buttonLabel, onPressed: _canDownload ? _download : null),
            ],
          ),
        ),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.info, required this.showPlay});

  final MediaInfo info;
  final bool showPlay;

  @override
  Widget build(BuildContext context) {
    final url = info.thumbnailUrl;
    const fallback = Center(child: Icon(Icons.image_outlined, color: AppColors.muted, size: 40));
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Stack(
          fit: StackFit.expand,
          children: [
            if (url == null)
              fallback
            else
              Image.network(url, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, __, ___) => fallback),
            if (showPlay)
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(color: Color(0xCC090C10), shape: BoxShape.circle),
                  child: const Icon(Icons.play_arrow_rounded, color: AppColors.lime, size: 32),
                ),
              ),
            if (showPlay && info.duration != null)
              Positioned(
                right: 10,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: const Color(0xCC090C10), borderRadius: BorderRadius.circular(8)),
                  child: Text(
                    formatDuration(info.duration!),
                    style: AppText.chip.copyWith(fontWeight: FontWeight.w600, color: AppColors.text),
                  ),
                ),
              ),
          ],
        ),
    );
  }
}

class _ImageTile extends StatelessWidget {
  const _ImageTile({required this.index, required this.url, required this.selected, required this.onTap});

  final int index;
  final String url;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Image ${index + 1}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? AppColors.lime : AppColors.border, width: selected ? 2 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.network(
                url,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.image_outlined, color: AppColors.muted)),
              ),
              if (selected)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(color: AppColors.lime, shape: BoxShape.circle),
                    child: const Icon(Icons.check_rounded, size: 16, color: AppColors.onLime),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Skeleton extends StatefulWidget {
  const _Skeleton();

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton> with TickerProviderStateMixin {
  // Moving highlight on the placeholder.
  late final AnimationController _shimmer =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  // Moves the steps along while we wait (the last step stays active until data arrives).
  late final AnimationController _steps =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3000))..forward();

  @override
  void dispose() {
    _shimmer.dispose();
    _steps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        children: [
          NxCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: AnimatedBuilder(
                    animation: _shimmer,
                    builder: (context, child) {
                      final t = _shimmer.value;
                      return Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          gradient: LinearGradient(
                            begin: Alignment(-2 + 4 * t, 0),
                            end: Alignment(-1 + 4 * t, 0),
                            colors: const [AppColors.bg, Color(0xFF1B2330), AppColors.bg],
                          ),
                        ),
                        child: child,
                      );
                    },
                    child: const Center(child: CircularProgressIndicator(color: AppColors.lime, strokeWidth: 3)),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Getting your file info', style: AppText.bodyStrong),
              ],
            ),
          ),
          const SizedBox(height: 24),
          AnimatedBuilder(
            animation: _steps,
            builder: (context, _) {
              final second = _steps.value >= 0.5; // "Reading details" done, "Finding formats" active
              return Column(
                children: [
                  const _Step(label: 'Link checked', state: _StepState.done),
                  _Step(label: 'Reading details', state: second ? _StepState.done : _StepState.active),
                  _Step(label: 'Finding formats', state: second ? _StepState.active : _StepState.pending),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

enum _StepState { done, active, pending }

class _Step extends StatelessWidget {
  const _Step({required this.label, required this.state});

  final String label;
  final _StepState state;

  @override
  Widget build(BuildContext context) {
    final Widget icon = switch (state) {
      _StepState.done => const Icon(Icons.check_rounded, color: AppColors.lime, size: 20),
      _StepState.active => const Padding(
          padding: EdgeInsets.all(3),
          child: CircularProgressIndicator(color: AppColors.lime, strokeWidth: 2),
        ),
      _StepState.pending => const Icon(Icons.radio_button_unchecked_rounded, color: AppColors.radioOff, size: 20),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          SizedBox(width: 20, height: 20, child: icon),
          const SizedBox(width: 12),
          Text(label, style: state == _StepState.pending ? AppText.meta : AppText.body),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final engineHint = message.startsWith('Something went wrong');
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      children: [
        NxCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.error_outline_rounded, color: AppColors.error),
                  const SizedBox(width: 8),
                  Expanded(child: Text(message, style: AppText.bodyStrong)),
                ],
              ),
              if (engineHint) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => context.go('/settings'),
                  style: TextButton.styleFrom(foregroundColor: AppColors.lime, minimumSize: const Size(44, 44), padding: EdgeInsets.zero),
                  child: const Text('Open Settings'),
                ),
              ],
            ],
          ),
        ),
        if (onRetry != null) ...[
          const SizedBox(height: 16),
          NxButton(label: 'Retry', onPressed: onRetry),
        ],
      ],
    );
  }
}
