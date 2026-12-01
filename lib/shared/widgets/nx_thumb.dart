import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/local_thumbs.dart';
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
  late Future<dynamic> _future;
  static const _previewSize = 256;

  @override
  void initState() {
    super.initState();
    _future = _resolve();
  }

  @override
  void didUpdateWidget(NxThumb old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url || old.localUri != widget.localUri || old.localPath != widget.localPath) {
      _future = _resolve();
    }
  }

  Future<dynamic> _resolve() {
    if (widget._fromFile) return LocalThumbs.get(widget.localUri ?? '', widget.localPath, size: _previewSize);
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
      final ready = LocalThumbs.peek(uri, widget.localPath, _previewSize);
      content = ready != null
          ? _bytes(ready, placeholder)
          : FutureBuilder<dynamic>(
              key: ValueKey('f|$uri|${widget.localPath}'),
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
    return Image.memory(
      bytes,
      key: ValueKey(Object.hash(widget.localUri, widget.localPath, bytes.length)),
      fit: BoxFit.cover,
      gaplessPlayback: false,
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}
