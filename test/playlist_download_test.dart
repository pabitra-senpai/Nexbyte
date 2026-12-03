import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/data/platforms/platform_handler.dart';
import 'package:nexbyte/features/format/download_request_builder.dart';

/// A handler that sets everything the builder must copy into a request.
class _SiteHandler extends PlatformHandler {
  const _SiteHandler();
  @override
  String get id => 'site';
  @override
  String get displayName => 'Site';
  @override
  bool get enabled => true;
  @override
  bool matches(Uri uri) => true;
  @override
  List<String> get downloadArgs => const ['--referer', 'https://site.test/'];
  @override
  Map<String, String> get requestHeaders => const {'Referer': 'https://site.test/'};
  @override
  String? get userAgent => 'NxTest/1.0';
}

MediaInfo _info() => const MediaInfo(
      id: 'list1',
      author: 'Me',
      sourceUrl: 'https://site.test/list',
      title: 'My list',
      platformId: 'site',
      platformName: 'Site',
      thumbnailUrl: 'https://site.test/list.jpg',
    );

void main() {
  group('buildDownloadRequest', () {
    test('copies the site arguments, headers and User-Agent (playlist item)', () {
      final r = buildDownloadRequest(
        info: _info(),
        handler: const _SiteHandler(),
        kind: MediaKind.video,
        url: 'https://site.test/v1',
        title: 'Video 1',
        optionLabel: '720p',
        height: 720,
        batchId: 'b1',
        batchTitle: 'My list',
      );
      expect(r.url, 'https://site.test/v1');
      expect(r.title, 'Video 1');
      expect(r.extraArgs, ['--referer', 'https://site.test/']);
      expect(r.httpHeaders, {'Referer': 'https://site.test/'});
      expect(r.userAgent, 'NxTest/1.0');
      expect(r.batchId, 'b1');
      expect(r.height, 720);
      expect(r.subtitles, isFalse);
    });

    test('captions are on exactly when languages are given', () {
      final on = buildDownloadRequest(
        info: _info(),
        handler: null,
        kind: MediaKind.video,
        optionLabel: 'Best',
        subtitleLangs: ['en', 'bn'],
      );
      expect(on.subtitles, isTrue);
      expect(on.subtitleLangs, ['en', 'bn']);

      final off = buildDownloadRequest(info: _info(), handler: null, kind: MediaKind.video, optionLabel: 'Best');
      expect(off.subtitles, isFalse);
      expect(off.subtitleLangs, isEmpty);
    });

    test('falls back to the page url, title and thumbnail; no handler means no extras', () {
      final r = buildDownloadRequest(info: _info(), handler: null, kind: MediaKind.video, optionLabel: 'Best');
      expect(r.url, 'https://site.test/list');
      expect(r.title, 'My list');
      expect(r.thumbnailUrl, 'https://site.test/list.jpg');
      expect(r.extraArgs, isEmpty);
      expect(r.httpHeaders, isEmpty);
      expect(r.userAgent, isNull);
    });
  });

  group('playlist confirmations', () {
    test('mobile data: asks from 20 videos, never on Wi-Fi', () {
      expect(playlistNeedsMobileConfirm(count: 19, onWifi: false), isFalse);
      expect(playlistNeedsMobileConfirm(count: 20, onWifi: false), isTrue);
      expect(playlistNeedsMobileConfirm(count: 200, onWifi: false), isTrue);
      expect(playlistNeedsMobileConfirm(count: 200, onWifi: true), isFalse);
    });

    test('bulk confirm: asks once from 20 selected videos', () {
      expect(playlistNeedsBulkConfirm(count: 19), isFalse);
      expect(playlistNeedsBulkConfirm(count: 20), isTrue);
      expect(playlistNeedsBulkConfirm(count: 200), isTrue);
    });

    test('estimate is per kind and null for nothing selected', () {
      expect(playlistEstimateBytes(count: 0, audio: false), isNull);
      expect(playlistEstimateBytes(count: 10, audio: false), 10 * kPlaylistVideoEstimateBytes);
      expect(playlistEstimateBytes(count: 10, audio: true), 10 * kPlaylistAudioEstimateBytes);
    });

    test('low storage uses the same "room twice" rule and ignores unknowns', () {
      const gb = 1024 * 1024 * 1024;
      expect(playlistLowSpace(freeBytes: 1 * gb, estimateBytes: 1 * gb), isTrue); // 2 GB needed
      expect(playlistLowSpace(freeBytes: 3 * gb, estimateBytes: 1 * gb), isFalse);
      expect(playlistLowSpace(freeBytes: null, estimateBytes: 1 * gb), isFalse);
      expect(playlistLowSpace(freeBytes: 1 * gb, estimateBytes: null), isFalse);
    });
  });
}
