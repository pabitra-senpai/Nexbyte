/// A site where the person can sign in inside Nexbyte (Settings > Advanced > Sign in with browser,
/// or the "Sign in" button on a login-required error). The in-app browser opens [loginUrl]; when the
/// person taps "I'm signed in", the login cookies of every address in [cookieUrls] are kept on the
/// phone and handed to yt-dlp only for downloads. To add a site: add an entry here whose [id] is the
/// id of its handler in `platform_registry.dart`.
class LoginSite {
  const LoginSite({
    required this.id,
    required this.name,
    required this.loginUrl,
    required this.cookieUrls,
  });

  /// Same as `PlatformHandler.id`.
  final String id;
  final String name;

  /// The page the in-app browser opens first (https only).
  final String loginUrl;

  /// Addresses whose cookies are saved after the sign-in (a site often sets them on several hosts).
  final List<String> cookieUrls;
}

const List<LoginSite> loginSites = [
  LoginSite(
    id: 'youtube',
    name: 'YouTube',
    loginUrl: 'https://accounts.google.com/ServiceLogin?service=youtube&continue=https%3A%2F%2Fwww.youtube.com%2F',
    cookieUrls: ['https://www.youtube.com', 'https://accounts.google.com', 'https://www.google.com'],
  ),
  LoginSite(
    id: 'instagram',
    name: 'Instagram',
    loginUrl: 'https://www.instagram.com/accounts/login/',
    cookieUrls: ['https://www.instagram.com'],
  ),
  LoginSite(
    id: 'facebook',
    name: 'Facebook',
    loginUrl: 'https://m.facebook.com/login/',
    cookieUrls: ['https://www.facebook.com', 'https://m.facebook.com'],
  ),
  LoginSite(
    id: 'tiktok',
    name: 'TikTok',
    loginUrl: 'https://www.tiktok.com/login',
    cookieUrls: ['https://www.tiktok.com'],
  ),
  LoginSite(
    id: 'x',
    name: 'X (Twitter)',
    loginUrl: 'https://x.com/i/flow/login',
    cookieUrls: ['https://x.com'],
  ),
  LoginSite(
    id: 'reddit',
    name: 'Reddit',
    loginUrl: 'https://www.reddit.com/login/',
    cookieUrls: ['https://www.reddit.com'],
  ),
  LoginSite(
    id: 'vimeo',
    name: 'Vimeo',
    loginUrl: 'https://vimeo.com/log_in',
    cookieUrls: ['https://vimeo.com'],
  ),
  LoginSite(
    id: 'twitch',
    name: 'Twitch',
    loginUrl: 'https://www.twitch.tv/login',
    cookieUrls: ['https://www.twitch.tv'],
  ),
  LoginSite(
    id: 'pinterest',
    name: 'Pinterest',
    loginUrl: 'https://www.pinterest.com/login/',
    cookieUrls: ['https://www.pinterest.com'],
  ),
  LoginSite(
    id: 'bilibili',
    name: 'Bilibili',
    loginUrl: 'https://passport.bilibili.com/login',
    cookieUrls: ['https://www.bilibili.com', 'https://passport.bilibili.com'],
  ),
  LoginSite(
    id: 'linkedin',
    name: 'LinkedIn',
    loginUrl: 'https://www.linkedin.com/login',
    cookieUrls: ['https://www.linkedin.com'],
  ),
];

LoginSite? loginSiteById(String id) {
  for (final s in loginSites) {
    if (s.id == id) return s;
  }
  return null;
}
