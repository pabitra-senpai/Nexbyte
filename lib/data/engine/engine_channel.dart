import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'engine_errors.dart';

/// What the phone's network can do right now.
/// [online] = Android has verified the connection really reaches the internet.
/// [wifi] = connected through Wi-Fi or Ethernet.
class NetworkState {
  const NetworkState({this.online = true, this.wifi = true});

  factory NetworkState.fromMap(Map? m) => m == null
      ? const NetworkState()
      : NetworkState(online: m['online'] as bool? ?? true, wifi: m['wifi'] as bool? ?? true);

  final bool online;
  final bool wifi;
}

/// What is known about the imported cookies.txt (Settings > Advanced). The file itself never
/// leaves the native side; only these facts are shown.
class CookiesInfo {
  const CookiesInfo({this.imported = false, this.count = 0, this.domains = const [], this.domainCount = 0, this.savedAt});

  factory CookiesInfo.fromMap(Map? m) {
    if (m == null || m['imported'] != true) return const CookiesInfo();
    final saved = (m['savedAt'] as num?)?.toInt();
    return CookiesInfo(
      imported: true,
      count: (m['count'] as num?)?.toInt() ?? 0,
      domains: [for (final d in (m['domains'] as List?) ?? const []) d.toString()],
      domainCount: (m['domainCount'] as num?)?.toInt() ?? 0,
      savedAt: saved == null || saved <= 0 ? null : DateTime.fromMillisecondsSinceEpoch(saved),
    );
  }

  final bool imported;
  final int count;
  final List<String> domains;
  final int domainCount;
  final DateTime? savedAt;
}

/// A site visited in the in-app browser that has cookies (Settings > Advanced > Logins).
class BrowserSite {
  const BrowserSite({required this.domain, required this.lastUsed});

  final String domain;
  final DateTime lastUsed;
}

/// What the in-app browser answered: a page to download, or a request to open the Logins screen.
class BrowserResult {
  const BrowserResult({this.url, this.openLogins = false});

  final String? url;
  final bool openLogins;
}

/// Dart side of the native bridge (Kotlin: EngineBridge.kt).
class EngineChannel {
  static const _method = MethodChannel('nexbyte/engine');
  static const _events = EventChannel('nexbyte/progress');
  static const _network = EventChannel('nexbyte/network');

  Stream<Map<String, dynamic>> get events =>
      _events.receiveBroadcastStream().map((e) => Map<String, dynamic>.from(e as Map));

  /// Fires whenever the connection changes (Wi-Fi on/off, internet verified or lost).
  Stream<NetworkState> get networkEvents =>
      _network.receiveBroadcastStream().map((e) => NetworkState.fromMap(e as Map?));

  Future<T?> _call<T>(String name, [Map<String, Object?>? args]) async {
    try {
      return await _method.invokeMethod<T>(name, args);
    } on PlatformException catch (e) {
      throw EngineException(e.code, e.message ?? e.code);
    } on MissingPluginException {
      throw EngineException('unavailable', 'Native engine not available');
    }
  }

  /// Initialises yt-dlp + ffmpeg. Returns the yt-dlp version.
  Future<String> init() async => (await _call<String>('init')) ?? 'unknown';

  /// Runs yt-dlp `--dump-single-json` and returns the parsed JSON.
  ///
  /// If it takes longer than [timeout], the yt-dlp process is stopped (not just ignored),
  /// so a slow link cannot keep eating CPU and network while the user taps Retry.
  Future<Map<String, dynamic>> getInfo(
    String url,
    List<String> args, {
    Duration timeout = const Duration(seconds: 45),
  }) async {
    final processId = 'info_${DateTime.now().microsecondsSinceEpoch}';
    final out = (await _call<String>('getInfo', {'url': url, 'args': args, 'processId': processId}).timeout(
          timeout,
          onTimeout: () {
            cancelDownload(processId).catchError((_) {});
            throw EngineException('timeout', 'Request took too long');
          },
        )) ??
        '';
    final line = out.split('\n').map((l) => l.trim()).lastWhere((l) => l.startsWith('{'), orElse: () => '');
    if (line.isEmpty) throw EngineException('parse', 'Could not read the details of this link');
    return jsonDecode(line) as Map<String, dynamic>;
  }

