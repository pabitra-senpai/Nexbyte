import 'dart:async';
import 'dart:io';

import 'package:nexbyte/data/engine/engine_channel.dart';
import 'package:nexbyte/data/repositories/update_repository.dart';

/// One call of [EngineChannel.startDownload].
class StartCall {
  const StartCall({required this.taskId, required this.url, required this.args, required this.kind});

  final String taskId;
  final String url;
  final List<String> args;
  final String kind;
}

/// One call of [EngineChannel.cancelDownload].
class CancelCall {
  const CancelCall(this.taskId, {required this.deleteTemp});

  final String taskId;
  final bool deleteTemp;

  @override
  String toString() => 'CancelCall($taskId, deleteTemp: $deleteTemp)';
}

/// A stand-in for the Kotlin side. Nothing here touches a platform channel, so the real
/// DownloadsNotifier / UpdateNotifier can run in plain Dart tests.
///
/// Behaviour is set with the plain fields below; every call the app makes is recorded.
class FakeEngine extends EngineChannel {
  final _eventCtl = StreamController<Map<String, dynamic>>.broadcast();
  final _networkCtl = StreamController<NetworkState>.broadcast();

  // ---- behaviour ----
  NetworkState network = const NetworkState();
  bool storageGranted = true;
  int? free = 1024 * 1024 * 1024;

  /// Thrown by [startDownload] when set.
  Object? startError;

  /// Task ids [runningTaskIds] reports (downloads still alive in the native engine).
  List<String> running = [];

  /// What [takePendingAction] returns (a notification button tapped while the app was closed).
  ({String action, List<String> ids})? pendingAction;

  /// What [drainCompleted] returns (downloads that finished while the app was closed).
  List<Map<String, dynamic>> completedRecords = [];

  String version = '1.0.0';
  bool appVersionFails = false;
  List<String> abis = ['arm64-v8a'];
  bool canInstall = true;

  // ---- recorded calls ----
  final started = <StartCall>[];
  final cancels = <CancelCall>[];
  final maxDownloadsCalls = <int>[];

  /// `update:<count>:<percent>:<text>` or `stop`, in call order.
  final serviceLog = <String>[];
  int notificationRequests = 0;
  int initCalls = 0;
  int drainCalls = 0;
  List<String>? cleanedKeep;
  final installedApks = <String>[];
  int installSettingsOpened = 0;

  /// Pushes an engine event (progress / status / done / error / action) to the app.
  void emit(Map<String, dynamic> event) => _eventCtl.add(event);

  /// Pushes a connection change (Wi-Fi back, internet verified...) to the app.
  void emitNetwork(NetworkState state) {
    network = state;
    _networkCtl.add(state);
  }

  Future<void> close() async {
    await _eventCtl.close();
    await _networkCtl.close();
  }

  // ---- EngineChannel overrides ----

  @override
  Stream<Map<String, dynamic>> get events => _eventCtl.stream;

  @override
  Stream<NetworkState> get networkEvents => _networkCtl.stream;

  @override
  Future<String> init() async {
    initCalls++;
    return 'fake-yt-dlp';
  }

  @override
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
  }) async {
    started.add(StartCall(taskId: taskId, url: url, args: args, kind: kind));
    final error = startError;
    if (error != null) throw error;
  }

  @override
  Future<void> cancelDownload(String taskId, {bool deleteTemp = false}) async {
    cancels.add(CancelCall(taskId, deleteTemp: deleteTemp));
  }

  @override
  Future<List<String>> runningTaskIds() async => [...running];

  @override
  Future<({String action, List<String> ids})?> takePendingAction() async {
    final p = pendingAction;
    pendingAction = null;
    return p;
  }

  @override
  Future<List<Map<String, dynamic>>> drainCompleted() async {
    drainCalls++;
    final out = completedRecords;
    completedRecords = [];
    return out;
  }

  @override
  Future<void> cleanStaleTemp({List<String> keepTaskIds = const []}) async {
    cleanedKeep = [...keepTaskIds];
  }

  @override
  Future<void> setMaxDownloads(int count) async {
    maxDownloadsCalls.add(count);
  }

  @override
  Future<NetworkState> networkState() async => network;

  /// What isWifi() answers, and how many times the yt-dlp update ran.
  bool wifi = true;
  int engineUpdateCalls = 0;

  @override
  Future<bool> isWifi() async => wifi;

  @override
  Future<Map<String, dynamic>> updateEngine() async {
    engineUpdateCalls++;
    return {'status': 'DONE'};
  }

  @override
  Future<int?> freeBytes() async => free;

  @override
  Future<int?> freeBytesFor(String? treeUri) async => free;

  @override
  Future<bool> ensureStoragePermission() async => storageGranted;

  @override
  Future<void> requestNotificationPermission() async {
    notificationRequests++;
  }

  @override
  Future<String> cacheDir() async => Directory.systemTemp.path;

  @override
  Future<void> updateService({required int count, required int percent, required String text}) async {
    serviceLog.add('update:$count:$percent:$text');
  }

  @override
  Future<void> stopService() async {
    serviceLog.add('stop');
  }

  @override
  Future<bool> fileExists(String uri, String path) async => true;

  @override
  Future<bool> deleteFile(String uri, String path) async => true;

  @override
  Future<String?> appVersion() async {
    if (appVersionFails) throw StateError('no package info');
    return version;
  }

  @override
  Future<List<String>> supportedAbis() async => [...abis];

  @override
  Future<bool> canInstallApks() async => canInstall;

  @override
  Future<void> openInstallSettings() async {
    installSettingsOpened++;
  }

  @override
  Future<void> installApk(String path) async {
    installedApks.add(path);
  }
}

/// A stand-in for the GitHub Releases client (no network).
class FakeUpdateRepository extends UpdateRepository {
  ReleaseInfo? latest;
  Object? fetchError;
  Object? downloadError;

  /// What [verify] answers: true = match, false = mismatch, null = no checksum.
  bool? verifyResult = true;

  int fetchCalls = 0;
  final downloaded = <ReleaseAsset>[];
  File? lastFile;

  @override
  Future<ReleaseInfo?> fetchLatest() async {
    fetchCalls++;
    final error = fetchError;
    if (error != null) throw error;
    return latest;
  }

  @override
  Future<File> download(ReleaseAsset asset, String dir, void Function(double) onProgress) async {
    downloaded.add(asset);
    final error = downloadError;
    if (error != null) throw error;
    onProgress(0.5);
    onProgress(1);
    final file = File('${Directory.systemTemp.path}/nx_test_update_${DateTime.now().microsecondsSinceEpoch}.apk');
    await file.writeAsBytes(const [1, 2, 3]);
    lastFile = file;
    return file;
  }

  @override
  Future<bool?> verify(File apk, ReleaseInfo release, String apkAssetName) async => verifyResult;
}
