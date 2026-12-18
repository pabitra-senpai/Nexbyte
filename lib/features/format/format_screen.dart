import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text.dart';
import '../../core/motion.dart';
import '../../core/layout.dart';
import '../../core/messenger.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/languages.dart';
import '../../core/utils/remote_size.dart';
import '../../core/utils/thumb_source.dart';
import '../../data/engine/engine_channel.dart';
import '../../data/engine/engine_errors.dart';
import '../../data/models/media_models.dart';
import '../../data/platforms/platform_registry.dart';
import '../../data/platforms/platform_handler.dart';
import '../../shared/widgets/nx_glass.dart';
import '../../shared/widgets/nx_shimmer.dart';
import '../../shared/widgets/widgets.dart';
import '../downloads/downloads_provider.dart';
import '../settings/settings_provider.dart';
import 'download_request_builder.dart';
import 'media_info_provider.dart';

/// Shows the "added" toast through the app-level messenger. The Format screen is closed right
/// before it (router.pop), and a messenger taken from this screen's own context would go with it.
void _announceAdded(GoRouter router, String message) {
  rootMessengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      nxSnackBar(message: message, actionLabel: 'View', onAction: () => router.go('/downloads')),
    );
}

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
        // Held to a readable width on tablets and in landscape.
        child: NxContentFrame(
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
                duration: nxMotion(context, 300),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                child: async.when(
                  data: (info) => KeyedSubtree(
                    key: const ValueKey('data'),
                    child: info.isPlaylist
                        ? _PlaylistBody(info: info)
                        : info.kinds.isEmpty
                            ? const _ErrorView(
                                message: 'Nothing to download from this link',
                                detail: 'Nexbyte read the link but found no video, audio or picture in it. '
                                    'It may be a page without media, or the post may be private or removed.',
                                onRetry: null,
                                tryAnotherLink: true,
                              )
                            : _FormatBody(info: info),
                  ),
                  loading: () => KeyedSubtree(key: const ValueKey('loading'), child: _Skeleton(url: url)),
                  error: (e, _) {
                    final generic = platformRegistry.find(Uri.tryParse(url) ?? Uri())?.isGeneric ?? false;
                    final code = errorCodeOf(e);
                    return KeyedSubtree(
                      key: const ValueKey('error'),
                      child: _ErrorView(
                        message: friendlyError(e, generic: generic),
                        onRetry: () => ref.invalidate(mediaInfoProvider(url)),
                        // Decided by the error code, not by looking at the words of the message: these are the
                        // failures that updating the download engine can fix.
                        openSettings: code == ErrorCode.unknown || (generic && e is EngineException && code == ErrorCode.unsupported),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
          ),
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

  /// File sizes of the pictures, read from the server a few at a time (url -> bytes).
  final Map<String, int> _imageBytes = {};

  /// Pictures whose size was asked for, and those whose answer has come (a missing answer counts too).
  final Set<String> _sizeStarted = {};
  final Set<String> _sizeDone = {};

  /// Answers wait here and are shown together, so a set of pictures does not rebuild the screen once per picture.
  final Map<String, int> _sizeBuffer = {};
  final Set<String> _sizeDoneBuffer = {};
  Timer? _sizeFlush;

  /// Free space on the phone and the connection, for the warnings before a big download.
  int? _freeBytes;
  bool _onWifi = true;

  /// A download over mobile data asks first from this size on.
  static const _bigOnMobile = kBigOnMobileBytes;

  @override
  void initState() {
    super.initState();
    _loadDevice();
    if (info.images.isNotEmpty) _loadImageSizes();
  }

  @override
  void dispose() {
    _sizeFlush?.cancel();
    super.dispose();
  }

  Future<void> _loadDevice() async {
    final engine = ref.read(engineProvider);
    try {
      final free = await engine.freeBytesFor(ref.read(settingsProvider).saveTreeUri);
      final net = await engine.networkState();
      if (!mounted) return;
      setState(() {
        _freeBytes = free;
        _onWifi = net.wifi;
      });
    } catch (_) {
      // Unknown: no warnings, never blocks a download.
    }
  }

  /// The picture files this screen can download: the three versions of a single picture,
  /// or the originals of a set of pictures.
  List<String> get _imageUrls => info.images.length == 1
      ? {for (final q in ImageQuality.values) info.images[0].urlFor(q)}.toList()
      : [for (final img in info.images.take(40)) img.urlFor(ImageQuality.original)];

  Future<void> _loadImageSizes() async {
    final urls = _imageUrls;
    var next = 0;
    Future<void> worker() async {
      while (next < urls.length) {
        await _fetchSize(urls[next++]);
        if (!mounted) return;
      }
    }

    await Future.wait([for (var i = 0; i < 4; i++) worker()]);
  }

  /// Reads one picture's size (once). The answer is shown by [_scheduleSizeFlush].
  Future<void> _fetchSize(String u) async {
    if (!_sizeStarted.add(u)) return;
    final handler = platformRegistry.find(Uri.parse(info.sourceUrl));
    final size = await fetchRemoteSize(
      u,
      headers: handler?.requestHeaders ?? const {},
      userAgent: handler?.userAgent,
    );
    if (!mounted) return;
    _sizeDoneBuffer.add(u);
    if (size != null) _sizeBuffer[u] = size;
    _scheduleSizeFlush();
  }

  void _scheduleSizeFlush() {
    _sizeFlush ??= Timer(const Duration(milliseconds: 150), () {
      _sizeFlush = null;
      if (!mounted) return;
      setState(() {
        _imageBytes.addAll(_sizeBuffer);
        _sizeDone.addAll(_sizeDoneBuffer);
        _sizeBuffer.clear();
        _sizeDoneBuffer.clear();
      });
    });
  }

  /// Selects or unselects one picture. Sizes are read up front for the first 40 pictures only, so a
  /// picture chosen later than that gets its size read now, and the total always counts what is selected.
  void _toggleImage(int i) {
    setState(() {
      _selectedImages.contains(i) ? _selectedImages.remove(i) : _selectedImages.add(i);
    });
    if (_selectedImages.contains(i) && info.images.length > 1 && i < info.images.length) {
      unawaited(_fetchSize(info.images[i].urlFor(ImageQuality.original)));
    }
  }

  /// True while the size of this option is still being read (so the label can hold a place for it).
  bool _sizePending(FormatOption o) {
    if (kind != MediaKind.image) return false;
    final q = o.imageQuality ?? ImageQuality.original;
    if (info.images.length == 1) return !_sizeDone.contains(info.images[0].urlFor(q));
    return _selectedImages.any((i) => i < info.images.length && !_sizeDone.contains(info.images[i].urlFor(q)));
  }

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

  /// One word everywhere on this screen: "subtitles" (the same as the switch and the Settings row).
  String get _subsHint {
    if (!_subs) return 'Save subtitles with this video';
    if (_subsOnly) return 'Only the subtitle files are saved (.srt)';
    if (!_hasLangChoice) {
      return ref.read(settingsProvider).subLangs.isEmpty
          ? 'No subtitle languages are set in Settings'
          : 'Your Settings languages are tried and saved inside the video';
    }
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
  int _initialVideoChoice() =>
      defaultQualityIndex(info.optionsFor(MediaKind.video), ref.read(settingsProvider).quality);

  List<FormatOption> get _options => info.optionsFor(kind);

  bool get _canDownload => kind != MediaKind.image || _selectedImages.isNotEmpty;

  /// Size of one option: from the link details (video, audio) or from the picture files.
  int? _sizeOf(FormatOption o) {
    if (kind != MediaKind.image) return o.sizeBytes;
    final q = o.imageQuality ?? ImageQuality.original;
    if (info.images.length == 1) return _imageBytes[info.images[0].urlFor(q)];
    // Several pictures: the total of the selected ones, only when every one is known.
    if (_selectedImages.isEmpty) return null;
    var total = 0;
    for (final i in _selectedImages) {
      final b = i < info.images.length ? _imageBytes[info.images[i].urlFor(q)] : null;
      if (b == null) return null;
      total += b;
    }
    return total;
  }

  /// Size of what the button will download (null = unknown, or only captions).
  int? get _totalBytes {
    if (_subsOnlyOn) return null;
    final size = _sizeOf(_options[_choice[kind]!]);
    return size != null && size > 0 ? size : null;
  }

  /// The file needs room twice while it is made (a temporary copy, then the saved file).
  bool get _lowSpace {
    final b = _totalBytes;
    final f = _freeBytes;
    return b != null && f != null && b * 2 > f;
  }

  bool get _bigOnMobileData {
    final b = _totalBytes;
    return b != null && !_onWifi && b >= _bigOnMobile;
  }

  /// A short warning above the button, or null. When both apply, both are said.
  String? get _deviceNote {
    final b = _totalBytes;
    if (b == null) return null;
    final notes = [
      if (_lowSpace) 'Low storage: ${formatBytes(_freeBytes!)} free, this download is about ${formatBytes(b)}.',
      if (_bigOnMobileData) 'You are on mobile data. This is a large download (about ${formatBytes(b)}).',
    ];
    return notes.isEmpty ? null : notes.join(' ');
  }

  /// e.g. "1080p · MP4 · ≈ 45.2 MB" (the size is shown when it is known or can be worked out).
  String _optionLabel(FormatOption o) {
    final size = _sizeOf(o);
    if (size != null && size > 0) return '${o.label} · ≈ ${formatBytes(size)}';
    // The size of a picture is still being read: hold its place so the label does not jump when it arrives.
    return _sizePending(o) ? '${o.label} · ≈ …' : o.label;
  }

  /// e.g. "Video · 1080p · MP4 · Best"
  String get _summary {
    const names = {MediaKind.video: 'Video', MediaKind.audio: 'Audio', MediaKind.image: 'Image'};
    final opt = _options[_choice[kind]!];
    final tag = opt.tag;
    return [
      names[kind]!,
      opt.label,
      if (tag != null && tag.isNotEmpty) tag,
    ].join(' · ');
  }

  /// e.g. "Download · ≈ 1.8 GB" (no size when it is not known).
  String get _buttonLabel {
    if (_subsOnlyOn) return 'Download subtitles';
    final size = _totalBytes;
    final tail = size == null ? '' : ' · ≈ ${formatBytes(size)}';
    if (kind != MediaKind.image) return 'Download$tail';
    final n = _selectedImages.length;
    return 'Download $n image${n == 1 ? '' : 's'}$tail';
  }

  Future<void> _download() async {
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

    // Big downloads: ask first when the phone is nearly full or the connection is mobile data.
    // When both are true it is one question that says both, not two in a row.
    final size = _totalBytes;
    if (size != null && (_lowSpace || _bigOnMobileData)) {
      final both = _lowSpace && _bigOnMobileData;
      final go = await showNxConfirm(
        context,
        title: both ? 'Before you download' : (_lowSpace ? 'Low storage' : 'Use mobile data?'),
        message: [
          if (_lowSpace)
            'Your phone has ${formatBytes(_freeBytes!)} free. This download is about ${formatBytes(size)} '
                'and needs room for a temporary copy while it is saved. It may fail.',
          if (_bigOnMobileData) 'This download is about ${formatBytes(size)} and you are not on Wi-Fi.',
        ].join('\n\n'),
        confirmLabel: _lowSpace ? 'Download anyway' : 'Download',
      );
      if (!go || !mounted) return;
    }

    DownloadRequest request({String? label, List<String> subLangs = const [], bool only = false}) =>
        buildDownloadRequest(
          info: info,
          handler: handler,
          kind: kind,
          optionLabel: label ?? opt.label,
          // For pictures: the first one that is really selected, not the post cover.
          thumbnailUrl: requestThumbnailFor(info, kind, indexes),
          height: only ? null : opt.height,
          audioFormat: opt.audioFormat,
          audioQuality: opt.audioQuality,
          imageUrls: kind == MediaKind.image
              ? [for (final i in indexes) info.images[i].urlFor(opt.imageQuality ?? ImageQuality.original)]
              : const [],
          isThumbnail: info.hasVideo,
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

    final router = GoRouter.of(context);
    router.pop();
    _announceAdded(router, added ? 'Added to downloads' : 'Already in your downloads');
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
                    _Preview(info: info, showDuration: kind != MediaKind.image),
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
                      onTap: () => _toggleImage(0),
                    ),
                  )
                else
                  GridView(
                    // Tiles stay about the size they have on a phone (3 across); a tablet or a phone held
                    // sideways gets more columns instead of three huge tiles.
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: kImageTileMaxExtent,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                    ),
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      for (var i = 0; i < info.images.length; i++)
                        _ImageTile(
                          index: i,
                          url: info.images[i].preview,
                          selected: _selectedImages.contains(i),
                          onTap: () => _toggleImage(i),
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
                            // The language sheet is not opened by itself: the Languages row below says what to do.
                            onChanged: (v) => setState(() => _subs = v),
                          ),
                        ],
                      ),
                      if (_subs && _hasLangChoice)
                        _SubtitleRow(
                          title: 'Languages',
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_subLangs.isEmpty)
                                Text('Choose languages', style: AppText.metaSmall.copyWith(color: AppColors.lime, fontWeight: FontWeight.w700))
                              else
                                Text(_subLangSummary, style: AppText.metaSmall),
                              Icon(Icons.chevron_right_rounded, color: AppColors.muted, size: 20),
                            ],
                          ),
                          onTap: _pickSubLangs,
                        ),
                      if (_subs)
                        _SubtitleRow(
                          title: 'Subtitles only (no video)',
                          toggled: _subsOnly,
                          // The whole row is the one thing to tap; the switch only shows the state.
                          trailing: IgnorePointer(
                            child: ExcludeSemantics(
                              child: NxToggle(label: 'Subtitles only', value: _subsOnly, onChanged: (_) {}),
                            ),
                          ),
                          onTap: () {
                            nxHaptic(NxHaptic.selection);
                            setState(() => _subsOnly = !_subsOnly);
                          },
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
              if (_deviceNote != null) ...[
                Text(
                  _deviceNote!,
                  style: AppText.metaSmall.copyWith(color: _lowSpace ? AppColors.error : AppColors.muted),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
              ],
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

/// The picture of the link, with its length in a corner. It has no play button: nothing plays here.
class _Preview extends StatelessWidget {
  const _Preview({required this.info, required this.showDuration});

  final MediaInfo info;
  final bool showDuration;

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
              LayoutBuilder(
                builder: (context, box) {
                  final dpr = MediaQuery.maybeOf(context)?.devicePixelRatio ?? 1.0;
                  final w = box.maxWidth;
                  return Image.network(
                    url,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    // Decoded at about the size it is drawn (e.g. 1170 px on a sharp phone), not
                    // at the picture's own size (often 1280-1920 px wide).
                    cacheWidth: w.isFinite && w > 0 ? (w * dpr * 1.5).ceil() : null,
                    // While the picture loads: a calm placeholder with the same light sweep as the other loading states.
                    loadingBuilder: (context, child, progress) => progress == null
                        ? child
                        : NxShimmer(child: ColoredBox(color: AppColors.field)),
                    errorBuilder: (_, __, ___) => fallback,
                  );
                },
              ),
            if (showDuration && info.duration != null)
              Positioned(
                right: 10,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: const Color(0xCC0A0F1A), borderRadius: BorderRadius.circular(AppRadius.pill)),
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
    return NxRowSemantics(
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
              LayoutBuilder(
                builder: (context, box) {
                  final dpr = MediaQuery.maybeOf(context)?.devicePixelRatio ?? 1.0;
                  final w = box.maxWidth;
                  return Image.network(
                    url,
                    fit: fit,
                    gaplessPlayback: true,
                    // Near the tile's own size: a grid tile or one big picture is not decoded
                    // at its full camera or cover resolution.
                    cacheWidth: w.isFinite && w > 0 ? (w * dpr * 1.5).ceil() : null,
                    errorBuilder: (_, __, ___) => Center(child: Icon(Icons.image_outlined, color: AppColors.muted)),
                  );
                },
              ),
              if (selected)
                const Positioned(
                  top: 8,
                  right: 8,
                  child: NxSelectMark(selected: true, size: 24),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Skeleton extends StatefulWidget {
  const _Skeleton({this.url});

  /// The link being read. Its address is shown in the pill at the top.
  final String? url;

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

/// What the person sees while the link is read ("bare icon" look, like the empty screens): the
/// address that is being read, the site's own icon in the middle with a soft ring that spreads
/// from it, a title and one line that changes with the waiting time, so a slow link still feels
/// alive. Nothing else is drawn: no grey placeholder blocks.
class _SkeletonState extends State<_Skeleton> with TickerProviderStateMixin {
  // The ring around the icon.
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();
  // Counts the seconds of waiting. Reading a link gives up after [_waitLimit] (see media_info_provider.dart),
  // so the clock runs for the same time and the last message stays.
  static const _waitLimit = 120;
  late final AnimationController _clock =
      AnimationController(vsync: this, duration: const Duration(seconds: _waitLimit))..forward();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // "Remove animations" on the phone: the ring stays still.
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    _clock.dispose();
    super.dispose();
  }

  /// The line under the title. A longer note appears once the wait is no longer short.
  String _line(int seconds) {
    if (seconds < 10) return 'This usually takes a few seconds.';
    if (seconds < 30) return 'Still working. Big playlists can take a minute.';
    if (seconds < 90) return 'This is taking longer than usual. You can keep waiting or cancel.';
    return 'Nearly at the 2 minute limit. If the site does not answer, this stops by itself and you can retry.';
  }

  PlatformHandler? get _handler {
    final uri = Uri.tryParse((widget.url ?? '').trim());
    return uri == null ? null : platformRegistry.find(uri);
  }

  /// "Reading Instagram link". A site without its own handler is just "Reading link".
  String get _title {
    final h = _handler;
    return (h == null || h.isGeneric) ? 'Reading link' : 'Reading ${h.displayName} link';
  }

  /// The site's own icon, or a globe when the site has no icon of its own.
  Widget _siteIcon(double size) {
    final h = _handler;
    if (h == null || h.isGeneric) return Icon(Icons.public_rounded, size: size, color: AppColors.muted);
    return NxPlatformIcon(platformId: h.id, fallbackLabel: h.displayName, size: size);
  }

  /// The link without "https://www." so that it fits on one line.
  String get _address {
    final u = (widget.url ?? '').trim();
    final short = u.replaceFirst(RegExp(r'^https?://(www\.)?', caseSensitive: false), '');
    return short.isEmpty ? 'Reading link…' : short;
  }

  /// The address pill at the top.
  Widget _linkPill() {
    return NxGlass(
      radius: AppRadius.card,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.limeSoft),
            child: _siteIcon(18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _address,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.bodyStrong.copyWith(fontSize: AppText.base),
            ),
          ),
        ],
      ),
    );
  }

  /// The big icon with a thin ring that spreads out from it and fades.
  Widget _icon() {
    return SizedBox(
      width: 88,
      height: 88,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _pulse,
            builder: (context, _) {
              final t = _pulse.isAnimating ? _pulse.value : 0.0;
              return Opacity(
                opacity: (1 - t) * 0.5,
                child: Transform.scale(
                  scale: 1 + 0.55 * t,
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.lime, width: 1.5),
                    ),
                  ),
                ),
              );
            },
          ),
          _siteIcon(40),
        ],
      ),
    );
  }

  /// The line under the title. The old text goes at once and the new one fades in, so two
  /// texts are never drawn on top of each other.
  Widget _lineText() {
    return AnimatedBuilder(
      animation: _clock,
      builder: (context, _) {
        final text = _line((_clock.value * _waitLimit).floor());
        return AnimatedSwitcher(
          duration: nxMotion(context, 250),
          layoutBuilder: (current, previous) => current ?? const SizedBox.shrink(),
          child: Text(text, key: ValueKey(text), style: AppText.metaSmall, textAlign: TextAlign.center),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        child: Column(
          children: [
            _linkPill(),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _icon(),
                      const SizedBox(height: 10),
                      Text(
                        _title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: AppText.display,
                          fontSize: AppText.large,
                          height: 1.3,
                          letterSpacing: -0.2,
                          fontWeight: FontWeight.w600,
                          color: AppColors.text,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _lineText(),
                    ],
                  ),
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/');
                }
              },
              style: TextButton.styleFrom(
                foregroundColor: AppColors.text,
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: 22),
                shape: const StadiumBorder(),
                side: BorderSide(color: AppColors.border),
                textStyle: AppText.chip.copyWith(fontSize: AppText.base),
              ),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.message,
    required this.onRetry,
    this.detail,
    this.openSettings = false,
    this.tryAnotherLink = false,
  });

  final String message;
  final VoidCallback? onRetry;

  /// A second line that says why, under the message.
  final String? detail;

  /// Offer "Open Settings" (updating the download engine can fix this error).
  final bool openSettings;

  /// Offer a button that goes back to paste a different link.
  final bool tryAnotherLink;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      children: [
        NxCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.error_outline_rounded, color: AppColors.error),
                  const SizedBox(width: 8),
                  Expanded(child: Text(message, style: AppText.bodyStrong)),
                ],
              ),
              if (detail != null) ...[
                const SizedBox(height: 8),
                Text(detail!, style: AppText.meta),
              ],
              if (openSettings) ...[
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
        if (tryAnotherLink) ...[
          const SizedBox(height: 16),
          NxButton(
            label: 'Try another link',
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/');
              }
            },
          ),
        ],
      ],
    );
  }
}

