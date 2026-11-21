import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_config.dart';
import '../../data/engine/engine_channel.dart';

/// Installed app version (from the Android package info).
final appVersionProvider = FutureProvider<String>((ref) async {
  try {
    return (await ref.read(engineProvider).appVersion()) ?? AppConfig.fallbackVersion;
  } catch (_) {
    return AppConfig.fallbackVersion;
  }
});

/// yt-dlp version. Re-read after updating the engine with `ref.invalidate`.
final engineVersionProvider = FutureProvider<String>((ref) async {
  try {
    return await ref.read(engineProvider).init();
  } catch (_) {
    return 'unavailable';
  }
});
