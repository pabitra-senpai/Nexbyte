import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/features/format/media_info_provider.dart';

MediaInfo _info(String title) => MediaInfo(
      id: 'a',
      sourceUrl: 'https://x/',
      platformId: 'youtube',
      platformName: 'YouTube',
      title: title,
      author: 'me',
    );

void main() {
  test('fresh entries are served without a new request', () async {
    var now = DateTime(2026, 1, 1, 12);
    final cache = MediaInfoCache(clock: () => now);
    var calls = 0;
    Future<MediaInfo> fetch() async => _info('v${++calls}');

    expect((await cache.get('k', fetch)).title, 'v1');
    now = now.add(const Duration(minutes: 10));
    expect((await cache.get('k', fetch)).title, 'v1');
    expect(calls, 1);
  });

  test('stale entries are shown at once and refreshed in the background', () async {
    var now = DateTime(2026, 1, 1, 12);
    final cache = MediaInfoCache(clock: () => now);
    var calls = 0;
    Future<MediaInfo> fetch() async => _info('v${++calls}');

    await cache.get('k', fetch);
    now = now.add(const Duration(minutes: 30)); // older than 15 min, younger than 1 h
    expect((await cache.get('k', fetch)).title, 'v1'); // old data, instantly
    await Future<void>.delayed(Duration.zero);
    expect(calls, 2); // refresh ran
    expect((await cache.get('k', fetch)).title, 'v2'); // next visit is fresh
  });

  test('very old entries and failures are not served from the cache', () async {
    var now = DateTime(2026, 1, 1, 12);
    final cache = MediaInfoCache(clock: () => now);
    var calls = 0;
    Future<MediaInfo> fetch() async => _info('v${++calls}');

    await cache.get('k', fetch);
    now = now.add(const Duration(hours: 2));
    expect((await cache.get('k', fetch)).title, 'v2');

    Future<MediaInfo> fail() async => throw Exception('boom');
    await expectLater(cache.get('other', fail), throwsException);
    expect((await cache.get('other', fetch)).title, 'v3'); // the failure was not kept
  });

  test('a failed background refresh keeps the old entry', () async {
    var now = DateTime(2026, 1, 1, 12);
    final cache = MediaInfoCache(clock: () => now);
    await cache.get('k', () async => _info('old'));
    now = now.add(const Duration(minutes: 30));
    expect((await cache.get('k', () async => throw Exception('rate limited'))).title, 'old');
    await Future<void>.delayed(Duration.zero);
    expect((await cache.get('k', () async => _info('never'))).title, 'old');
  });

  test('the same link is requested only once at a time', () async {
    final cache = MediaInfoCache();
    var calls = 0;
    Future<MediaInfo> fetch() async {
      calls++;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      return _info('x');
    }

    await Future.wait([cache.get('k', fetch), cache.get('k', fetch)]);
    expect(calls, 1);
  });
}
