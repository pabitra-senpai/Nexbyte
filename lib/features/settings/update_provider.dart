import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_config.dart';
import '../../core/utils/semver.dart';
import '../../data/engine/engine_channel.dart';
import '../../data/repositories/prefs.dart';
import '../../data/repositories/update_repository.dart';
import 'settings_provider.dart';

enum UpdateStatus { idle, checking, upToDate, available, downloading, ready, error }

/// The release the user tapped "Later" on. Remembered so the gate stays open
/// until a newer release shows up.
const _skippedTagKey = 'update_skipped_tag';

class UpdateState {
  const UpdateState({
    this.status = UpdateStatus.idle,
    this.release,
    this.progress = 0,
    this.message,
    this.dismissed = false,
  });

  final UpdateStatus status;
  final ReleaseInfo? release;
  final double progress;
  final String? message;

  /// True when the user chose to keep using the app for now.
  final bool dismissed;

  /// True while a newer release exists and the app must be updated before use.
  /// A dismissed release never blocks, so the app can never be locked out.
  bool get blocksApp =>
      release != null &&
      !dismissed &&
      (status == UpdateStatus.available ||
          status == UpdateStatus.downloading ||
          status == UpdateStatus.ready ||
          status == UpdateStatus.error);

  UpdateState copyWith({UpdateStatus? status, double? progress, String? message, bool? dismissed}) =>
      UpdateState(
        status: status ?? this.status,
        release: release,
        progress: progress ?? this.progress,
        message: message ?? this.message,
        dismissed: dismissed ?? this.dismissed,
      );
}

/// The GitHub Releases client. A provider only so that tests can replace it with a fake.
final updateRepositoryProvider = Provider<UpdateRepository>((ref) => UpdateRepository());

class UpdateNotifier extends Notifier<UpdateState> {
  UpdateRepository get _repo => ref.read(updateRepositoryProvider);
  String? _apkPath;

  /// Reserved before the first await, so a second tap cannot start a second download.
  bool _startingUpdate = false;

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

  /// One fetch at a time, whether it was started silently or by a tap in Settings.
  Future<void>? _checkInFlight;

  /// Called at app start and when the app comes back to the foreground.
  /// Silent: errors are ignored and the Settings chip does not flash "Checking…".
  ///
  /// Always re-checks so that a release the user dismissed stays dismissed
  /// (it is re-fetched, then hidden again), and so a fixed false alarm clears.
  Future<void> autoCheck() async {
    if (state.status == UpdateStatus.downloading || state.status == UpdateStatus.ready) return;
    if (state.blocksApp) return; // the update screen is already open: nothing to find out
    if (!ref.read(settingsProvider).autoUpdateCheck) return; // the setting in Settings › App
    // App start and "resumed" arrive together: check() keeps one fetch in flight.
    return check(silent: true);
  }

  /// Hides the gate for this release. A running download carries on, Settings
  /// brings the gate back, and a newer release shows it again.
  Future<void> dismiss() async {
    final tag = state.release?.tag;
    if (tag != null) await ref.read(sharedPrefsProvider).setString(_skippedTagKey, tag);
    state = state.copyWith(dismissed: true);
  }

  /// [silent] = automatic check. A manual check (the chip in Settings) always shows
  /// the result, and brings the update screen back if the user had tapped "Later".
  Future<void> check({bool silent = false}) async {
    if (state.status == UpdateStatus.downloading || state.status == UpdateStatus.ready) {
      // Nothing to look up. A tap in Settings brings back the screen hidden with "Later".
      if (!silent) {
        state = state.copyWith(dismissed: false);
        await ref.read(sharedPrefsProvider).remove(_skippedTagKey);
      }
      return;
    }
    final running = _checkInFlight;
    if (running != null) {
      await running;
      // A tap during a silent check must still show a result of its own.
      if (!silent && state.status != UpdateStatus.downloading && state.status != UpdateStatus.ready) {
        await check(silent: false);
      }
      return;
    }
    late final Future<void> future;
    future = _checkNow(silent: silent);
    _checkInFlight = future;
    try {
      await future;
    } finally {
      if (identical(_checkInFlight, future)) _checkInFlight = null;
    }
  }

  Future<void> _checkNow({required bool silent}) async {
    final prefs = ref.read(sharedPrefsProvider);
    // Silent checks keep the current state while they run, so the update screen
    // does not vanish and come back every time the app is reopened.
    if (!silent) state = state.copyWith(status: UpdateStatus.checking);
    try {
      final release = await _repo.fetchLatest();
      final current = await _currentVersion();
      if (state.status == UpdateStatus.downloading) return; // an update started meanwhile
      if (release != null && isNewerVersion(release.version, current)) {
        if (!silent) await prefs.remove(_skippedTagKey);
        final skipped = prefs.getString(_skippedTagKey);
        state = UpdateState(
          status: UpdateStatus.available,
          release: release,
          dismissed: silent && skipped == release.tag,
        );
      } else {
        if (release != null) await prefs.remove(_skippedTagKey);
        state = UpdateState(status: silent ? UpdateStatus.idle : UpdateStatus.upToDate);
      }
    } catch (_) {
      // A failed silent check (offline, timeout) changes nothing.
      if (!silent) state = const UpdateState(status: UpdateStatus.error, message: 'Could not check for updates');
    }
  }

  /// The next state of an update that is under way. "Later" stays in force.
  UpdateState _step(UpdateStatus status, ReleaseInfo release, {double progress = 0, String? message}) =>
      UpdateState(
        status: status,
        release: release,
        progress: progress,
        message: message,
        dismissed: state.dismissed,
      );

  Future<void> startUpdate() async {
    final release = state.release;
    if (release == null || state.status == UpdateStatus.downloading || _startingUpdate) return;
    // The status only flips to "downloading" after two awaits. Reserve the operation now,
    // otherwise a double tap starts two downloads into the same folder.
    _startingUpdate = true;
    try {
      final abis = await _engine.supportedAbis();
      final asset = UpdateRepository.pickApk(release.assets, abis);
      if (asset == null) {
        state = _step(UpdateStatus.error, release, message: 'No APK found in this release');
        return;
      }

      state = _step(UpdateStatus.downloading, release);
      final dir = await _engine.cacheDir();
      final file = await _repo.download(asset, '$dir/update', (p) {
        if (p - state.progress >= 0.01 || p >= 1) state = state.copyWith(progress: p);
      });

      // Only an exact checksum match may continue. A missing or unreadable checksum
      // (null) is treated like a mismatch: an update that cannot be verified is never installed.
      final ok = await _repo.verify(file, release, asset.name);
      if (ok != true) {
        await file.delete();
        state = _step(
          UpdateStatus.error,
          release,
          message: ok == false
              ? 'Checksum did not match. Update canceled for your safety.'
              : 'Could not verify this update. Update canceled for your safety.',
        );
        return;
      }

      _apkPath = file.path;
      state = _step(UpdateStatus.ready, release, progress: 1);
      // After "Later" the installer must not pop up over whatever the user is doing now.
      if (!state.dismissed) await install();
    } catch (_) {
      state = _step(UpdateStatus.error, release, message: 'Update failed. Check your connection.');
    } finally {
      _startingUpdate = false;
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
