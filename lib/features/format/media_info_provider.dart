import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/engine/engine_channel.dart';
import '../../data/engine/engine_errors.dart';
import '../../data/models/media_models.dart';
import '../../data/platforms/platform_registry.dart';

class _CacheEntry {
  const _CacheEntry(this.info, this.fetchedAt);

  final MediaInfo info;
  final DateTime fetchedAt;
}

/// Link details kept in memory, so opening the same link again does not run yt-dlp again.
///
/// - Younger than [freshFor]: returned as is, no request at all.
/// - Older than that but younger than [staleFor]: returned at once, and refreshed in the
///   background so the next visit has new data. A failed refresh keeps the old entry.
/// - Older still, or never loaded: fetched normally.
/// Failures are never cached (Retry must run again). One request per link at a time.
class MediaInfoCache {
  MediaInfoCache({
    this.freshFor = const Duration(minutes: 15),
    this.staleFor = const Duration(hours: 1),
    this.maxEntries = 30,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final Duration freshFor;
  final Duration staleFor;
  final int maxEntries;
  final DateTime Function() _now;

  final Map<String, _CacheEntry> _entries = {};
  final Map<String, Future<MediaInfo>> _inflight = {};

  Future<MediaInfo> get(String key, Future<MediaInfo> Function() fetch) {
    final hit = _entries[key];
    if (hit != null) {
      final age = _now().difference(hit.fetchedAt);
      if (age <= freshFor) return Future.value(hit.info);
      if (age <= staleFor) {
        unawaited(_load(key, fetch).then<void>((_) {}, onError: (Object _) {}));
        return Future.value(hit.info);
      }
      _entries.remove(key);
    }
    return _load(key, fetch);
  }

  Future<MediaInfo> _load(String key, Future<MediaInfo> Function() fetch) {
    return _inflight[key] ??= fetch().then((info) {
      _entries.remove(key); // re-insert last, so the oldest entry is always first
      _entries[key] = _CacheEntry(info, _now());
      while (_entries.length > maxEntries) {
        _entries.remove(_entries.keys.first);
      }
      return info;
    }).whenComplete(() {
      // Block body on purpose: an arrow would return the removed Future (this very one),
      // and whenComplete would then wait on itself forever.
      _inflight.remove(key);
    });
  }

  void clear() {
    _entries.clear();
    _inflight.clear();
  }
}

final MediaInfoCache mediaInfoCache = MediaInfoCache();

/// Loads title, thumbnail and available formats for a link (see [MediaInfoCache]).
final mediaInfoProvider = FutureProvider.autoDispose.family<MediaInfo, String>((ref, url) async {
  final uri = Uri.parse(url);
  final handler = platformRegistry.find(uri);
  if (handler == null) throw EngineException(ErrorCode.unsupported, 'Unsupported URL');
  final target = handler.normalize(uri);
  final engine = ref.read(engineProvider);
  return mediaInfoCache.get(
    target.toString(),
    () => handler.fetchInfo(target, engine).timeout(
          const Duration(seconds: 120),
          onTimeout: () => throw EngineException(ErrorCode.timeout, 'Request took too long'),
        ),
  );
});
