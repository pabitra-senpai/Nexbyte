import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/engine/engine_channel.dart';
import '../../data/engine/engine_errors.dart';
import '../../data/models/media_models.dart';
import '../../data/platforms/platform_registry.dart';

/// Loads title, thumbnail and available formats for a link.
final mediaInfoProvider = FutureProvider.autoDispose.family<MediaInfo, String>((ref, url) async {
  final uri = Uri.parse(url);
  final handler = platformRegistry.find(uri);
  if (handler == null) throw EngineException('unsupported', 'Unsupported URL');
  return handler.fetchInfo(handler.normalize(uri), ref.read(engineProvider));
});
