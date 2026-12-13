import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/layout.dart';
import '../../core/messenger.dart';
import '../../core/motion.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/thumb_cache.dart';
import '../../data/engine/engine_channel.dart';
import '../../data/repositories/prefs.dart';
import '../../shared/widgets/nx_glass.dart';
import '../../shared/widgets/widgets.dart';
import 'open_media.dart';

/// Why a file did not open, in plain words. [fileMissing] = the saved file is gone. video_player gives
/// no error codes, so the format case is a best guess from its message; anything else gets the general line.
String playerErrorReason(Object? error, {required bool fileMissing}) {
  if (fileMissing) return 'The file is not there any more. It may have been moved or deleted.';
  final text = (error is PlatformException ? '${error.code} ${error.message}' : '$error').toLowerCase();
  if (text.contains('unsupported') || text.contains('decoder') || text.contains('codec') || text.contains('format')) {
    return 'Android cannot play this format inside Nexbyte. Another app may be able to.';
  }
  return 'The player could not open this file. It may be damaged, or in a format Android cannot play here.';
}

/// Built-in player for saved videos and audio. Tap the picture to show or hide the controls
/// (they stay visible for audio and when a screen reader is on). If a file cannot be played
/// here, it can be opened in another app.
class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({super.key, required this.args});

  final PlayerArgs args;

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  Object? _error;
  String? _errorReason;
  bool _controlsVisible = true;
  Timer? _hideTimer;

  /// A finger is held on the picture: the controls stay until it is lifted.
  bool _holding = false;

  /// Video only: the system bars are hidden while the controls are.
  bool _immersive = false;

  /// The "tap to show controls" hint, shown once (the first time the controls hide by themselves).
  bool _showHint = false;
  Timer? _hintTimer;
  static const _hintSeenKey = 'player_hint_seen';

  /// The audio cover being fetched (only when it is not on the phone yet).
  Future<File?>? _coverFuture;

  /// Position (in milliseconds) while the seek bar is being dragged.
  double? _dragMs;

  late final EngineChannel _engine;

  @override
  void initState() {
    super.initState();
    _engine = ref.read(engineProvider);
    WidgetsBinding.instance.addObserver(this);
    _quiet(_engine.setKeepScreenOn(true)); // the screen stays on while something plays
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hideTimer?.cancel();
    _hintTimer?.cancel();
    if (_immersive) _quiet(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    _quiet(_engine.setKeepScreenOn(false));
    final c = _controller;
    if (c != null) unawaited(c.dispose());
    super.dispose();
  }

  /// Playback stops when the app goes to the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _controller;
    if (state == AppLifecycleState.paused && c != null && c.value.isInitialized) {
      unawaited(c.pause());
    }
  }

  void _quiet(Future<void> f) => unawaited(f.catchError((_) {}));

  VideoPlayerController _create() {
    final raw = widget.args.uri;
    final uri = Uri.parse(raw);
    if (uri.scheme.isEmpty) return VideoPlayerController.file(File(raw));
    if (uri.scheme == 'file') return VideoPlayerController.file(File.fromUri(uri));
    return VideoPlayerController.contentUri(uri);
  }

  Future<void> _start() async {
    final c = _create();
    _controller = c;
    try {
      await c.initialize();
      if (!mounted) return;
      await c.play();
      if (!mounted) return;
      setState(() {});
      _scheduleHide();
    } catch (e) {
      final missing = await _isMissing();
      if (!mounted) return;
      _setImmersive(false);
      setState(() {
        _error = e;
        _errorReason = playerErrorReason(e, fileMissing: missing);
      });
    }
  }

  /// True when the saved file is no longer there (so the error can say so). Unknown counts as "there".
  Future<bool> _isMissing() async {
    try {
      final raw = widget.args.uri;
      final u = Uri.tryParse(raw);
      final path = (u == null || u.scheme.isEmpty) ? raw : (u.scheme == 'file' ? u.toFilePath() : '');
      return !(await _engine.fileExists(raw, path));
    } catch (_) {
      return false;
    }
  }

  /// Hides the status and navigation bars while a video plays with its controls hidden.
  void _setImmersive(bool on) {
    if (widget.args.isAudio || _immersive == on) return;
    if (on && MediaQuery.accessibleNavigationOf(context)) return;
    _immersive = on;
    _quiet(SystemChrome.setEnabledSystemUIMode(on ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge));
  }

  void _setControls(bool visible) {
    setState(() {
      _controlsVisible = visible;
      if (visible) _showHint = false;
    });
    _setImmersive(!visible);
  }

  void _toggleControls() {
    _setControls(!_controlsVisible);
    if (_controlsVisible) _scheduleHide();
  }

  /// The first time the controls disappear by themselves, say once how to bring them back.
  void _maybeShowHint() {
    if (widget.args.isAudio) return;
    try {
      final prefs = ref.read(sharedPrefsProvider);
      if (prefs.getBool(_hintSeenKey) ?? false) return;
      unawaited(prefs.setBool(_hintSeenKey, true));
    } catch (_) {
      return; // no preferences: no hint
    }
    setState(() => _showHint = true);
    _hintTimer?.cancel();
    _hintTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _showHint = false);
    });
  }

  /// Hides the controls a few seconds after playback starts (video only).
  void _scheduleHide() {
    _hideTimer?.cancel();
    final c = _controller;
    if (c == null || widget.args.isAudio || !c.value.isPlaying || _holding) return;
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && !_holding && (_controller?.value.isPlaying ?? false)) {
        _setControls(false);
        _maybeShowHint();
      }
    });
  }

  void _togglePlay() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isPlaying) {
      unawaited(c.pause());
      _hideTimer?.cancel();
      _setControls(true);
    } else {
      final total = c.value.duration;
      if (total > Duration.zero && c.value.position >= total) {
        unawaited(c.seekTo(Duration.zero)); // finished: play again from the start
      }
      unawaited(c.play());
      _scheduleHide();
    }
  }

  void _skip(int seconds) {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final total = c.value.duration;
    var target = c.value.position + Duration(seconds: seconds);
    if (target < Duration.zero) target = Duration.zero;
    if (target > total) target = total;
    unawaited(c.seekTo(target));
    _scheduleHide();
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/library');
    }
  }

  Future<void> _openExternal() async {
    final c = _controller;
    if (c != null && c.value.isInitialized) unawaited(c.pause());
    try {
      await _engine.openFile(widget.args.uri, widget.args.mime);
    } catch (_) {
      showToast('No app can open this file');
    }
  }

  /// The player is black in both themes, so everything on it uses the dark palette.
  static const _dark = AppPalette.dark;

  TextStyle get _timeStyle => AppText.metaSmall.copyWith(color: Colors.white);

  /// A time next to the seek bar. It may take up to about a fifth of the width and shrinks past that,
  /// so a large system font never pushes the bar off the screen.
  Widget _time(String text) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.22),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, style: _timeStyle, maxLines: 1),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final args = widget.args;
    final c = _controller;
    final ready = c != null && _error == null && c.value.isInitialized;
    // Audio, a file that cannot be played and screen-reader users always see the controls.
    final pinned = args.isAudio || !ready || MediaQuery.accessibleNavigationOf(context);
    final showControls = pinned || _controlsVisible;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light, // white status bar icons on the black player
      child: Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: pinned ? null : _toggleControls,
            // Holding a finger on the picture keeps the controls on screen until it is lifted.
            onLongPressStart: pinned
                ? null
                : (_) {
                    _holding = true;
                    _hideTimer?.cancel();
                    if (!_controlsVisible) _setControls(true);
                  },
            onLongPressEnd: pinned
                ? null
                : (_) {
                    _holding = false;
                    _scheduleHide();
                  },
            onLongPressCancel: pinned
                ? null
                : () {
                    _holding = false;
                    _scheduleHide();
                  },
            child: Center(child: _surface(args, c, ready)),
          ),
          Positioned.fill(
            child: ExcludeSemantics(
              excluding: !showControls,
              child: IgnorePointer(
                ignoring: !showControls,
                child: AnimatedOpacity(
                  opacity: showControls ? 1 : 0,
                  duration: nxMotion(context, 200),
                  // The bars keep a readable width on tablets and in landscape; the picture stays full size.
                  child: NxContentFrame(
                    child: Column(
                      children: [
                        _topBar(args),
                        const Spacer(),
                        if (ready) _bottomBar(c),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_showHint)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 28),
                  child: Center(
                    child: IgnorePointer(
                      child: Semantics(
                        liveRegion: true,
                        label: 'Tap the picture to show the controls',
                        child: ExcludeSemantics(
                          child: NxGlass(
                            radius: 22,
                            blur: 12,
                            tint: NxGlass.overMedia,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            child: Text('Tap the picture to show controls', style: AppText.meta.copyWith(color: Colors.white)),
                          ),
                        ),
                      ),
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

  Widget _surface(PlayerArgs args, VideoPlayerController? c, bool ready) {
    if (_error != null) return _errorView();
    if (!ready || c == null) return _spinner();
    if (args.isAudio) return _audioCover(args);
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: c,
      builder: (context, v, _) => Stack(
        alignment: Alignment.center,
        children: [
          AspectRatio(
            aspectRatio: v.aspectRatio > 0 ? v.aspectRatio : 16 / 9,
            child: VideoPlayer(c),
          ),
          if (v.isBuffering) _spinner(),
        ],
      ),
    );
  }

  /// Loading / buffering: a small glass puck instead of a bare spinner.
  Widget _spinner() {
    return const NxGlass(
      radius: AppRadius.sheet,
      blur: 12,
      tint: NxGlass.overMedia,
      padding: EdgeInsets.all(14),
      child: SizedBox(
        width: 28,
        height: 28,
        child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.limeBright),
      ),
    );
  }

  /// The cover of an audio file. The picture comes from the phone's thumbnail copy; when there is none
  /// (no cover, or it was never saved and there is no internet) a large note on a card stands in,
  /// not the small icon of a list row.
  Widget _audioCover(PlayerArgs args) {
    final side = (MediaQuery.sizeOf(context).shortestSide * 0.45).clamp(120.0, 260.0).toDouble();
    final fallback = ExcludeSemantics(
      child: Container(
        width: side,
        height: side,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _dark.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _dark.border),
        ),
        child: Icon(Icons.music_note_rounded, size: side * 0.4, color: _dark.muted),
      ),
    );
    final url = args.thumbnailUrl;
    if (url == null || url.isEmpty) return fallback;
    Widget thumb() => NxThumb(
          width: side,
          height: side,
          kind: args.kind,
          radius: 20,
          url: url,
          icon: Icons.music_note_rounded,
        );
    if (ThumbCache.peek(url) != null) return thumb();
    return FutureBuilder<File?>(
      future: _coverFuture ??= ThumbCache.get(url),
      builder: (context, snap) => snap.data == null ? fallback : thumb(),
    );
  }

  Widget _errorView() {
    // Scrolls, so it still fits when the phone is on its side or the font is large.
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded, color: Colors.white70, size: 40),
          const SizedBox(height: 12),
          Text(
            'This file cannot be played here.',
            style: AppText.body.copyWith(color: Colors.white),
            textAlign: TextAlign.center,
          ),
          if (_errorReason != null) ...[
            const SizedBox(height: 8),
            Text(
              _errorReason!,
              style: AppText.meta.copyWith(color: Colors.white70),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 16),
          NxButton(label: 'Open with another app', expand: false, palette: _dark, onPressed: _openExternal),
          const SizedBox(height: 4),
          TextButton(
            onPressed: _close,
            style: TextButton.styleFrom(foregroundColor: _dark.lime, minimumSize: const Size(44, 44)),
            child: const Text('Back to Library'),
          ),
        ],
      ),
    );
  }

  Widget _topBar(PlayerArgs args) {
    // A floating glass pill over the picture (darker tint, so white text stays readable).
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: NxGlass(
          radius: AppRadius.card,
          blur: 16,
          lifted: true,
          tint: NxGlass.overMedia,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Back',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                onPressed: _close,
              ),
              Expanded(
                child: Text(
                  args.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.bodyStrong.copyWith(color: Colors.white),
                ),
              ),
              IconButton(
                tooltip: 'Open with another app',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.open_in_new_rounded, color: Colors.white),
                onPressed: _openExternal,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomBar(VideoPlayerController c) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: NxGlass(
          radius: AppRadius.sheet,
          blur: 16,
          lifted: true,
          shadowDy: -4,
          tint: NxGlass.overMedia,
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
          child: ValueListenableBuilder<VideoPlayerValue>(
            valueListenable: c,
            builder: (context, v, _) {
              final totalMs = v.duration.inMilliseconds;
              final maxMs = totalMs <= 0 ? 1.0 : totalMs.toDouble();
              final posMs = (_dragMs ?? v.position.inMilliseconds.toDouble()).clamp(0.0, maxMs).toDouble();
              final ended = totalMs > 0 && v.position.inMilliseconds >= totalMs && !v.isPlaying;
              final playLabel = ended ? 'Play again' : (v.isPlaying ? 'Pause' : 'Play');
              final playIcon = ended
                  ? Icons.replay_circle_filled_rounded
                  : (v.isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      _time(formatDuration(Duration(milliseconds: posMs.round()))),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: _dark.lime,
                            inactiveTrackColor: Colors.white24,
                            thumbColor: _dark.lime,
                            overlayColor: _dark.limeSoft,
                            trackHeight: 3,
                          ),
                          child: Slider(
                            value: posMs,
                            max: maxMs,
                            semanticFormatterCallback: (x) =>
                                '${formatDuration(Duration(milliseconds: x.round()))} of ${formatDuration(v.duration)}',
                            onChangeStart: (_) => _hideTimer?.cancel(),
                            onChanged: (x) => setState(() => _dragMs = x),
                            onChangeEnd: (x) {
                              unawaited(c.seekTo(Duration(milliseconds: x.round())));
                              setState(() => _dragMs = null);
                              _scheduleHide();
                            },
                          ),
                        ),
                      ),
                      _time(formatDuration(v.duration)),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Back 10 seconds',
                        iconSize: 32,
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        icon: const Icon(Icons.replay_10_rounded, color: Colors.white),
                        onPressed: () => _skip(-10),
                      ),
                      const SizedBox(width: 16),
                      IconButton(
                        tooltip: playLabel,
                        iconSize: 56,
                        constraints: const BoxConstraints(minWidth: 64, minHeight: 64),
                        icon: Icon(playIcon, color: Colors.white),
                        onPressed: _togglePlay,
                      ),
                      const SizedBox(width: 16),
                      IconButton(
                        tooltip: 'Forward 10 seconds',
                        iconSize: 32,
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        icon: const Icon(Icons.forward_10_rounded, color: Colors.white),
                        onPressed: () => _skip(10),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
