import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/messenger.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/languages.dart';
import '../../data/engine/engine_channel.dart';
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
      // The keyboard from the Home screen may still be closing: do not squeeze this page.
      resizeToAvoidBottomInset: false,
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
                  Text('Download', style: AppText.appName),
                ],
              ),
            ),
            Expanded(
              // Cross-fade between loading / result / error instead of a hard cut.
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                child: async.when(
                  data: (info) => KeyedSubtree(
                    key: const ValueKey('data'),
                    child: info.isPlaylist
                        ? _PlaylistBody(info: info)
                        : info.kinds.isEmpty
                            ? const _ErrorView(message: 'Nothing to download from this link', onRetry: null)
                            : _FormatBody(info: info),
                  ),
                  loading: () => const KeyedSubtree(key: ValueKey('loading'), child: _Skeleton()),
                  error: (e, _) => KeyedSubtree(
                    key: const ValueKey('error'),
                    child: _ErrorView(
                      message: friendlyError(e),
                      url: url,
                      onOpen: () => ref.read(engineProvider).openUrl(url).catchError((_) {}),
                      onRetry: () => ref.invalidate(mediaInfoProvider(url)),
                    ),
                  ),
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

  /// Also fetch the captions and embed them in the video file.
  bool _subs = false;

  /// Save only the caption files (.srt), no video.
  bool _subsOnly = false;

  /// Captions to get, as the link names them ("en", "bn", "en-orig"). Starts with the
  /// languages from Settings that this link really has.
  late final Set<String> _subLangs = _defaultSubLangs();

  bool get _hasLangChoice => info.subtitleLangs.isNotEmpty;

  bool get _subsOnlyOn => kind == MediaKind.video && _subs && _subsOnly;

  Set<String> _defaultSubLangs() {
    final out = <String>{};
    for (final want in ref.read(settingsProvider).subLangs) {
      final w = want.split('-').first.toLowerCase();
      // Written subtitles come before machine captions in the list, so they win.
      for (final l in info.subtitleLangs) {
        if (l.base == w) {
          out.add(l.code);
          break;
        }
      }
    }
    return out;
  }

  String get _subLangSummary {
    if (_subLangs.isEmpty) return 'Choose';
    final names = [
      for (final c in _subLangs)
        info.subtitleLangs.firstWhere((l) => l.code == c, orElse: () => SubtitleLang(c, languageName(c))).label,
    ];
    return names.length <= 2 ? names.join(', ') : '${names.length} languages';
  }

  String get _subsHint {
    if (!_subs) return 'Save the captions with this video';
    if (_subsOnly) return 'Only the caption files are saved (.srt)';
    if (!_hasLangChoice) return 'Your default languages are tried, saved inside the video';
    if (_subLangs.isEmpty) return 'Choose a language, or no subtitles are added';
    return 'Saved inside the video';
  }

  Future<void> _pickSubLangs() async {
    final picked = await showLanguageSheet(
      context,
      title: 'Subtitle languages',
      options: [for (final l in info.subtitleLangs) (l.code, l.label)],
      selected: _subLangs,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _subLangs
        ..clear()
        ..addAll(picked);
    });
  }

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

  /// e.g. "1080p · MP4 · ≈ 45.2 MB" (the size is only shown when the site reported one).
  String _optionLabel(FormatOption o) {
    final size = o.sizeBytes;
    return size == null || size <= 0 ? o.label : '${o.label} · ≈ ${formatBytes(size)}';
  }

  /// e.g. "Video · 1080p · MP4 · ≈ 45.2 MB"
  String get _summary {
    const names = {MediaKind.video: 'Video', MediaKind.audio: 'Audio', MediaKind.image: 'Image'};
    final opt = _options[_choice[kind]!];
    final tag = opt.tag;
    final size = opt.sizeBytes;
    return [
      names[kind]!,
      opt.label,
      if (tag != null && tag.isNotEmpty) tag,
      if (size != null && size > 0) '≈ ${formatBytes(size)}',
    ].join(' · ');
  }

  String get _buttonLabel {
    if (_subsOnlyOn) return 'Download subtitles';
    if (kind != MediaKind.image) return 'Download';
    final n = _selectedImages.length;
    return 'Download $n image${n == 1 ? '' : 's'}';
  }

  void _download() {
    final opt = _options[_choice[kind]!];
    final handler = platformRegistry.find(Uri.parse(info.sourceUrl));
    final indexes = _selectedImages.toList()..sort();

    // Languages for the captions: the ones chosen, or (when the link does not list its
    // languages) the defaults from Settings. None at all means no captions: the video is
    // still saved, it just has no subtitles.
    final wantSubs = kind == MediaKind.video && _subs;
    final langs = !wantSubs
        ? <String>[]
        : (_hasLangChoice ? (_subLangs.toList()..sort()) : ref.read(settingsProvider).subLangs);
    if (_subsOnlyOn && langs.isEmpty) {
      showToast('Choose a subtitle language first');
      return;
    }

    DownloadRequest request({String? label, List<String> subLangs = const [], bool only = false}) => DownloadRequest(
          url: info.sourceUrl,
          title: info.title,
          platformId: info.platformId,
          platformName: info.platformName,
          kind: kind,
          optionLabel: label ?? opt.label,
          thumbnailUrl: info.thumbnailUrl,
          height: only ? null : opt.height,
          audioFormat: opt.audioFormat,
          audioQuality: opt.audioQuality,
          imageUrls: kind == MediaKind.image
              ? [for (final i in indexes) info.images[i].urlFor(opt.imageQuality ?? ImageQuality.original)]
              : const [],
          isThumbnail: info.hasVideo,
          extraArgs: handler?.downloadArgs ?? const [],
          httpHeaders: handler?.requestHeaders ?? const {},
          userAgent: handler?.userAgent,
          subtitles: subLangs.isNotEmpty,
          subtitleLangs: subLangs,
          subtitlesOnly: only,
        );

    final downloads = ref.read(downloadsProvider.notifier);
    // "Subtitles only" is one small download per language, so each file shows up (and can be
    // opened or deleted) on its own.
    final added = _subsOnlyOn
        ? [
            for (final code in langs)
              downloads.add(request(label: 'Subtitles · ${code.toUpperCase()}', subLangs: [code], only: true)),
          ].contains(true)
        : downloads.add(request(subLangs: langs));

    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    router.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(added ? 'Added to downloads' : 'Already in your downloads'),
        // With an action the snackbar would never go away on its own.
        persist: false,
        duration: const Duration(seconds: 4),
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
                Text('SELECT IMAGES', style: AppText.sectionLabel),
                const SizedBox(height: 10),
                if (info.images.length == 1)
                  // One picture (e.g. a YouTube thumbnail): show it whole, not cropped into a square.
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: _ImageTile(
                      index: 0,
                      url: info.images[0].preview,
                      selected: _selectedImages.contains(0),
                      fit: BoxFit.contain,
                      onTap: () => setState(() {
                        _selectedImages.contains(0) ? _selectedImages.remove(0) : _selectedImages.add(0);
                      }),
                    ),
                  )
                else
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
                        label: _optionLabel(_options[i]),
                        tag: _options[i].tag,
                        selected: i == _choice[kind],
                        showDivider: i < _options.length - 1,
                        onTap: () => setState(() => _choice[kind] = i),
                      ),
                  ],
                ),
              ),
              if (kind == MediaKind.video && info.hasSubtitles) ...[
                const SizedBox(height: 16),
                NxCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Subtitles', style: AppText.body),
                                const SizedBox(height: 2),
                                Text(_subsHint, style: AppText.metaSmall),
                              ],
                            ),
                          ),
                          NxToggle(
                            label: 'Subtitles',
                            value: _subs,
                            onChanged: (v) {
                              setState(() => _subs = v);
                              if (v && _hasLangChoice && _subLangs.isEmpty) _pickSubLangs();
                            },
                          ),
                        ],
                      ),
                      if (_subs && _hasLangChoice)
                        _SubtitleRow(
                          title: 'Languages',
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_subLangSummary, style: AppText.metaSmall),
                              Icon(Icons.chevron_right_rounded, color: AppColors.muted, size: 20),
                            ],
                          ),
                          onTap: _pickSubLangs,
                        ),
                      if (_subs)
                        _SubtitleRow(
                          title: 'Subtitles only (no video)',
                          trailing: NxToggle(
                            label: 'Subtitles only',
                            value: _subsOnly,
                            onChanged: (v) => setState(() => _subsOnly = v),
                          ),
                          onTap: () => setState(() => _subsOnly = !_subsOnly),
                        ),
                    ],
                  ),
                ),
              ],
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
    final fallback = Center(child: Icon(Icons.image_outlined, color: AppColors.muted, size: 40));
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
                  child: const Icon(Icons.play_arrow_rounded, color: AppColors.limeBright, size: 32),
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
                    style: AppText.chip.copyWith(fontWeight: FontWeight.w600, color: AppColors.onPhoto),
                  ),
                ),
              ),
          ],
        ),
    );
  }
}

