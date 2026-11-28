import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/thumb_cache.dart';
import '../../data/models/media_models.dart';

IconData kindIcon(MediaKind kind) => switch (kind) {
      MediaKind.video => Icons.play_arrow_rounded,
      MediaKind.audio => Icons.music_note_rounded,
      MediaKind.image => Icons.image_outlined,
    };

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
  });

  final double width;
  final double height;
  final double radius;
  final MediaKind kind;
  final String? url;

  /// Shown instead of the icon of [kind] (for example the subtitles icon).
  final IconData? icon;

  @override
  State<NxThumb> createState() => _NxThumbState();
}

class _NxThumbState extends State<NxThumb> {
  late Future<dynamic> _future;

  @override
  void initState() {
    super.initState();
    _future = _resolve();
  }

  @override
  void didUpdateWidget(NxThumb old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _future = _resolve();
  }

  Future<dynamic> _resolve() {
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
    if (u == null || u.isEmpty) {
      content = placeholder;
    } else {
      final ready = ThumbCache.peek(u);
      if (ready != null) {
        content = _image(ready, placeholder);
      } else {
        content = FutureBuilder<dynamic>(
          future: _future,
          builder: (context, snap) {
            final file = snap.data;
            return file == null ? placeholder : _image(file, placeholder);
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
      fit: BoxFit.cover,
      gaplessPlayback: true,
      cacheWidth: longSide.isFinite && longSide > 0 ? (longSide * dpr * 1.5).ceil() : null,
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}
