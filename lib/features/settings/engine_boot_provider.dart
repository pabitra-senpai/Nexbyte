import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_log.dart';
import '../../data/engine/engine_channel.dart';
import '../../data/models/media_models.dart';
import '../downloads/downloads_provider.dart';
import 'engine_update_provider.dart';
import 'settings_provider.dart';

/// Runs once when the app starts:
///  1. Warms up the engine (unpacks Python + ffmpeg), so the first link does not wait for it.
///  2. Updates yt-dlp in the background at most once every 24 hours, on Wi-Fi only, if
///     "Update yt-dlp automatically" is on (Settings), because sites (YouTube especially) change often and old yt-dlp
///     versions stop working. The result and version are shown in Settings.
final engineBootProvider = FutureProvider<void>((ref) async {
  final engine = ref.read(engineProvider);

  try {
    await engine.init();
  } catch (_) {
    // A transient init failure must not skip the individually guarded recovery steps
    // below: completed downloads and stale temp files still need to be handled.
    AppLog.add('engine', 'Init failed; recovery steps still run');
  }

  // Downloads that finished while the app was closed (the native side kept the record).
  try {
    final done = await engine.drainCompleted();
    if (done.isNotEmpty) ref.read(downloadsProvider.notifier).restoreCompleted(done);
  } catch (_) {
    // Not fatal: the records stay on disk and are picked up on the next launch.
  }

  // Leftover temp files of downloads that were killed with the app. Tasks still in the list
  // (queued, paused, failed) keep theirs, so Resume / Retry can continue from them.
  try {
    final keep = [
      for (final t in ref.read(downloadsProvider))
        if (t.status != DownloadStatus.completed) t.id,
    ];
    await engine.cleanStaleTemp(keepTaskIds: keep);
  } catch (_) {
    // Not fatal: it runs again on the next launch.
  }

  final updates = ref.read(engineUpdateProvider.notifier);
  if (!ref.read(settingsProvider).autoUpdateEngine || !updates.autoDue) return;

  // Let the app settle first. check() skips by itself while a download runs, when Wi-Fi only
  // is on without Wi-Fi, or when the setting was turned off in the meantime.
  await Future<void>.delayed(const Duration(seconds: 8));
  await updates.check(auto: true);
});
