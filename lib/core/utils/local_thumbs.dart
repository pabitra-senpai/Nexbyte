import 'dart:collection';

import 'package:flutter/services.dart';

/// Small previews of SAVED pictures, made by the phone from the saved file itself.
///
/// A saved picture needs no web address to be shown: the file is right there. Reading it
/// can never show another picture, never needs internet and never breaks when a site's link
/// expires. That is why the Library and Home use this for pictures instead of an address.
///
/// The native side (MediaStoreSaver.thumbnailBytes) decodes the file at about [size] pixels.
class LocalThumbs {
  LocalThumbs._();

  /// Replaced in tests. Returns null when the file is gone or cannot be decoded.
  static Future<Uint8List?> Function(String uri, String path, int size) loader = _native;

  static const _channel = MethodChannel('nexbyte/engine');
  static const _maxEntries = 80;

  static final LinkedHashMap<String, Uint8List> _memo = LinkedHashMap();
  static final Map<String, Future<Uint8List?>> _inflight = {};

  /// Same file and size = same entry. The saved file is what identifies the picture.
  static String keyFor(String uri, String path, int size) => '$size|$path|$uri';

  /// Instant answer if this preview was already made in this session.
  static Uint8List? peek(String uri, String path, int size) {
    final k = keyFor(uri, path, size);
    final hit = _memo.remove(k);
    if (hit != null) _memo[k] = hit; // most recently used goes last
    return hit;
  }

  static Future<Uint8List?> get(String uri, String path, {int size = 256}) {
    final hit = peek(uri, path, size);
    if (hit != null) return Future.value(hit);
    final k = keyFor(uri, path, size);
    // The callback must NOT return the removed future (an arrow body would): whenComplete
    // waits for a returned future, and this one is the future whenComplete itself gives back.
    return _inflight[k] ??= _load(k, uri, path, size).whenComplete(() {
      _inflight.remove(k);
    });
  }

  static Future<Uint8List?> _load(String key, String uri, String path, int size) async {
    try {
      final bytes = await loader(uri, path, size);
      if (bytes == null || bytes.isEmpty) return null;
      _memo[key] = bytes;
      while (_memo.length > _maxEntries) {
        _memo.remove(_memo.keys.first);
      }
      return bytes;
    } catch (_) {
      return null; // not Android, or the file is gone: the icon is shown instead
    }
  }

  /// Forget everything (a file was deleted or replaced).
  static void clear() {
    _memo.clear();
    _inflight.clear();
  }

  static Future<Uint8List?> _native(String uri, String path, int size) =>
      _channel.invokeMethod<Uint8List>('loadThumbnail', {'uri': uri, 'path': path, 'size': size});
}