class _ImageTile extends StatelessWidget {
  const _ImageTile({
    required this.index,
    required this.url,
    required this.selected,
    required this.onTap,
    this.fit = BoxFit.cover,
  });

  final int index;
  final String url;
  final bool selected;
  final VoidCallback onTap;
  final BoxFit fit;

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
                fit: fit,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => Center(child: Icon(Icons.image_outlined, color: AppColors.muted)),
              ),
              if (selected)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(color: AppColors.lime, shape: BoxShape.circle),
                    child: Icon(Icons.check_rounded, size: 16, color: AppColors.onLime),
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
                            colors: [AppColors.bg, AppColors.skeleton, AppColors.bg],
                          ),
                        ),
                        child: child,
                      );
                    },
                    child: Center(child: CircularProgressIndicator(color: AppColors.lime, strokeWidth: 3)),
                  ),
                ),
                const SizedBox(height: 14),
                Text('Getting your file info', style: AppText.bodyStrong),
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
      _StepState.done => Icon(Icons.check_rounded, color: AppColors.lime, size: 20),
      _StepState.active => Padding(
          padding: const EdgeInsets.all(3),
          child: CircularProgressIndicator(color: AppColors.lime, strokeWidth: 2),
        ),
      _StepState.pending => Icon(Icons.radio_button_unchecked_rounded, color: AppColors.radioOff, size: 20),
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
  const _ErrorView({required this.message, this.url, this.onOpen, required this.onRetry});

  final String message;
  final String? url;
  final VoidCallback? onOpen;
  final VoidCallback? onRetry;

  /// Messages where opening the link in a browser can still work (login, age, region).
  bool get _canOpen => url != null &&
      (message.contains('Age-restricted') ||
          message.contains('login required') ||
          message.contains('private or removed'));

  @override
  Widget build(BuildContext context) {
    final engineHint = message.startsWith('Something went wrong');
    final showOpen = _canOpen && onOpen != null;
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
                  Icon(Icons.error_outline_rounded, color: AppColors.error),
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
              if (showOpen) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: onOpen,
                  style: TextButton.styleFrom(foregroundColor: AppColors.lime, minimumSize: const Size(44, 44), padding: EdgeInsets.zero),
                  child: const Text('Open in browser'),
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

/// A playlist, channel or search list: pick one quality and which videos to take.
class _PlaylistBody extends ConsumerStatefulWidget {
  const _PlaylistBody({required this.info});

  final MediaInfo info;

  @override
  ConsumerState<_PlaylistBody> createState() => _PlaylistBodyState();
}

class _PlaylistBodyState extends ConsumerState<_PlaylistBody> {
  MediaInfo get info => widget.info;

  /// Applied to every selected video: a flat list does not carry per-video formats.
  static const _videoQualities = [
    FormatOption('Best', tag: 'Best'),
    FormatOption('1080p', height: 1080),
    FormatOption('720p', height: 720),
    FormatOption('480p', height: 480),
    FormatOption('360p', height: 360),
  ];

  /// Same audio choices as a single video.
  static const _audioFormats = [
    FormatOption('M4A', tag: 'Best', audioFormat: 'm4a'),
    FormatOption('MP3 · 192 kbps', audioFormat: 'mp3', audioQuality: '192K'),
    FormatOption('MP3 · 128 kbps', audioFormat: 'mp3', audioQuality: '128K'),
  ];

  late final Set<int> _selected = {for (var i = 0; i < info.playlist.length; i++) i};

  /// Video or Audio, for every selected item.
  MediaKind _kind = MediaKind.video;
  late int _videoQuality = _initialQuality();
  int _audioChoice = 0;

  List<FormatOption> get _options => _kind == MediaKind.audio ? _audioFormats : _videoQualities;
  int get _choice => _kind == MediaKind.audio ? _audioChoice : _videoQuality;
  set _choice(int i) {
    if (_kind == MediaKind.audio) {
      _audioChoice = i;
    } else {
      _videoQuality = i;
    }
  }
  bool get _isAudio => _kind == MediaKind.audio;

  /// Starts at the default quality from Settings when it matches one of the choices.
  int _initialQuality() {
    final q = ref.read(settingsProvider).quality;
    final i = _videoQualities.indexWhere((o) => o.label == q);
    return i < 0 ? 0 : i;
  }

  void _download() {
    final opt = _options[_choice];
    final handler = platformRegistry.find(Uri.parse(info.sourceUrl));
    final notifier = ref.read(downloadsProvider.notifier);
    var added = 0;
    for (final i in [..._selected]..sort()) {
      final e = info.playlist[i];
      final ok = notifier.add(
        DownloadRequest(
          url: e.url,
          title: e.title,
          platformId: info.platformId,
          platformName: info.platformName,
          kind: _kind,
          optionLabel: opt.label,
          thumbnailUrl: e.thumbnailUrl ?? info.thumbnailUrl,
          height: _isAudio ? null : opt.height,
          audioFormat: _isAudio ? opt.audioFormat : null,
          audioQuality: _isAudio ? opt.audioQuality : null,
          isThumbnail: false,
          extraArgs: handler?.downloadArgs ?? const [],
        ),
      );
      if (ok) added++;
    }

    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    router.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(added == 0
            ? 'Already in your downloads'
            : 'Added $added ${_isAudio ? 'audio file' : 'video'}${added == 1 ? '' : 's'} to downloads'),
        // With an action the snackbar would never go away on its own.
        persist: false,
        duration: const Duration(seconds: 4),
        action: SnackBarAction(label: 'View', textColor: AppColors.lime, onPressed: () => router.go('/downloads')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entries = info.playlist;
    final n = _selected.length;
    final all = n == entries.length;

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
                    _Preview(info: info, showPlay: false),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(info.title, style: AppText.itemTitle, maxLines: 3, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 4),
                          Text(
                            [
                              if (info.author.isNotEmpty) info.author,
                              entries.length >= kPlaylistLimit
                                  ? 'First ${entries.length} videos'
                                  : '${entries.length} videos',
                              info.platformName,
                            ].join(' · '),
                            style: AppText.meta,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              NxSegmented(
                labels: const ['Video', 'Audio'],
                index: _isAudio ? 1 : 0,
                onChanged: (i) => setState(() => _kind = i == 1 ? MediaKind.audio : MediaKind.video),
              ),
              const SizedBox(height: 16),
              Text(_isAudio ? 'AUDIO FORMAT FOR EVERY VIDEO' : 'QUALITY FOR EVERY VIDEO', style: AppText.sectionLabel),
              const SizedBox(height: 10),
              NxCard(
                child: Column(
                  children: [
                    for (var i = 0; i < _options.length; i++)
                      NxRadioRow(
                        label: _options[i].label,
                        tag: _options[i].tag,
                        selected: i == _choice,
                        showDivider: i < _options.length - 1,
                        onTap: () => setState(() => _choice = i),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(child: Text('VIDEOS', style: AppText.sectionLabel)),
                  TextButton(
                    onPressed: () => setState(() {
                      if (all) {
                        _selected.clear();
                      } else {
                        _selected.addAll([for (var i = 0; i < entries.length; i++) i]);
                      }
                    }),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.lime,
                      minimumSize: const Size(44, 44),
                      padding: EdgeInsets.zero,
                    ),
                    child: Text(all ? 'None' : 'All'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              NxCard(
                child: Column(
                  children: [
                    for (var i = 0; i < entries.length; i++)
                      _PlaylistRow(
                        index: i,
                        entry: entries[i],
                        selected: _selected.contains(i),
                        isLast: i == entries.length - 1,
                        onTap: () => setState(() {
                          _selected.contains(i) ? _selected.remove(i) : _selected.add(i);
                        }),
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
              Text(
                n == 0
                    ? 'Select at least one video'
                    : '$n of ${entries.length} videos · ${_isAudio ? 'Audio · ' : ''}${_options[_choice].label}',
                style: AppText.metaSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              NxButton(
                label: n == 0
                    ? 'Download'
                    : _isAudio
                        ? 'Download $n audio file${n == 1 ? '' : 's'}'
                        : 'Download $n video${n == 1 ? '' : 's'}',
                onPressed: n == 0 ? null : _download,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PlaylistRow extends StatelessWidget {
  const _PlaylistRow({
    required this.index,
    required this.entry,
    required this.selected,
    required this.isLast,
    required this.onTap,
  });

  final int index;
  final PlaylistEntry entry;
  final bool selected;
  final bool isLast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Video ${index + 1}: ${entry.title}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            border: isLast ? null : Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: selected
                    ? Icon(Icons.check_circle_rounded, color: AppColors.lime, size: 22)
                    : Icon(Icons.radio_button_unchecked_rounded, color: AppColors.radioOff, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      style: AppText.body.copyWith(fontSize: 14.5, color: selected ? AppColors.text : AppColors.muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (entry.duration != null) ...[
                      const SizedBox(height: 2),
                      Text(formatDuration(entry.duration!), style: AppText.metaSmall),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One extra line inside the subtitles card: a title and something on the right.
class _SubtitleRow extends StatelessWidget {
  const _SubtitleRow({required this.title, required this.trailing, required this.onTap});

  final String title;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
        child: Row(
          children: [
            Expanded(child: Text(title, style: AppText.body)),
            trailing,
          ],
        ),
      ),
    );
  }
}
