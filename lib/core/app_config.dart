/// Central place for values you will want to customise.
abstract final class AppConfig {
  static const appName = 'Nexbyte';

  /// Used only if the native side cannot report the installed version.
  static const fallbackVersion = '1.0.0';

  /// GitHub repository that publishes the releases.
  /// While repoOwner is still 'OWNER' the in-app update check is disabled.
  static const repoOwner = 'pabitra-senpai';
  static const repoName = 'Nexbyte';

  static const repoUrl = 'https://github.com/$repoOwner/$repoName';
  /// Where the text of the pages under Settings > About is read from.
  static const rawBaseUrl = 'https://raw.githubusercontent.com/$repoOwner/$repoName/main';
  static const latestReleaseApi =
      'https://api.github.com/repos/$repoOwner/$repoName/releases/latest';
  static bool get repoConfigured => repoOwner != 'OWNER';
}
