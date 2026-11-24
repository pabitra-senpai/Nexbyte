import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/engine/engine_channel.dart';
import '../../data/models/media_models.dart';
import '../../data/repositories/prefs.dart';
import '../downloads/downloads_provider.dart';
import 'app_info_provider.dart';
import 'settings_provider.dart';

/// Runs once when the app starts:
///  1. Warms up the engine (unpacks Python + ffmpeg), so the first link does not wait for it.
///  2. Updates yt-dlp in the background at most once every 24 hours, because sites
///     (YouTube especially) change often and old yt-dlp versions stop working.
final engineBootProvider = FutureProvider<void>((ref) async {
  final engine = ref.read(engineProvider);
  final prefs = ref.read(sharedPrefsProvider);

  try {
    await engine.init();
  } catch (_) {
    return;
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

  const key = 'engine_updated_at';
  final now = DateTime.now().millisecondsSinceEpoch;
  final last = prefs.getInt(key) ?? 0;
  if (now - last < const Duration(hours: 24).inMilliseconds) return;

  // Let the app settle first, and never update while something is downloading.
  await Future<void>.delayed(const Duration(seconds: 8));
  final busy = ref.read(downloadsProvider).any((t) => t.status == DownloadStatus.downloading);
  if (busy) return;
  if (ref.read(settingsProvider).wifiOnly && !await engine.isWifi()) return;

  try {
    await engine.updateEngine();
    await prefs.setInt(key, now);
    ref.invalidate(engineVersionProvider);
  } catch (_) {
    // Silent: it will try again next launch.
  }
});
