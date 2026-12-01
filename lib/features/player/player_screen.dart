import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/messenger.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/formatters.dart';
import '../../data/engine/engine_channel.dart';
import '../../shared/widgets/nx_glass.dart';
import '../../shared/widgets/widgets.dart';
import 'open_media.dart';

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
  bool _controlsVisible = true;
  Timer? _hideTimer;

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
      if (mounted) setState(() => _error = e);
    }
  }

  void _toggleControls() {
    setState(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) _scheduleHide();
  }

  /// Hides the controls a few seconds after playback starts (video only).
  void _scheduleHide() {
    _hideTimer?.cancel();
    final c = _controller;
    if (c == null || widget.args.isAudio || !c.value.isPlaying) return;
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && (_controller?.value.isPlaying ?? false)) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  void _togglePlay() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isPlaying) {
      unawaited(c.pause());
      _hideTimer?.cancel();
      setState(() => _controlsVisible = true);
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

  TextStyle get _timeStyle => AppText.metaSmall.copyWith(color: Colors.white);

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
            child: Center(child: _surface(args, c, ready)),
          ),
          Positioned.fill(
            child: ExcludeSemantics(
              excluding: !showControls,
              child: IgnorePointer(
                ignoring: !showControls,
                child: AnimatedOpacity(
                  opacity: showControls ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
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
    return NxGlass(
      radius: 28,
      blur: 12,
      tint: NxGlass.overMedia,
      padding: const EdgeInsets.all(14),
      child: SizedBox(
        width: 28,
        height: 28,
        child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.limeBright),
      ),
    );
  }

  Widget _audioCover(PlayerArgs args) {
    final side = (MediaQuery.sizeOf(context).shortestSide * 0.45).clamp(120.0, 260.0).toDouble();
    return NxThumb(
      width: side,
      height: side,
      kind: args.kind,
      radius: 20,
      url: args.thumbnailUrl,
      icon: Icons.music_note_rounded,
    );
  }

  Widget _errorView() {
    return Padding(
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
          const SizedBox(height: 16),
          NxButton(label: 'Open with another app', expand: false, onPressed: _openExternal),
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
          radius: 24,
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
          radius: 28,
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
                      Text(formatDuration(Duration(milliseconds: posMs.round())), style: _timeStyle),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: AppColors.lime,
                            inactiveTrackColor: Colors.white24,
                            thumbColor: AppColors.lime,
                            overlayColor: AppColors.limeSoft,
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
                      Text(formatDuration(v.duration), style: _timeStyle),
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
