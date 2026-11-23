import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/engine/engine_channel.dart';
import '../../data/engine/engine_errors.dart';
import '../../data/models/media_models.dart';
import '../../data/platforms/platform_registry.dart';

/// Loads title, thumbnail and available formats for a link.
///
/// The result is kept for 5 minutes, so going back and opening the same link
/// again is instant instead of running yt-dlp a second time. Errors are not kept.
final mediaInfoProvider = FutureProvider.autoDispose.family<MediaInfo, String>((ref, url) async {
  final link = ref.keepAlive();
  final timer = Timer(const Duration(minutes: 5), link.close);
  ref.onDispose(timer.cancel);

  try {
    final uri = Uri.parse(url);
    final handler = platformRegistry.find(uri);
    if (handler == null) throw EngineException('unsupported', 'Unsupported URL');
    return await handler.fetchInfo(handler.normalize(uri), ref.read(engineProvider)).timeout(
          const Duration(seconds: 120),
          onTimeout: () => throw EngineException('timeout', 'Request took too long'),
        );
  } catch (_) {
    link.close(); // do not cache failures: Retry must run again
    rethrow;
  }
});
