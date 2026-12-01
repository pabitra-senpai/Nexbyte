import '../../data/models/media_models.dart';

/// Which picture stands for a download or a saved file.
///
/// The bug these two functions replace: a post with several pictures (an Instagram carousel)
/// is ONE download, and every saved picture was given the post's single cover address as its
/// thumbnail, so the Library showed the same picture on every card.

/// The thumbnail of a saved file. For picture [index] of an image download it is that
/// picture's own address; for everything else (a video, a track, subtitles) it is the
/// thumbnail of the request, which belongs to that one item.
String? libraryThumbnailFor(DownloadRequest request, {int? imageIndex}) {
  if (request.kind == MediaKind.image && imageIndex != null) {
    if (imageIndex >= 0 && imageIndex < request.imageUrls.length) return request.imageUrls[imageIndex];
    return null; // an unknown picture shows the icon, never somebody else's picture
  }
  return request.thumbnailUrl;
}

/// The thumbnail of a whole image download (the Downloads list, the details sheet): the first
/// picture that was really chosen, not the post cover (which may not even be selected).
/// Other kinds keep the page's thumbnail. [selected] are indexes into [MediaInfo.images].
String? requestThumbnailFor(MediaInfo info, MediaKind kind, Iterable<int> selected) {
  if (kind != MediaKind.image) return info.thumbnailUrl;
  final valid = selected.where((i) => i >= 0 && i < info.images.length).toList()..sort();
  if (valid.isEmpty) return null;
  return info.images[valid.first].preview;
}