/// A playlist, channel or search list: pick one quality and which videos to take.
/// Supports search, range selection, "Load more" and a per-video quality choice.
class _PlaylistBody extends ConsumerStatefulWidget {
  const _PlaylistBody({required this.info});

  final MediaInfo info;

  @override
  ConsumerState<_PlaylistBody> createState() => _PlaylistBodyState();
}

class _PlaylistBodyState extends ConsumerState<_PlaylistBody> {
  MediaInfo get info => widget.info;

  /// Applied to every selected video unless one has its own choice: a flat list does not
  /// carry per-video formats.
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

  /// Loaded videos. Only ever appended to, so an index stays valid for the whole visit.
  late List<PlaylistEntry> _entries = [...info.playlist];

  /// Nothing is chosen at first: a list of 200 videos must not start 200 downloads by one
  /// careless tap. "Select all" is an explicit choice.
  final Set<int> _selected = {};

  late bool _hasMore = info.hasMore;
  bool _loadingMore = false;

  /// Free space and connection, for the confirmations before a big download.
  int? _freeBytes;
  bool _onWifi = true;

  /// Also save the captions with every selected video (Video mode only). The languages come
  /// from Settings (Subtitle languages); nothing is probed per video.
  bool _subs = false;
  int _pages = 1;

  String _query = '';
  final TextEditingController _searchC = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  /// A quality chosen for one video (Video mode only), by index.
  final Map<int, FormatOption> _itemFormat = {};

