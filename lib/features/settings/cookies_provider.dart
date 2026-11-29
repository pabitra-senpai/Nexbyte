import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/engine/engine_channel.dart';
import '../../data/engine/engine_errors.dart';
import '../../data/platforms/login_sites.dart';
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

  /// What was imported (nothing until the person picks a file).
  final CookiesInfo info;
  final bool busy;

  /// Sites signed in through the in-app browser.
  final List<SignedInSite> sites;

  /// Cookies are really used for downloads only when the switch is on and a file exists.
  bool get active => enabled && info.imported;

  CookiesState copyWith({bool? enabled, CookiesInfo? info, bool? busy, List<SignedInSite>? sites}) => CookiesState(
        enabled: enabled ?? this.enabled,
        info: info ?? this.info,
        busy: busy ?? this.busy,
        sites: sites ?? this.sites,
      );
}

/// Optional cookies.txt import (Settings > Advanced). Opt-in: nothing changes until the person
/// turns it on and picks a file from their own account. The file stays in app-private storage
/// (native side), is never logged or shared, and can be removed at any time.
class CookiesNotifier extends Notifier<CookiesState> {
  EngineChannel get _engine => ref.read(engineProvider);

  @override
  CookiesState build() {
    final enabled = ref.read(sharedPrefsProvider).getBool('cookies_enabled') ?? false;
    // Tells the native side the switch (it also keeps its own copy) and reads what is imported.
    Future.microtask(() async {
      try {
        await _engine.setCookiesEnabled(enabled);
        state = state.copyWith(info: await _engine.cookiesStatus(), sites: await _engine.signedInSites());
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

  /// Opens the in-app browser so the person can sign in to [site] on its own page.
  /// Returns null when the browser was closed without signing in, an error text when the login could
  /// not be saved, or '' on success (the login is then used for new downloads).
  Future<String?> signIn(LoginSite site) async {
    if (state.busy) return null;
    state = state.copyWith(busy: true);
    try {
      final info = await _engine.openLoginBrowser(
        siteId: site.id,
        siteName: site.name,
        url: site.loginUrl,
        cookieUrls: site.cookieUrls,
      );
      if (info == null) return null;
      state = state.copyWith(info: info, sites: await _engine.signedInSites());
      await setEnabled(true);
      return '';
    } on EngineException catch (e) {
      return e.code == 'COOKIES' ? e.message : 'Could not open the browser';
    } catch (_) {
      return 'Could not open the browser';
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  /// Deletes the saved login of one site.
  Future<void> signOut(String id) async {
    try {
      await _engine.signOutSite(id);
      state = state.copyWith(info: await _engine.cookiesStatus(), sites: await _engine.signedInSites());
    } catch (_) {}
  }

  Future<void> remove() async {
    try {
      await _engine.removeCookies();
    } catch (_) {}
    state = state.copyWith(info: const CookiesInfo(), sites: const []);
    await setEnabled(false);
  }
}

final cookiesProvider = NotifierProvider<CookiesNotifier, CookiesState>(CookiesNotifier.new);
