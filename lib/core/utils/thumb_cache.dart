import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

/// Keeps thumbnails on the phone so they still show without internet.
/// A thumbnail is downloaded once (the first time it is needed or when a download is added),
/// saved as a small file, and read from disk after that.
///
/// Loading is made to be quick and to recover by itself:
///  - one shared connection pool instead of a new connection per picture,
///  - at most [_maxParallel] pictures at a time, so a long list does not start 30 requests at once,
///  - a time limit for the WHOLE download (a stalled link used to hang for ever),
///  - only real pictures are saved (an error page answered with "200" is not kept),
///  - a failure is not remembered for long: [retryTick] changes when the internet is back, so
///    pictures that failed before are tried again.
class ThumbCache {
  ThumbCache._();

  static final Map<String, File> _memo = {};
  static final Map<String, Future<File?>> _inflight = {};

  /// Counts up whenever waiting thumbnails should try again (the connection came back).
  /// Widgets that are showing an icon because a picture failed listen to this.
  static final ValueNotifier<int> retryTick = ValueNotifier<int>(0);

  /// Called when the connection changes to "online".
  static void retryFailed() {
    _failedAt.clear();
    retryTick.value++;
  }

  /// A failed address is not tried again for this long (unless [retryFailed] is called),
  /// so a broken link cannot keep the network busy.
  static const _failureCooldown = Duration(seconds: 8);
  static final Map<String, DateTime> _failedAt = {};

  static const _maxParallel = 4;
  static const _maxBytes = 12 * 1024 * 1024;
  static const _totalTimeout = Duration(seconds: 25);
  static int _running = 0;
  static final Queue<Completer<void>> _waiting = Queue();

  static HttpClient? _client;
  static HttpClient _http() => _client ??= (HttpClient()
    // Some picture servers refuse unknown clients; a normal browser name is accepted everywhere.
    ..userAgent = 'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) '
        'Chrome/124.0 Mobile Safari/537.36'
    ..connectionTimeout = const Duration(seconds: 10)
    ..idleTimeout = const Duration(seconds: 20)
    ..maxConnectionsPerHost = _maxParallel);

  /// Instant answer if this thumbnail was already loaded in this session.
  static File? peek(String url) => _memo[url];

  /// Returns the saved file, downloading it first if needed. Null when it is not
  /// saved yet and the download fails (for example, no internet).
  static Future<File?> get(String url) {
    final hit = _memo[url];
    if (hit != null) return Future.value(hit);
    final failed = _failedAt[url];
    if (failed != null && DateTime.now().difference(failed) < _failureCooldown) {
      return Future.value(null);
    }
    return _inflight[url] ??= _load(url).whenComplete(() {
      _inflight.remove(url);
    });
  }

  static Directory _dir() {
    final tmp = Directory.systemTemp;
    // On Android the temp folder is the app's cache folder. Use the "files" folder next to it,
    // so "Clear cache" does not remove the thumbnails.
    if (Platform.isAndroid) return Directory('${tmp.parent.path}/files/nx_thumbs');
    return Directory('${tmp.path}/nx_thumbs');
  }

  static String _key(String url) => sha1.convert(utf8.encode(url)).toString();

  static Future<void> _acquire() {
    if (_running < _maxParallel) {
      _running++;
      return Future.value();
    }
    final c = Completer<void>();
    _waiting.add(c);
    return c.future;
  }

  static void _release() {
    if (_waiting.isNotEmpty) {
      _waiting.removeFirst().complete(); // the slot goes straight to the next one
    } else {
      _running--;
    }
  }

  static Future<File?> _load(String url) async {
    try {
      final uri = Uri.tryParse(url);
      if (uri == null || !uri.hasScheme) return null;
      final dir = _dir();
      final file = File('${dir.path}/${_key(url)}');
      // Already on the phone: no waiting in line, no network.
      if (await file.exists() && await file.length() > 0) {
        _memo[url] = file;
        return file;
      }
      await _acquire();
      try {
        final saved = await _download(uri, dir, file).timeout(_totalTimeout);
        if (saved) {
          _failedAt.remove(url);
          _memo[url] = file;
          return file;
        }
      } finally {
        _release();
      }
    } catch (_) {
      // fall through: counted as a failure below
    }
    _failedAt[url] = DateTime.now();
    return null;
  }

  static Future<bool> _download(Uri uri, Directory dir, File file) async {
    await dir.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    try {
      final req = await _http().getUrl(uri);
      req.headers.set(HttpHeaders.acceptHeader, 'image/avif,image/webp,image/apng,image/*,*/*;q=0.8');
      final res = await req.close();
      if (res.statusCode != 200) {
        await res.drain<void>();
        return false;
      }
      // An error or login page that is answered with "200" is not a picture.
      final type = res.headers.contentType?.primaryType;
      if (type == 'text' || (type == 'application' && res.headers.contentType?.subType == 'json')) {
        await res.drain<void>();
        return false;
      }
      var size = 0;
      final sink = tmp.openWrite();
      try {
        await for (final chunk in res) {
          size += chunk.length;
          if (size > _maxBytes) throw const FileSystemException('thumbnail too large');
          sink.add(chunk);
        }
      } finally {
        await sink.close();
      }
      if (size == 0) {
        await tmp.delete();
        return false;
      }
      await tmp.rename(file.path);
      return true;
    } catch (_) {
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (_) {}
      return false;
    }
  }
}