  /// Formats read on demand for one video, by index.
  final Map<int, MediaInfo> _probed = {};

  /// Video or Audio, for every selected item. A site with audio only (SoundCloud) starts on Audio.
  late MediaKind _kind = info.audioOnly ? MediaKind.audio : MediaKind.video;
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

  /// What one row of the list is called: a list taken as audio is a list of tracks.
  String get _noun => _isAudio ? 'track' : 'video';

  bool get _canLoadMore {
    if (!_hasMore) return false;
    final total = info.playlistTotal;
    return total == null || _entries.length < total;
  }

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(() => setState(() {}));
    _loadDevice();
  }

  Future<void> _loadDevice() async {
    final engine = ref.read(engineProvider);
    try {
      final free = await engine.freeBytesFor(ref.read(settingsProvider).saveTreeUri);
      final net = await engine.networkState();
      if (!mounted) return;
      setState(() {
        _freeBytes = free;
        _onWifi = net.wifi;
      });
    } catch (_) {
      // Unknown: no warnings, never blocks a download.
    }
  }

  @override
  void dispose() {
    _searchC.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// Starts at the default quality from Settings when it matches one of the choices.
  int _initialQuality() => defaultQualityIndex(_videoQualities, ref.read(settingsProvider).quality);

  /// Indexes of the videos that match the search box (all of them when it is empty).
  List<int> get _visible {
    final q = _query.trim().toLowerCase();
    return [
      for (var i = 0; i < _entries.length; i++)
        if (q.isEmpty || _entries[i].title.toLowerCase().contains(q)) i,
    ];
  }

  Future<void> _loadMore() async {
    if (_loadingMore) return;
    final uri = Uri.parse(info.sourceUrl);
    final handler = platformRegistry.find(uri);
    if (handler == null) return;
    setState(() => _loadingMore = true);
    try {
      final page = await handler.fetchPlaylistPage(
        handler.normalize(uri),
        ref.read(engineProvider),
        start: _pages * kPlaylistLimit + 1,
      );
      if (!mounted) return;
      final fresh = newPlaylistEntries(_entries, page.entries);
      setState(() {
        final wasAll = _entries.isNotEmpty && _selected.length == _entries.length;
        final from = _entries.length;
        _entries = [..._entries, ...fresh];
        // Someone who had everything selected keeps "everything"; otherwise new videos start unselected.
        if (wasAll) _selected.addAll([for (var i = from; i < _entries.length; i++) i]);
        _pages++;
        // A page without any new video means the end (and stops a loop on sites that cannot page).
        _hasMore = page.hasMore && fresh.isNotEmpty;
        _loadingMore = false;
      });
      showToast(fresh.isEmpty ? 'No more ${_noun}s' : 'Loaded ${fresh.length} more $_noun${fresh.length == 1 ? '' : 's'}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      showToast(friendlyError(e));
    }
  }

  Future<void> _pickRange() async {
    final r = await showNxPopup<(int, int)>(
      context,
      builder: (ctx) => _RangeDialog(count: _entries.length, searching: _query.trim().isNotEmpty, noun: _noun),
    );
    if (r == null || !mounted) return;
    setState(() {
      _selected
        ..clear()
        ..addAll([for (var i = r.$1 - 1; i < r.$2; i++) i]);
    });
  }

  /// Reads the formats of one video (cached; [refresh] reads again).
  Future<MediaInfo> _probe(int i, {bool refresh = false}) async {
    final cached = _probed[i];
    if (cached != null && !refresh) return cached;
    final uri = Uri.parse(_entries[i].url);
    final handler = platformRegistry.find(uri);
    if (handler == null) throw EngineException(ErrorCode.unsupported, 'Unsupported URL');
    final probed = await handler.fetchInfo(handler.normalize(uri), ref.read(engineProvider)).timeout(
          const Duration(seconds: 60),
          onTimeout: () => throw EngineException(ErrorCode.timeout, 'Request took too long'),
        );
    _probed[i] = probed;
    return probed;
  }

  Future<void> _chooseItemFormat(int i) async {
    final pick = await showNxPopup<_ItemPick>(
      context,
      builder: (ctx) => _ItemFormatSheet(
        title: _entries[i].title,
        current: _itemFormat[i],
        defaultLabel: _videoQualities[_videoQuality].label,
        load: (refresh) => _probe(i, refresh: refresh),
      ),
    );
    if (pick == null || !mounted) return;
    setState(() {
      final o = pick.option;
      if (o == null) {
        _itemFormat.remove(i);
      } else {
        _itemFormat[i] = o;
      }
    });
  }

  Future<void> _download() async {
    final opt = _options[_choice];
    final handler = platformRegistry.find(Uri.parse(info.sourceUrl));
    final notifier = ref.read(downloadsProvider.notifier);
    final picked = [..._selected]..sort();

    // Captions: the languages from Settings (no per-video probing). None set = no captions.
    final wantSubs = !_isAudio && _subs;
    final subLangs = wantSubs ? ref.read(settingsProvider).subLangs : const <String>[];

    // Same two questions as a single download. A playlist has no known total size, so the
    // size rules use a rough estimate and the mobile-data rule counts videos instead.
    final estimate = playlistEstimateBytes(count: picked.length, audio: _isAudio);
    if (playlistLowSpace(freeBytes: _freeBytes, estimateBytes: estimate)) {
      final go = await showNxConfirm(
        context,
        title: 'Low storage',
        message: 'Your phone has ${formatBytes(_freeBytes!)} free. ${picked.length} '
            '${_isAudio ? 'audio files' : 'videos'} need roughly ${formatBytes(estimate!)} '
            'and room for temporary copies while they are saved. Some may fail.',
        confirmLabel: 'Download anyway',
      );
      if (!go || !mounted) return;
    } else if (playlistNeedsMobileConfirm(count: picked.length, onWifi: _onWifi)) {
      final go = await showNxConfirm(
        context,
        title: 'Use mobile data?',
        message: 'You are about to download ${picked.length} '
            '${_isAudio ? 'audio files' : 'videos'} (roughly ${formatBytes(estimate!)}) and you are not on Wi-Fi. '
            'This can use a lot of data.',
        confirmLabel: 'Download',
      );
      if (!go || !mounted) return;
    } else if (playlistNeedsBulkConfirm(count: picked.length)) {
      // One question that shows how much is about to be added, before that many tasks are queued.
      final go = await showNxConfirm(
        context,
        title: 'Add ${picked.length} ${_isAudio ? 'audio files' : 'videos'}?',
        message: 'They will all be added to your downloads. Roughly ${formatBytes(estimate!)} in total '
            '(a rough guess: the real sizes are not known yet).',
        confirmLabel: 'Add ${picked.length}',
      );
      if (!go || !mounted) return;
    }

    final batchId = DateTime.now().microsecondsSinceEpoch.toString();
    var added = 0;
    for (final i in picked) {
      final e = _entries[i];
      final own = _isAudio ? null : _itemFormat[i];
      final use = own ?? opt;
      final ok = notifier.add(
        buildDownloadRequest(
          info: info,
          handler: handler,
          kind: _kind,
          url: e.url,
          title: e.title,
          thumbnailUrl: e.thumbnailUrl,
          optionLabel: use.label,
          height: _isAudio ? null : use.height,
          audioFormat: _isAudio ? opt.audioFormat : null,
          audioQuality: _isAudio ? opt.audioQuality : null,
          subtitleLangs: subLangs,
          batchId: batchId,
          batchTitle: info.title,
        ),
      );
      if (ok) added++;
    }

    final router = GoRouter.of(context);
    router.pop();
    _announceAdded(
      router,
      added == 0
          ? 'Already in your downloads'
          : 'Added $added ${_isAudio ? 'audio file' : 'video'}${added == 1 ? '' : 's'} to downloads',
    );
  }

  String get _playlistSubsHint {
    if (!_subs) return 'Save captions with each video';
    final langs = ref.read(settingsProvider).subLangs;
    return langs.isEmpty
        ? 'No subtitle languages are set in Settings'
        : 'Your Settings languages (${langs.map((c) => c.toUpperCase()).join(', ')}), where a video has them';
  }

  String _countLabel() {
    final total = info.playlistTotal;
    if (total != null && _entries.length < total) return '${_entries.length} of $total ${_noun}s loaded';
    return _canLoadMore ? '${_entries.length}+ ${_noun}s loaded' : '${_entries.length} ${_noun}s';
  }

  /// "About 1.2 GB in total (a rough guess)", and when a question will come first and why.
  String _playlistSizeLine(int count) {
    final estimate = playlistEstimateBytes(count: count, audio: _isAudio);
    final size = estimate == null ? '' : 'About ${formatBytes(estimate)} in total (a rough guess: real sizes are not known yet).';
    if (!_onWifi && count >= kPlaylistMobileConfirmCount) {
      return '$size You are not on Wi-Fi, so you will be asked first.';
    }
    if (count >= kPlaylistBulkConfirmCount) return '$size You will be asked once before they are added.';
    return size;
  }

  @override
  Widget build(BuildContext context) {
    final entries = _entries;
    final n = _selected.length;
    final visible = _visible;
    // Entry index -> position in the shown list, so rows keep their state when the list changes.
    final rowPosition = {for (var v = 0; v < visible.length; v++) visible[v]: v};
    final searching = _query.trim().isNotEmpty;
    final allVisible = visible.isNotEmpty && visible.every(_selected.contains);
    final custom = _isAudio ? 0 : _selected.where(_itemFormat.containsKey).length;
    // The Format screen does not resize for the keyboard (see FormatScreen), so while the
    // search box is being typed in this body makes room for it itself.
    final keyboard = _searchFocus.hasFocus ? MediaQuery.viewInsetsOf(context).bottom : 0.0;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                // Everything above the video rows scrolls with them, but is not part of the lazy list.
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        NxCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _Preview(info: info, showDuration: false),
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
                                        _countLabel(),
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
                        if (!info.audioOnly) ...[
                          NxSegmented(
                            labels: const ['Video', 'Audio'],
                            index: _isAudio ? 1 : 0,
                            onChanged: (i) => setState(() => _kind = i == 1 ? MediaKind.audio : MediaKind.video),
                          ),
                          const SizedBox(height: 16),
                        ],
                        Text(_isAudio ? 'AUDIO FORMAT FOR EVERY TRACK' : 'QUALITY FOR EVERY VIDEO', style: AppText.sectionLabel),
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
                        if (!_isAudio) ...[
                          const SizedBox(height: 8),
                          Text('Tap the tune icon on a video to give it its own quality.', style: AppText.metaSmall),
                        ],
                        if (!_isAudio) ...[
                          const SizedBox(height: 16),
                          NxCard(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            child: InkWell(
                              onTap: () => setState(() => _subs = !_subs),
                              child: Container(
                                constraints: const BoxConstraints(minHeight: 52),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text('Subtitles', style: AppText.body),
                                          const SizedBox(height: 2),
                                          Text(_playlistSubsHint, style: AppText.metaSmall),
                                        ],
                                      ),
                                    ),
                                    NxToggle(
                                      label: 'Subtitles',
                                      value: _subs,
                                      onChanged: (v) => setState(() => _subs = v),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(child: Text('${_noun.toUpperCase()}S', style: AppText.sectionLabel)),
                            TextButton(
                              onPressed: entries.length < 2 ? null : _pickRange,
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.lime,
                                minimumSize: const Size(44, 44),
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                              ),
                              child: const Text('Range'),
                            ),
                            TextButton(
                              onPressed: visible.isEmpty
                                  ? null
                                  : () => setState(() {
                                        if (allVisible) {
                                          _selected.removeAll(visible);
                                        } else {
                                          _selected.addAll(visible);
                                        }
                                      }),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.lime,
                                minimumSize: const Size(44, 44),
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                              ),
                              child: Text(allVisible ? (searching ? 'Clear shown' : 'Clear all') : (searching ? 'Select shown' : 'Select all')),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        _SearchBox(
                          controller: _searchC,
                          focusNode: _searchFocus,
                          hint: 'Search ${entries.length} loaded ${_noun}s',
                          onChanged: (v) => setState(() => _query = v),
                          onClear: () => setState(() {
                            _searchC.clear();
                            _query = '';
                          }),
                        ),
                        if (searching) ...[
                          const SizedBox(height: 8),
                          Text(
                            '${visible.length} match${visible.length == 1 ? '' : 'es'}',
                            style: AppText.metaSmall,
                          ),
                          if (_canLoadMore) ...[
                            const SizedBox(height: 8),
                            // Said in a visible box (not in small grey text): more videos exist that this search has not seen.
                            Container(
                              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                              decoration: BoxDecoration(
                                color: AppColors.limeSoft,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.limeBorder),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.info_outline_rounded, color: AppColors.lime, size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Searching the ${entries.length} loaded ${_noun}s only. Load more ${_noun}s to search further.',
                                      style: AppText.meta,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                ),
                if (visible.isEmpty)
                  SliverToBoxAdapter(
                    child: NxEmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'No $_noun matches your search',
                      subtitle: 'Try another word. Only the ${_noun}s that are loaded are searched.',
                      aboveHeight: 100000, // inside a list: the block keeps its own 300 px height
                    ),
                  )
                else
                  // Only the rows on screen are built (a list can have hundreds). The decoration
                  // draws the same rounded card the rows used to sit in.
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    sliver: DecoratedSliver(
                      decoration: _rowsCardDecoration(),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, v) {
                            final i = visible[v];
                            return _PlaylistRow(
                              key: ValueKey<int>(i),
                              index: i,
                              noun: _noun,
                              entry: entries[i],
                              selected: _selected.contains(i),
                              isFirst: v == 0,
                              isLast: v == visible.length - 1,
                              formatLabel: _isAudio ? null : _itemFormat[i]?.label,
                              onFormat: _isAudio ? null : () => _chooseItemFormat(i),
                              onTap: () => setState(() {
                                _selected.contains(i) ? _selected.remove(i) : _selected.add(i);
                              }),
                            );
                          },
                          childCount: visible.length,
                          findChildIndexCallback: (key) {
                            if (key is! ValueKey<int>) return null;
                            final pos = rowPosition[key.value];
                            return pos;
                          },
                        ),
                      ),
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_canLoadMore) ...[
                          const SizedBox(height: 14),
                          Center(
                            child: OutlinedButton(
                              onPressed: _loadingMore ? null : _loadMore,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.lime,
                                minimumSize: const Size(200, 48),
                                side: BorderSide(color: AppColors.limeBorder),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card)),
                              ),
                              child: _loadingMore
                                  ? SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.lime),
                                    )
                                  : Text('Load next $kPlaylistLimit ${_noun}s'),
                            ),
                          ),
                        ],
                      ],
                    ),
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
                      ? 'Choose ${_noun}s above, or tap "Select all"'
                      : '$n of ${entries.length}${_canLoadMore ? '+' : ''} ${_noun}s · ${_isAudio ? 'Audio · ' : ''}${_options[_choice].label}'
                          '${custom > 0 ? ' · $custom with own quality' : ''}',
                  style: AppText.metaSmall,
                  textAlign: TextAlign.center,
                ),
                if (n > 0) ...[
                  const SizedBox(height: 2),
                  // The size is shown here, before the button, not only in a question afterwards.
                  Text(
                    _playlistSizeLine(n),
                    style: AppText.metaSmall.copyWith(fontSize: AppText.small),
                    textAlign: TextAlign.center,
                  ),
                ],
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
      ),
    );
  }
}

