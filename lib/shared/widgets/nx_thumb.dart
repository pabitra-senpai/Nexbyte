import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/media_models.dart';

IconData kindIcon(MediaKind kind) => switch (kind) {
      MediaKind.video => Icons.play_arrow_rounded,
      MediaKind.audio => Icons.music_note_rounded,
      MediaKind.image => Icons.image_outlined,
    };

/// Thumbnail with an icon fallback (used when there is no URL or it fails to load).
class NxThumb extends StatelessWidget {
  const NxThumb({
    super.key,
    required this.width,
    required this.height,
    required this.kind,
    this.radius = 12,
    this.url,
  });

  final double width;
  final double height;
  final double radius;
  final MediaKind kind;
  final String? url;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: AppColors.bg,
      alignment: Alignment.center,
      child: Icon(kindIcon(kind), size: 22, color: AppColors.muted),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: url == null
            ? placeholder
            : Image.network(
                url!,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => placeholder,
              ),
      ),
    );
  }
}
