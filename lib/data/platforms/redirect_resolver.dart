import 'dart:io';

/// Follows the redirects of a short link (for example `on.soundcloud.com/...`) and returns
/// the link it ends at, or null when it could not be followed.
///
/// [isDone] is asked for every new address; the first one it accepts ends the search early
/// (the page behind it is never opened). Only the redirect answers are read, no page content.
Future<Uri?> followRedirects(Uri start, {bool Function(Uri)? isDone, int maxHops = 6}) async {
  const ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/124.0.0.0 Safari/537.36';
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 8)
    ..userAgent = ua;
  try {
    var current = start;
    for (var hop = 0; hop < maxHops; hop++) {
      final req = await client.getUrl(current).timeout(const Duration(seconds: 8));
      req.followRedirects = false;
      req.headers.set(HttpHeaders.acceptLanguageHeader, 'en-US,en;q=0.9');
      final res = await req.close().timeout(const Duration(seconds: 8));
      await res.drain<void>().timeout(const Duration(seconds: 8));
      if (!res.isRedirect) return current == start ? null : current;
      final loc = res.headers.value(HttpHeaders.locationHeader);
      if (loc == null || loc.isEmpty) return null;
      current = current.resolve(loc);
      if (isDone != null && isDone(current)) return current;
    }
    return null;
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}