/// The look of [NxCard] (solid surface, thin border, radius 24) for the playlist rows, which
/// are slivers and so cannot sit inside a card widget.
BoxDecoration _rowsCardDecoration() {
  final r = BorderRadius.circular(AppRadius.card);
  if (NxGlass.liquid) {
    return BoxDecoration(
      borderRadius: r,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.glassTop, AppColors.glassBottom],
      ),
      border: Border.all(color: AppColors.border),
    );
  }
  return BoxDecoration(color: AppColors.surface, borderRadius: r, border: Border.all(color: AppColors.border));
}

class _PlaylistRow extends StatelessWidget {
  const _PlaylistRow({
    super.key,
    required this.index,
    required this.noun,
    required this.entry,
    required this.selected,
    required this.isFirst,
    required this.isLast,
    required this.onTap,
    this.formatLabel,
    this.onFormat,
  });

  /// Position in the loaded list (0-based); shown as "#n" so a range is easy to pick.
  final int index;

  /// "video" or "track", for the screen reader.
  final String noun;
  final PlaylistEntry entry;
  final bool selected;

  /// First / last shown row: its touch ripple follows the rounded corners of the card.
  final bool isFirst;
  final bool isLast;
  final VoidCallback onTap;

  /// The quality chosen for this video alone, if any.
  final String? formatLabel;

