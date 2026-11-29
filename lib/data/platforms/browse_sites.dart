import 'platform_registry.dart';

/// Where the in-app browser opens when a site card on Home is tapped. The key is the handler id of the
/// site (see `platform_registry.dart`). Sites that are not listed here are not tappable on Home.
const Map<String, String> browseHomeUrls = {
  'youtube': 'https://m.youtube.com/',
  'instagram': 'https://www.instagram.com/',
  'facebook': 'https://m.facebook.com/',
  'tiktok': 'https://www.tiktok.com/',
  'x': 'https://x.com/',
  'reddit': 'https://www.reddit.com/',
  'vimeo': 'https://vimeo.com/',
  'twitch': 'https://www.twitch.tv/',
  'pinterest': 'https://www.pinterest.com/',
  'bilibili': 'https://www.bilibili.com/',
  'linkedin': 'https://www.linkedin.com/',
  'dailymotion': 'https://www.dailymotion.com/',
  'soundcloud': 'https://soundcloud.com/',
};

/// The page to open for a site, or null.
String? browseHomeUrl(String handlerId) => browseHomeUrls[handlerId];

/// Handler ids that have an entry here but no handler (for the test).
List<String> browseSitesWithoutHandler() {
  final ids = {for (final h in platformRegistry.handlers) h.id};
  return [for (final id in browseHomeUrls.keys) if (!ids.contains(id)) id];
}
