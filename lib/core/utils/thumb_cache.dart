import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// Keeps thumbnails on the phone so they still show without internet.
/// A thumbnail is downloaded once (the first time it is needed or when a download is added),
/// saved as a small file, and read from disk after that.
class ThumbCache {
  ThumbCache._();

  static final Map<String, File> _memo = {};
  static final Map<String, Future<File?>> _inflight = {};

  /// Instant answer if this thumbnail was already loaded in this session.
  static File? peek(String url) => _memo[url];

  /// Returns the saved file, downloading it first if needed. Null when it is not
  /// saved yet and the download fails (for example, no internet).
  static Future<File?> get(String url) {
    final hit = _memo[url];
    if (hit != null) return Future.value(hit);
    return _inflight[url] ??= _load(url).whenComplete(() => _inflight.remove(url));
  }

  static Directory _dir() {
    final tmp = Directory.systemTemp;
    // On Android the temp folder is the app's cache folder. Use the "files" folder next to it,
    // so "Clear cache" does not remove the thumbnails.
    if (Platform.isAndroid) return Directory('${tmp.parent.path}/files/nx_thumbs');
    return Directory('${tmp.path}/nx_thumbs');
  }

  static String _key(String url) => sha1.convert(utf8.encode(url)).toString();

  static Future<File?> _load(String url) async {
    try {
      final uri = Uri.tryParse(url);
      if (uri == null || !uri.hasScheme) return null;
      final dir = _dir();
      final file = File('${dir.path}/${_key(url)}');
      if (await file.exists() && await file.length() > 0) {
        _memo[url] = file;
        return file;
      }
      await dir.create(recursive: true);
      final client = HttpClient()
        ..userAgent = 'Nexbyte'
        ..connectionTimeout = const Duration(seconds: 12);
      try {
        final req = await client.getUrl(uri);
        final res = await req.close();
        if (res.statusCode != 200) {
          await res.drain<void>();
          return null;
        }
        final tmp = File('${file.path}.tmp');
        await res.pipe(tmp.openWrite());
        await tmp.rename(file.path);
        _memo[url] = file;
        return file;
      } finally {
        client.close(force: true);
      }
    } catch (_) {
      return null;
    }
  }
}