  /// Opens the per-video quality choice. null (Audio mode) hides the button.
  final VoidCallback? onFormat;

  @override
  Widget build(BuildContext context) {
    final meta = [
      '#${index + 1}',
      if (entry.duration != null) formatDuration(entry.duration!),
    ].join(' · ');
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      decoration: BoxDecoration(
        border: isLast ? null : Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: NxRowSemantics(
              button: true,
              selected: selected,
              label: '${noun[0].toUpperCase()}${noun.substring(1)} ${index + 1}: ${entry.title}',
              excludeSemantics: true,
              child: InkWell(
                borderRadius: BorderRadius.only(
                  topLeft: isFirst ? const Radius.circular(AppRadius.card) : Radius.zero,
                  bottomLeft: isLast ? const Radius.circular(AppRadius.card) : Radius.zero,
                  topRight: isFirst && onFormat == null ? const Radius.circular(AppRadius.card) : Radius.zero,
                  bottomRight: isLast && onFormat == null ? const Radius.circular(AppRadius.card) : Radius.zero,
                ),
                onTap: onTap,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(14, 10, onFormat == null ? 14 : 0, 10),
                  child: Row(
                    children: [
                      NxSelectMark(selected: selected),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.title,
                              style: AppText.body.copyWith(fontSize: AppText.base, color: selected ? AppColors.text : AppColors.muted),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(text: meta),
                                  if (formatLabel != null)
                                    TextSpan(text: ' · $formatLabel', style: TextStyle(color: AppColors.lime)),
                                ],
                              ),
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
              ),
            ),
          ),
          if (onFormat != null)
            IconButton(
              tooltip: 'Quality for this video',
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              padding: EdgeInsets.zero,
              icon: Icon(Icons.tune_rounded, color: formatLabel != null ? AppColors.lime : AppColors.muted, size: 20),
              onPressed: onFormat,
            ),
        ],
      ),
    );
  }
}

