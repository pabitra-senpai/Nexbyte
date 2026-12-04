import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_log.dart';
import '../../data/engine/engine_channel.dart';
import '../../data/engine/engine_errors.dart';
import '../../data/models/media_models.dart';
import '../../data/repositories/prefs.dart';
import '../downloads/downloads_provider.dart';
import 'app_info_provider.dart';
import 'engine_busy_provider.dart';
import 'settings_provider.dart';

/// Outcome of one yt-dlp check. [busy], [skipped] and [needsMobileData] mean nothing was done:
/// [needsMobileData] = a manual update was asked for off Wi-Fi, and the person has to agree first.
enum EngineCheck { updated, upToDate, failed, busy, skipped, needsMobileData }

class EngineUpdateState {
  const EngineUpdateState({this.running = false, this.checkedAt, this.last, this.error});

  final bool running;

  /// When the last check finished (also when it failed).
  final DateTime? checkedAt;

  /// Result of that check: updated, upToDate or failed.
  final EngineCheck? last;

  /// Friendly message of the last failure.
  final String? error;

  EngineUpdateState copyWith({bool? running}) =>
      EngineUpdateState(running: running ?? this.running, checkedAt: checkedAt, last: last, error: error);
}

/// The one place that updates yt-dlp. Used by the daily auto-update (engineBootProvider)
/// and by the "Update yt-dlp" row in Settings, so both follow the same rules:
/// never while a download is running, and downloads wait while the update runs.
class EngineUpdateNotifier extends Notifier<EngineUpdateState> {
  static const _keyOk = 'engine_updated_at'; // last successful check (the 24 h timer)
  static const _keyChecked = 'engine_checked_at'; // last check of any result (shown in Settings)
  static const _keyLast = 'engine_last';
  static const _keyFailed = 'engine_failed_at'; // last failed check (spaces out automatic retries)

  /// Reserved before the first await so two taps cannot start two engine updates.
  bool _checking = false;

  @override
  EngineUpdateState build() {
    final p = ref.read(sharedPrefsProvider);
    final at = p.getInt(_keyChecked);
    return EngineUpdateState(
      checkedAt: at == null ? null : DateTime.fromMillisecondsSinceEpoch(at),
      last: switch (p.getString(_keyLast)) {
        'updated' => EngineCheck.updated,
        'upToDate' => EngineCheck.upToDate,
        'failed' => EngineCheck.failed,
        _ => null,
      },
    );
  }

  /// True when the last successful check is 24 hours old (or there never was one).
  /// After a failed check the background update waits 3 hours, so a broken connection
  /// or server is not hit again at every app start.
  bool get autoDue {
    final p = ref.read(sharedPrefsProvider);
    final now = DateTime.now().millisecondsSinceEpoch;
    final failed = p.getInt(_keyFailed) ?? 0;
    if (now - failed < const Duration(hours: 3).inMilliseconds) return false;
    return now - (p.getInt(_keyOk) ?? 0) >= const Duration(hours: 24).inMilliseconds;
  }

  bool get _downloading => ref.read(downloadsProvider).any((t) => t.status == DownloadStatus.downloading);

  /// [auto] = the background check: it honors "Update yt-dlp automatically" and only ever runs
  /// on Wi-Fi. A manual check (auto: false) is the user's explicit choice, but off Wi-Fi it
  /// returns [EngineCheck.needsMobileData] until the person agrees ([allowMobileData]).
  Future<EngineCheck> check({required bool auto, bool allowMobileData = false}) async {
    if (_checking || state.running || _downloading) return EngineCheck.busy;
    // The "running" flag is set after the Wi-Fi check below. Reserve the operation now,
    // otherwise two taps can both reach updateEngine() and race on the engine files.
    _checking = true;
    try {
      final engine = ref.read(engineProvider);

      if (auto) {
        if (!ref.read(settingsProvider).autoUpdateEngine) return EngineCheck.skipped;
        try {
          if (!await engine.isWifi()) return EngineCheck.skipped;
        } catch (_) {
          return EngineCheck.skipped;
        }
        // A download may have started while Wi-Fi was being checked.
        if (state.running || _downloading) return EngineCheck.busy;
      } else if (!allowMobileData) {
        var wifi = true; // if the connection type cannot be read, do not block the person
        try {
          wifi = await engine.isWifi();
        } catch (_) {}
        if (!wifi) return EngineCheck.needsMobileData;
        if (state.running || _downloading) return EngineCheck.busy;
      }

      state = state.copyWith(running: true);
      ref.read(engineBusyProvider.notifier).set(true);
      try {
        final r = await engine.updateEngine();
        final result = r['status'] == 'ALREADY_UP_TO_DATE' ? EngineCheck.upToDate : EngineCheck.updated;
        await _finish(result);
        ref.invalidate(engineVersionProvider);
        return result;
      } catch (e) {
        AppLog.add('engine update failed', '${errorCodeOf(e)} · ${e is EngineException ? e.message : e}');
        await _finish(EngineCheck.failed, error: friendlyEngineUpdateError(e));
        return EngineCheck.failed;
      } finally {
        ref.read(engineBusyProvider.notifier).set(false);
      }
    } finally {
      _checking = false;
    }
  }

  Future<void> _finish(EngineCheck result, {String? error}) async {
    final now = DateTime.now();
    final p = ref.read(sharedPrefsProvider);
    await p.setInt(_keyChecked, now.millisecondsSinceEpoch);
    await p.setString(_keyLast, result.name);
    if (result == EngineCheck.failed) {
      await p.setInt(_keyFailed, now.millisecondsSinceEpoch);
    } else {
      await p.setInt(_keyOk, now.millisecondsSinceEpoch);
      await p.remove(_keyFailed);
    }
    state = EngineUpdateState(checkedAt: now, last: result, error: error);
  }
}

final engineUpdateProvider = NotifierProvider<EngineUpdateNotifier, EngineUpdateState>(EngineUpdateNotifier.new);