  Future<void> startDownload({
    required String taskId,
    required String url,
    required List<String> args,
    required String displayBase,
    required String title,
    String kind = 'video',
    String? thumbnailUrl,
    String platformName = '',
    String? treeUri,
  }) =>
      _call<void>('startDownload', {
        'taskId': taskId,
        'url': url,
        'args': args,
        'displayBase': displayBase,
        'title': title,
        'kind': kind,
        'thumbnailUrl': thumbnailUrl,
        'platformName': platformName,
        'treeUri': treeUri,
      });

  Future<void> cancelDownload(String taskId, {bool deleteTemp = false}) =>
      _call<void>('cancelDownload', {'taskId': taskId, 'deleteTemp': deleteTemp});

  /// Task ids the native engine is still running right now (used after a restart).
  Future<List<String>> runningTaskIds() async {
    final r = await _call<List>('runningTaskIds');
    return [for (final a in r ?? const []) a.toString()];
  }

  /// The notification button ("pauseAll" / "cancelAll") that was tapped while the app screen was
  /// closed, with the ids of the downloads that were running then. Clears it. null = none.
  Future<({String action, List<String> ids})?> takePendingAction() async {
    final r = await _call<Map>('takePendingAction');
    if (r == null) return null;
    final action = r['action']?.toString();
    if (action == null || action.isEmpty) return null;
    return (action: action, ids: [for (final a in (r['ids'] as List?) ?? const []) a.toString()]);
  }

  /// Downloads that finished while the app was closed. Clears the native list.
  Future<List<Map<String, dynamic>>> drainCompleted() async {
    final r = await _call<List>('drainCompleted');
    return [for (final e in r ?? const []) Map<String, dynamic>.from(e as Map)];
  }

  Future<Map<String, dynamic>> updateEngine() async {
    final r = await _call<Map>('updateEngine');
    return Map<String, dynamic>.from(r ?? const {});
  }

  /// Copies a temp file into Download/Nexbyte, or into the folder [treeUri] (picked with
  /// [pickFolder]). Returns {uri, path, name, mime, size}, plus fallback: true when the chosen
  /// folder could not be used and Download/Nexbyte was used instead.
  Future<Map<String, dynamic>> saveToPublic(String tempPath, String name, String mime, {String? treeUri}) async {
    final r = await _call<Map>('saveToPublic', {'tempPath': tempPath, 'name': name, 'mime': mime, 'treeUri': treeUri});
    return Map<String, dynamic>.from(r ?? const {});
  }

  /// Opens the system folder picker. Returns the folder's tree URI (access is kept across
  /// restarts) and its name, or null when the person cancels.
  Future<({String uri, String name})?> pickFolder() async {
    final r = await _call<Map>('pickFolder');
    if (r == null) return null;
    return (uri: r['uri'].toString(), name: (r['name'] ?? 'Chosen folder').toString());
  }

  /// Gives up the access to a folder that is no longer used.
  Future<void> releaseFolder(String uri) => _call<void>('releaseFolder', {'uri': uri});

  /// Optional login cookies. The file is kept in app-private storage by the native side and is
  /// handed to yt-dlp (`--cookies`) only while "Use login cookies" is on.
  Future<CookiesInfo> cookiesStatus() async => CookiesInfo.fromMap(await _call<Map>('cookiesStatus'));

  /// Opens the system file picker for a cookies.txt and imports it. null = cancelled.
  /// Throws an [EngineException] with code `COOKIES` (readable message) when the file is not usable.
  Future<CookiesInfo?> pickCookies() async {
    final r = await _call<Map>('pickCookies');
    return r == null ? null : CookiesInfo.fromMap(r);
  }

  /// Opens the in-app browser at [url] (null = its start page). null result = closed without an answer.
  Future<BrowserResult?> openBrowser({String? url}) async {
    final r = await _call<Map>('openBrowser', {'url': url});
    if (r == null) return null;
    final u = r['url'];
    return BrowserResult(url: u is String && u.isNotEmpty ? u : null, openLogins: r['logins'] == true);
  }