/// The playlist search field: the shared [NxSearchField] (the same field as Library and "more sites").
class _SearchBox extends StatelessWidget {
  const _SearchBox({
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return NxSearchField(
      controller: controller,
      focusNode: focusNode,
      hint: hint,
      clearTooltip: 'Clear',
      onChanged: onChanged,
      onClear: onClear,
    );
  }
}

/// What is wrong with the two numbers typed in the range popup, in words for the person, or null when
/// both are whole numbers inside 1..[count]. (A reversed pair is fine: the popup turns it around.)
String? rangeInputError(String from, String to, int count) {
  final a = int.tryParse(from.trim());
  final b = int.tryParse(to.trim());
  if (a == null || b == null) return 'Enter both numbers.';
  if (a < 1 || b < 1 || a > count || b > count) return 'Use numbers from 1 to $count.';
  return null;
}

/// "From # to #" popup. Pops with the 1-based, inclusive range.
class _RangeDialog extends StatefulWidget {
  const _RangeDialog({required this.count, required this.noun, this.searching = false});

  final int count;

  /// "video" or "track".
  final String noun;

  /// A search is active: the numbers still mean the place in the whole loaded list, not in the matches.
  final bool searching;

  @override
  State<_RangeDialog> createState() => _RangeDialogState();
}

class _RangeDialogState extends State<_RangeDialog> {
  late final TextEditingController _from = TextEditingController(text: '1');
  late final TextEditingController _to = TextEditingController(text: '${widget.count}');

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  /// Both numbers must be inside the list; a reversed range is turned around.
  (int, int)? get _range {
    final a = int.tryParse(_from.text.trim());
    final b = int.tryParse(_to.text.trim());
    if (a == null || b == null) return null;
    if (a < 1 || b < 1 || a > widget.count || b > widget.count) return null;
    return (a < b ? a : b, a < b ? b : a);
  }

