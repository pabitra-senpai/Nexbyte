import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/engine/engine_channel.dart';
import '../../data/engine/engine_errors.dart';
import '../../data/repositories/prefs.dart';

class CookiesState {
  const CookiesState({
    this.enabled = false,
    this.info = const CookiesInfo(),
    this.busy = false,
    this.sites = const [],
  });

  /// "Use login cookies" switch (off by default).
  final bool enabled;

  /// What was imported from a cookies.txt (nothing until the person picks a file).
  final CookiesInfo info;
  final bool busy;

  /// Sites visited in the in-app browser that have cookies (the logins live in the browser).
  final List<BrowserSite> sites;

  /// Cookies are really used for downloads only when the switch is on and there is something to use.
  bool get active => enabled && (info.imported || sites.isNotEmpty);

  /// Sites with cookies: from the browser and from an imported cookies.txt.
  int get siteCount => sites.length + (info.imported ? info.domainCount : 0);

  CookiesState copyWith({bool? enabled, CookiesInfo? info, bool? busy, List<BrowserSite>? sites}) => CookiesState(
        enabled: enabled ?? this.enabled,
        info: info ?? this.info,
        busy: busy ?? this.busy,
        sites: sites ?? this.sites,
      );
}

/// Login cookies (Settings > Advanced > Logins). Opt-in: nothing changes until the person turns it on.
/// The logins live in the in-app browser's cookie jar on this phone; when a download starts, only the
/// cookies of that link's own site are given to the download engine. An imported cookies.txt is the
/// backup way. Nothing is logged or uploaded, and everything can be cleared at any time.
class CookiesNotifier extends Notifier<CookiesState> {
  EngineChannel get _engine => ref.read(engineProvider);

  @override
  CookiesState build() {
    final enabled = ref.read(sharedPrefsProvider).getBool('cookies_enabled') ?? false;
    // Tells the native side the switch (it also keeps its own copy) and reads what is saved.
    Future.microtask(() async {
      try {
        await _engine.setCookiesEnabled(enabled);
        state = state.copyWith(info: await _engine.cookiesStatus(), sites: await _engine.browserSites());
      } catch (_) {
        // Not fatal: cookies simply stay unused.
      }
    });
    return CookiesState(enabled: enabled);
  }

  Future<void> setEnabled(bool v) async {
    state = state.copyWith(enabled: v);
    ref.read(sharedPrefsProvider).setBool('cookies_enabled', v);
    try {
      await _engine.setCookiesEnabled(v);
    } catch (_) {}
  }

  /// Reads the list of sites again (after the browser closed, or a sign out).
  Future<void> refreshSites() async {
    try {
      state = state.copyWith(sites: await _engine.browserSites());
    } catch (_) {}
  }

  /// Opens the in-app browser at [url] (null = its start page). Returns what it answered (a page to
  /// download, or a request for the Logins screen), or null when it was just closed.
  /// A new site with cookies turns the switch on; [enableIfSignedIn] turns it on for any site.
  Future<BrowserResult?> openBrowser({String? url, bool enableIfSignedIn = false}) async {
    final before = state.sites.length;
    BrowserResult? result;
    try {
      result = await _engine.openBrowser(url: url);
    } catch (_) {
      result = null;
    }
    await refreshSites();
    final grew = state.sites.length > before;
    if (!state.enabled && state.sites.isNotEmpty && (grew || enableIfSignedIn)) {
      await setEnabled(true);
    }
    return result;
  }

  /// Opens the file picker and imports the chosen cookies.txt.
  /// Returns null when cancelled, an error text when the file cannot be used, or '' on success.
  Future<String?> importFile() async {
    if (state.busy) return null;
    state = state.copyWith(busy: true);
    try {
      final info = await _engine.pickCookies();
      if (info == null) return null;
      state = state.copyWith(info: info);
      await setEnabled(true);
      return '';
    } on EngineException catch (e) {
      return e.code == 'COOKIES' ? e.message : 'This file cannot be used';
    } catch (_) {
      return 'This file cannot be used';
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  /// Signs out of one site: its cookies are deleted from the browser.
  Future<void> signOut(String domain) async {
    try {
      await _engine.signOutSite(domain);
    } catch (_) {}
    await refreshSites();
    if (state.siteCount == 0) await setEnabled(false);
  }

  /// Deletes the imported cookies.txt.
  Future<void> remove() async {
    try {
      await _engine.removeCookies();
    } catch (_) {}
    state = state.copyWith(info: const CookiesInfo());
    if (state.siteCount == 0) await setEnabled(false);
  }

  /// Signs out of every site and deletes the imported cookies.txt.
  Future<void> clearAll() async {
    try {
      await _engine.clearBrowserLogins();
    } catch (_) {}
    try {
      await _engine.removeCookies();
    } catch (_) {}
    state = state.copyWith(info: const CookiesInfo(), sites: const []);
    await setEnabled(false);
  }
}

final cookiesProvider = NotifierProvider<CookiesNotifier, CookiesState>(CookiesNotifier.new);
