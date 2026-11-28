import 'dart:async';
import 'dart:io';

/// The size of a file on a server, read without downloading it (a HEAD request; if the server
/// refuses that, a request for the first byte). null = unknown or the server did not answer.
Future<int?> fetchRemoteSize(
  String url, {
  Map<String, String> headers = const {},
  String? userAgent,
}) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme) return null;
  final client = HttpClient()
    ..userAgent = userAgent ?? 'Nexbyte'
    ..connectionTimeout = const Duration(seconds: 8);
  const wait = Duration(seconds: 8);
  try {
    final head = await client.headUrl(uri);
    headers.forEach(head.headers.set);
    final res = await head.close().timeout(wait);
    await res.drain<void>();
    if (res.statusCode < 400 && res.contentLength > 0) return res.contentLength;

    final get = await client.getUrl(uri);
    headers.forEach(get.headers.set);
    get.headers.set('Range', 'bytes=0-0');
    final res2 = await get.close().timeout(wait);
    // "bytes 0-0/12345": the number after the slash is the whole size.
    final total = int.tryParse((res2.headers.value('content-range') ?? '').split('/').last);
    if (total != null && total > 0) return total;
    return res2.statusCode == 200 && res2.contentLength > 0 ? res2.contentLength : null;
  } catch (_) {
    return null;
  } finally {
    // force: a server that ignored the Range must not be read to the end.
    client.close(force: true);
  }
}
