import 'platform_handler.dart';

/// The fallback for every other website: any http/https link. It sits last in the registry, so the
/// sites that have their own handler are always matched first (their site-specific fixes stay
/// in charge). Whether the site is really supported is decided by yt-dlp when the link is read:
/// if it knows the site, the download works; if not, yt-dlp's own error is shown.
///
/// It is not listed on the Home screen (only the curated sites are).
class GenericHandler extends PlatformHandler {
  const GenericHandler();

  @override
  String get id => 'generic';

  @override
  String get displayName => 'Web';

  @override
  bool get enabled => true;

  @override
  bool get isGeneric => true;

  @override
  bool matches(Uri uri) => (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty;

  /// One link = one file. Without this a link that is both a video and a list would download the
  /// whole list as a single task.
  @override
  List<String> get infoArgs => const ['--no-playlist'];

  @override
  List<String> get downloadArgs => const ['--no-playlist'];

  /// The site's own name is not known in advance, so its address is used ("example.com").
  @override
  String platformNameFor(Uri uri) {
    final h = uri.host.toLowerCase();
    return h.startsWith('www.') ? h.substring(4) : h;
  }
}