  /// Why the button is off, shown under the fields (null = the range is fine).
  String? get _error => rangeInputError(_from.text, _to.text, widget.count);

  Widget _field(String label, TextEditingController c) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.metaSmall),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: AppColors.field,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: AppColors.border),
            ),
            child: TextField(
              controller: c,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: AppText.body,
              cursorColor: AppColors.lime,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = _range;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Select a range', style: AppText.itemTitle),
          const SizedBox(height: 6),
          Text(
              'Use the # numbers shown on the ${widget.noun}s (1 to ${widget.count}). Only these ${widget.noun}s stay selected.'
              '${widget.searching ? ' The numbers count the whole loaded list, not only the search matches.' : ''}',
              style: AppText.metaSmall),
          const SizedBox(height: 14),
          Row(
            children: [
              _field('From #', _from),
              const SizedBox(width: 12),
              _field('To #', _to),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: AppText.metaSmall.copyWith(color: AppColors.error)),
          ],
          const SizedBox(height: 16),
          NxButton(
            label: r == null ? 'Select' : 'Select ${r.$2 - r.$1 + 1} ${widget.noun}${r.$2 == r.$1 ? '' : 's'} (#${r.$1} – #${r.$2})',
            onPressed: r == null ? null : () => Navigator.of(context).pop(r),
          ),
        ],
      ),
    );
  }
}