  /// The sites visited in the browser that still have cookies, newest first.
  Future<List<BrowserSite>> browserSites() async {
    final r = await _call<List>('browserSites');
    return [
      for (final e in r ?? const [])
        if (e is Map && e['domain'] != null)
          BrowserSite(
            domain: e['domain'].toString(),
            lastUsed: DateTime.fromMillisecondsSinceEpoch((e['lastUsed'] as num?)?.toInt() ?? 0),
          ),
    ];
  }

  /// Signs out of one site (its cookies are deleted from the browser).
  Future<void> signOutSite(String domain) => _call<void>('signOutSite', {'domain': domain});

  /// Clears the whole browser cookie jar.
  Future<void> clearBrowserLogins() => _call<void>('clearBrowserLogins');

  /// Opens the system file picker and returns the text of the chosen file (a backup file).
  /// null = cancelled. Throws an [EngineException] with a readable message when it cannot be read.
  Future<String?> pickTextFile() => _call<String>('pickTextFile');

  Future<void> setCookiesEnabled(bool enabled) => _call<void>('setCookiesEnabled', {'enabled': enabled});

  /// Deletes the imported cookies.txt from the phone.
  Future<void> removeCookies() => _call<void>('removeCookies');

  Future<void> openFile(String uri, String mime) => _call<void>('openFile', {'uri': uri, 'mime': mime});
  Future<void> shareFile(String uri, String mime) => _call<void>('shareFile', {'uri': uri, 'mime': mime});

  /// Shares several files in one go (Android "send multiple").
  Future<void> shareFiles(List<({String uri, String mime})> files) => _call<void>('shareFiles', {
        'uris': [for (final f in files) f.uri],
        'mimes': [for (final f in files) f.mime],
      });

  Future<bool> deleteFile(String uri, String path) async =>
      (await _call<bool>('deleteFile', {'uri': uri, 'path': path})) ?? false;

  Future<bool> fileExists(String uri, String path) async =>
      (await _call<bool>('fileExists', {'uri': uri, 'path': path})) ?? true;

  Future<bool> isWifi() async => (await _call<bool>('isWifi')) ?? true;

  /// Tells the native side how many downloads the app runs at once (it keeps a little spare room).
  Future<void> setMaxDownloads(int count) => _call<void>('setMaxDownloads', {'count': count});

  /// Deletes temp files of killed downloads: older than 24 h, not running, and not in [keepTaskIds]
  /// (tasks the app still lists can be resumed, so their partial files stay).
  Future<void> cleanStaleTemp({List<String> keepTaskIds = const []}) =>
      _call<void>('cleanStaleTemp', {'keepTaskIds': keepTaskIds});


  /// Current network. If the native side cannot tell, it is treated as usable (never blocks downloads).
  Future<NetworkState> networkState() async {
    try {
      return NetworkState.fromMap(await _call<Map>('networkState'));
    } on EngineException {
      return const NetworkState();
    }
  }
  Future<int?> freeBytes() => _call<int>('freeBytes');
  Future<String> cacheDir() async => (await _call<String>('cacheDir')) ?? '';

  Future<void> updateService({required int count, required int percent, required String text}) =>
      _call<void>('updateService', {'count': count, 'percent': percent, 'text': text});

  Future<void> stopService() => _call<void>('stopService');

  Future<void> installApk(String path) => _call<void>('installApk', {'path': path});
  Future<bool> canInstallApks() async => (await _call<bool>('canInstallApks')) ?? false;
  Future<void> openInstallSettings() => _call<void>('openInstallSettings');

  Future<String?> appVersion() => _call<String>('appVersion');

  Future<List<String>> supportedAbis() async {
    final r = await _call<List>('supportedAbis');
    return [for (final a in r ?? const []) a.toString()];
  }

  Future<void> openUrl(String url) => _call<void>('openUrl', {'url': url});

  /// Keeps the screen from turning off (used by the built-in player while a file plays).
  Future<void> setKeepScreenOn(bool on) => _call<void>('setKeepScreenOn', {'on': on});

  /// Android 7-9 only: asks for storage access (with a short explanation) before files are saved.
  /// true = allowed. On Android 10+ no permission is needed, so it is always true.
  Future<bool> ensureStoragePermission() async => (await _call<bool>('ensureStoragePermission')) ?? true;

  Future<void> requestNotificationPermission() => _call<void>('requestNotificationPermission');
}

final engineProvider = Provider<EngineChannel>((ref) => EngineChannel());
