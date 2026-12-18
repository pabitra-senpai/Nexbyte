import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/local_thumbs.dart';
import '../../core/utils/thumb_cache.dart';
import '../../data/models/media_models.dart';
import 'nx_shimmer.dart';

IconData kindIcon(MediaKind kind) => switch (kind) {
      MediaKind.video => Icons.play_arrow_rounded,
      MediaKind.audio => Icons.music_note_rounded,
      MediaKind.image => Icons.image_outlined,
    };

/// The preview sides (pixels on the saved file) the phone can be asked for, smallest first.
const List<int> kThumbPreviewSteps = [256, 384, 512, 768, 1024];

const int kThumbPreviewMin = 256;
const int kThumbPreviewMax = 1024;

/// Preview side (pixels) to ask for a tile whose longer side is [longSide] dp on a [dpr] screen.
///
/// A row of 60-68 dp keeps the old 256 px preview (so it stays as light as before); a larger
/// tile (a Recent card, the player's cover, a download's picture) gets a larger preview instead
/// of that same 256 px one stretched over it, which looked soft on a sharp screen.
/// The answer is rounded up to one of [kThumbPreviewSteps], so neighbouring tile sizes share
/// one preview and a saved picture is not decoded again for a few pixels more.
int thumbPreviewSize(double longSide, double dpr) {
  if (!longSide.isFinite || longSide <= 0 || !dpr.isFinite || dpr <= 0) return kThumbPreviewMin;
  // A little headroom: BoxFit.cover crops, so the picture is drawn a bit wider than the tile.
  final px = longSide * dpr * 1.1;
  for (final step in kThumbPreviewSteps) {
    if (px <= step) return step;
  }
  return kThumbPreviewMax;
}

/// Thumbnail with an icon fallback (used when there is no URL or it cannot be loaded).
/// The picture is saved on the phone (see [ThumbCache]), so it also shows without internet.
class NxThumb extends StatefulWidget {
  const NxThumb({
    super.key,
    required this.width,
    required this.height,
    required this.kind,
    this.radius = 12,
    this.url,
    this.icon,
    this.localUri,
    this.localPath = '',
  });

  final double width;
  final double height;
  final double radius;
  final MediaKind kind;
  final String? url;

  /// Shown instead of the icon of [kind] (for example the subtitles icon).
  final IconData? icon;

  /// The saved file (Library, Home). For a PICTURE this is what is shown: a preview made from
  /// the file itself, never a web address, so a card can only ever show its own picture.
  final String? localUri;
  final String localPath;

  bool get _fromFile => kind == MediaKind.image && ((localUri ?? '').isNotEmpty || localPath.isNotEmpty);

  @override
  State<NxThumb> createState() => _NxThumbState();
}

class _NxThumbState extends State<NxThumb> {
  Future<dynamic>? _future;
  int _preview = kThumbPreviewMin;

  // A picture that could not be loaded (no internet, a slow link) is tried again by itself:
  // after a short wait, and at once when the connection comes back. Before, the first failure
  // kept the icon until the screen was rebuilt from scratch.
  static const _retryDelays = [Duration(seconds: 3), Duration(seconds: 8), Duration(seconds: 20)];
  Timer? _retryTimer;
  int _attempt = 0;