/// What the person chose in [_ItemFormatSheet]. [option] null = "use the playlist setting".
class _ItemPick {
  const _ItemPick(this.option);

  final FormatOption? option;
}

/// Popup for one video: reads its real formats on demand and lets the person pick one.
class _ItemFormatSheet extends StatefulWidget {
  const _ItemFormatSheet({
    required this.title,
    required this.current,
    required this.defaultLabel,
    required this.load,
  });

  final String title;
  final FormatOption? current;
  final String defaultLabel;
  final Future<MediaInfo> Function(bool refresh) load;

  @override
  State<_ItemFormatSheet> createState() => _ItemFormatSheetState();
}

class _ItemFormatSheetState extends State<_ItemFormatSheet> {
  late Future<MediaInfo> _future = widget.load(false);

  void _reload() => setState(() => _future = widget.load(true));

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
          child: Text('Quality for this video', style: AppText.itemTitle),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Text(widget.title, style: AppText.metaSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
        FutureBuilder<MediaInfo>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Column(
                  children: [
                    Semantics(
                      label: 'Reading the formats of this video',
                      liveRegion: true,
                      child: const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
                    ),
                    const SizedBox(height: 8),
                    // Reading can take up to a minute; the person can leave without waiting.
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(foregroundColor: AppColors.lime, minimumSize: const Size(44, 44)),
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
              );
            }
            if (snap.hasError) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(friendlyError(snap.error!), style: AppText.meta.copyWith(color: AppColors.error)),
                    const SizedBox(height: 12),
                    NxButton(label: 'Try again', onPressed: _reload),
                  ],
                ),
              );
            }
            final opts = snap.data!.optionsFor(MediaKind.video);
            final cur = widget.current;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                NxRadioRow(
                  label: 'Playlist setting · ${widget.defaultLabel}',
                  selected: cur == null,
                  onTap: () => Navigator.of(context).pop(const _ItemPick(null)),
                ),
                for (var i = 0; i < opts.length; i++)
                  NxRadioRow(
                    label: (opts[i].sizeBytes ?? 0) > 0 ? '${opts[i].label} · ≈ ${formatBytes(opts[i].sizeBytes!)}' : opts[i].label,
                    tag: opts[i].tag,
                    // By height (one row per height), not by the visible text.
                    selected: cur != null && cur.height == opts[i].height,
                    showDivider: i < opts.length - 1,
                    onTap: () => Navigator.of(context).pop(_ItemPick(opts[i])),
                  ),
                Center(
                  child: TextButton.icon(
                    onPressed: _reload,
                    style: TextButton.styleFrom(foregroundColor: AppColors.lime, minimumSize: const Size(44, 44)),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Refresh formats'),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// One extra line inside the subtitles card: a title and something on the right.
class _SubtitleRow extends StatelessWidget {
  const _SubtitleRow({required this.title, required this.trailing, required this.onTap, this.toggled});

  final String title;
  final Widget trailing;
  final VoidCallback onTap;

  /// Not null = the row is a switch: a screen reader hears one switch with this state.
  final bool? toggled;

  @override
  Widget build(BuildContext context) {
    final row = InkWell(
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
    final on = toggled;
    if (on == null) return row;
    return NxRowSemantics(button: null, label: title, toggled: on, onTap: onTap, excludeSemantics: true, child: row);
  }
}
