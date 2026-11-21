import 'platform_handler.dart';

class YoutubeHandler extends PlatformHandler {
  const YoutubeHandler();

  @override
  String get id => 'youtube';

  @override
  String get displayName => 'YouTube';

  @override
  bool get enabled => true;

  @override
  List<String> get infoArgs => const ['--no-playlist'];

  @override
  List<String> get downloadArgs => const ['--no-playlist'];

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return h == 'youtu.be' || h == 'youtube.com' || h.endsWith('.youtube.com') || h == 'youtube-nocookie.com';
  }

  /// Extracts the video id from watch / shorts / live / embed / youtu.be links.
  static String? videoId(Uri u) {
    final host = u.host.toLowerCase();
    final seg = u.pathSegments.where((s) => s.isNotEmpty).toList();
    if (host == 'youtu.be') return seg.isNotEmpty ? seg.first : null;
    if (seg.length > 1 && const {'shorts', 'live', 'embed', 'v'}.contains(seg.first)) return seg[1];
    return u.queryParameters['v'];
  }

  @override
  Uri normalize(Uri uri) {
    final id = videoId(uri);
    if (id == null || id.isEmpty) return uri;
    return Uri.https('www.youtube.com', '/watch', {'v': id});
  }
}