  @override
  void initState() {
    super.initState();
    ThumbCache.retryTick.addListener(_onRetryTick);
    // A saved picture waits for didChangeDependencies, where the screen's pixel ratio is known.
    if (!widget._fromFile) _future = _track(_resolve());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget._fromFile) return;
    final size = _targetPreview();
    if (_future == null || size != _preview) {
      _preview = size;
      _future = _track(_resolve());
    }
  }

  /// The preview side this tile asks for, from its own size and the screen's pixel ratio.
  int _targetPreview() {
    final dpr = MediaQuery.maybeOf(context)?.devicePixelRatio ?? 1.0;
    final side = widget.width > widget.height ? widget.width : widget.height;
    return thumbPreviewSize(side, dpr);
  }

  @override
  void dispose() {
    ThumbCache.retryTick.removeListener(_onRetryTick);
    _retryTimer?.cancel();
    super.dispose();
  }

  /// Watches a web thumbnail; when it fails, schedules another try.
  Future<dynamic> _track(Future<dynamic> f) {
    if (widget._fromFile) return f;
    final u = widget.url;
    if (u == null || u.isEmpty) return f;
    return f.then((v) {
      if (v == null) _scheduleRetry(u);
      return v;
    });
  }

  void _scheduleRetry(String u) {
    if (!mounted || _attempt >= _retryDelays.length) return;
    _retryTimer?.cancel();
    _retryTimer = Timer(_retryDelays[_attempt++], () => _retry(u));
  }

  void _retry(String u) {
    if (!mounted || widget.url != u || ThumbCache.peek(u) != null) return;
    setState(() => _future = _track(ThumbCache.get(u)));
  }

  void _onRetryTick() {
    final u = widget.url;
    if (u == null || u.isEmpty || widget._fromFile || ThumbCache.peek(u) != null) return;
    _retryTimer?.cancel();
    _attempt = 0;
    _retry(u);
  }

  @override
  void didUpdateWidget(NxThumb old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url || old.localUri != widget.localUri || old.localPath != widget.localPath) {
      _retryTimer?.cancel();
      _attempt = 0;
      if (widget._fromFile) _preview = _targetPreview();
      _future = _track(_resolve());
    } else if (widget._fromFile) {
      final size = _targetPreview();
      if (size != _preview) {
        _preview = size;
        _future = _track(_resolve());
      }
    }
  }

  Future<dynamic> _resolve() {
    if (widget._fromFile) return LocalThumbs.get(widget.localUri ?? '', widget.localPath, size: _preview);
    final u = widget.url;
    if (u == null || u.isEmpty) return Future.value(null);
    return ThumbCache.get(u);
  }

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: AppColors.bg,
      alignment: Alignment.center,
      child: Icon(widget.icon ?? kindIcon(widget.kind), size: 22, color: AppColors.muted),
    );

    final u = widget.url;
    Widget content;
    if (widget._fromFile) {
      final uri = widget.localUri ?? '';
      final ready = LocalThumbs.peek(uri, widget.localPath, _preview);
      content = ready != null
          ? _bytes(ready, placeholder)
          : FutureBuilder<dynamic>(
              key: ValueKey('f|$uri|${widget.localPath}|$_preview'),
              future: _future,
              builder: (context, snap) {
                final data = snap.data;
                return data is Uint8List ? _bytes(data, placeholder) : placeholder;
              },
            );
    } else if (u == null || u.isEmpty) {
      content = placeholder;
    } else {
      final ready = ThumbCache.peek(u);
      if (ready != null) {
        content = _image(ready, placeholder);
      } else {
        content = FutureBuilder<dynamic>(
          key: ValueKey('u|$u'),
          future: _future,
          builder: (context, snap) {
            final file = snap.data;
            if (file != null) return _image(file, placeholder);
            // Still loading: the same tile with a light sweeping over it (a skeleton). When the
            // picture could not be loaded the plain icon is left, until the next try.
            return snap.connectionState == ConnectionState.done ? placeholder : NxShimmer(child: placeholder);
          },
        );
      }
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: SizedBox(width: widget.width, height: widget.height, child: content),
    );
  }

  /// Decodes the picture at about the size it is shown (with some room to spare), not at its
  /// full size: a 1280 px thumbnail in a 56 dp tile used to be decoded whole.
  Widget _image(dynamic file, Widget placeholder) {
    final dpr = MediaQuery.maybeOf(context)?.devicePixelRatio ?? 1.0;
    final longSide = widget.width > widget.height ? widget.width : widget.height;
    return Image.file(
      file,
      // A different file is a different widget, so a card can never keep showing the previous
      // picture while the new one loads (gaplessPlayback only bridges the SAME file).
      key: ValueKey(file.path),
      fit: BoxFit.cover,
      gaplessPlayback: true,
      cacheWidth: longSide.isFinite && longSide > 0 ? (longSide * dpr * 1.5).ceil() : null,
      errorBuilder: (_, __, ___) => placeholder,
    );
  }

  /// A preview made from the saved file (see [LocalThumbs]).
  Widget _bytes(Uint8List bytes, Widget placeholder) {
    // The preview can be larger than the tile (see [thumbPreviewSize]): decode it at about the
    // size it is drawn, not whole, so a big preview in a row does not hold a big bitmap.
    final dpr = MediaQuery.maybeOf(context)?.devicePixelRatio ?? 1.0;
    final longSide = widget.width > widget.height ? widget.width : widget.height;
    return Image.memory(
      bytes,
      key: ValueKey(Object.hash(widget.localUri, widget.localPath, _preview, bytes.length)),
      fit: BoxFit.cover,
      gaplessPlayback: false,
      cacheWidth: longSide.isFinite && longSide > 0 ? (longSide * dpr * 1.5).ceil() : null,
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}
