import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_config.dart';
import '../../core/utils/semver.dart';
import '../../data/engine/engine_channel.dart';
import '../../data/repositories/update_repository.dart';

enum UpdateStatus { idle, checking, upToDate, available, downloading, ready, error }

class UpdateState {
  const UpdateState({this.status = UpdateStatus.idle, this.release, this.progress = 0, this.message});

  final UpdateStatus status;
  final ReleaseInfo? release;
  final double progress;
  final String? message;

  /// True while a newer release exists and the app must be updated before use.
  bool get blocksApp =>
      release != null &&
      (status == UpdateStatus.available ||
          status == UpdateStatus.downloading ||
          status == UpdateStatus.ready ||
          status == UpdateStatus.error);

  UpdateState copyWith({UpdateStatus? status, double? progress, String? message}) => UpdateState(
        status: status ?? this.status,
        release: release,
        progress: progress ?? this.progress,
        message: message ?? this.message,
      );
}

class UpdateNotifier extends Notifier<UpdateState> {
  final _repo = UpdateRepository();
  String? _apkPath;

  @override
  UpdateState build() => const UpdateState();

  EngineChannel get _engine => ref.read(engineProvider);

  Future<String> _currentVersion() async {
    try {
      return (await _engine.appVersion()) ?? AppConfig.fallbackVersion;
    } catch (_) {
      return AppConfig.fallbackVersion;
    }
  }

  /// Called at app start and when the app comes back to the foreground.
  /// Silent: errors are ignored.
  Future<void> autoCheck() async {
    if (state.release != null) return; // an update is already pending
    await check(silent: true);
  }

  Future<void> check({bool silent = false}) async {
    if (state.status == UpdateStatus.downloading) return;
    state = const UpdateState(status: UpdateStatus.checking);
    try {
      final release = await _repo.fetchLatest();
      final current = await _currentVersion();
      if (release != null && isNewerVersion(release.version, current)) {
        state = UpdateState(status: UpdateStatus.available, release: release);
      } else {
        state = UpdateState(status: silent ? UpdateStatus.idle : UpdateStatus.upToDate);
      }
    } catch (_) {
      state = silent
          ? const UpdateState()
          : const UpdateState(status: UpdateStatus.error, message: 'Could not check for updates');
    }
  }

  Future<void> startUpdate() async {
    final release = state.release;
    if (release == null || state.status == UpdateStatus.downloading) return;

    try {
      final abis = await _engine.supportedAbis();
      final asset = UpdateRepository.pickApk(release.assets, abis);
      if (asset == null) {
        state = UpdateState(status: UpdateStatus.error, release: release, message: 'No APK found in this release');
        return;
      }

      state = UpdateState(status: UpdateStatus.downloading, release: release);
      final dir = await _engine.cacheDir();
      final file = await _repo.download(asset, '$dir/update', (p) {
        if (p - state.progress >= 0.01 || p >= 1) state = state.copyWith(progress: p);
      });

      final ok = await _repo.verify(file, release, asset.name);
      if (ok == false) {
        await file.delete();
        state = UpdateState(
          status: UpdateStatus.error,
          release: release,
          message: 'Checksum did not match. Update canceled for your safety.',
        );
        return;
      }

      _apkPath = file.path;
      state = UpdateState(status: UpdateStatus.ready, release: release, progress: 1);
      await install();
    } catch (_) {
      state = UpdateState(status: UpdateStatus.error, release: release, message: 'Update failed. Check your connection.');
    }
  }

  /// Opens the system installer (Android always asks the user to confirm).
  Future<void> install() async {
    final path = _apkPath;
    if (path == null) return;
    try {
      if (!await _engine.canInstallApks()) {
        await _engine.openInstallSettings();
        state = state.copyWith(
          status: UpdateStatus.ready,
          message: 'Allow installs from Nexbyte, come back and tap Install.',
        );
        return;
      }
      await _engine.installApk(path);
    } catch (_) {
      state = state.copyWith(status: UpdateStatus.error, message: 'Could not open the installer');
    }
  }
}

final updateProvider = NotifierProvider<UpdateNotifier, UpdateState>(UpdateNotifier.new);
