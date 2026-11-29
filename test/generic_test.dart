import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/engine/engine_channel.dart';
import 'package:nexbyte/data/engine/engine_errors.dart';
import 'package:nexbyte/data/platforms/generic_handler.dart';
import 'package:nexbyte/data/platforms/platform_registry.dart';

void main() {
  const generic = GenericHandler();

  group('generic fallback handler', () {
    test('matches any http or https link, nothing else', () {
      expect(generic.matches(Uri.parse('https://example.org/video')), isTrue);
      expect(generic.matches(Uri.parse('http://media.example.net/a/b?c=d')), isTrue);
      expect(generic.matches(Uri.parse('ftp://example.org/file')), isFalse);
      expect(generic.matches(Uri.parse('file:///sdcard/a.mp4')), isFalse);
      expect(generic.matches(Uri.parse('https:///no-host')), isFalse);
    });

    test('is last in the registry and is not listed on Home', () {
      expect(platformRegistry.handlers.last.isGeneric, isTrue);
      expect(platformRegistry.handlers.where((h) => h.isGeneric).length, 1);
      expect(platformRegistry.listed.any((h) => h.isGeneric), isFalse);
      expect(platformRegistry.listed.length, 15);
    });

    test('the 15 curated sites are matched before the fallback', () {
      const expected = {
        'https://www.youtube.com/watch?v=abc123': 'youtube',
        'https://youtu.be/abc123': 'youtube',
        'https://www.instagram.com/p/abc/': 'instagram',
        'https://www.facebook.com/watch/?v=1': 'facebook',
        'https://fb.watch/abc/': 'facebook',
        'https://www.pinterest.com/pin/123456789/': 'pinterest',
        'https://vimeo.com/123456789': 'vimeo',
        'https://dai.ly/x8k5ayd': 'dailymotion',
        'https://soundcloud.com/artist/track': 'soundcloud',
        'https://www.tiktok.com/@a/video/1234567890': 'tiktok',
        'https://www.reddit.com/r/a/comments/abc/t/': 'reddit',
        'https://www.twitch.tv/videos/1234567890': 'twitch',
        'https://www.bilibili.com/video/BV1xx411c7mD': 'bilibili',
        'https://x.com/a/status/1': 'x',
        'https://www.threads.net/@a/post/abc': 'threads',
        'https://www.snapchat.com/spotlight/abc': 'snapchat',
        'https://www.linkedin.com/posts/a-b_c-activity-1-x': 'linkedin',
      };
      for (final e in expected.entries) {
        expect(resolveLink(e.key).handler?.id, e.value, reason: e.key);
      }
    });

    test('look-alike addresses of a curated site fall to the fallback', () {
      expect(resolveLink('https://youtube.com.example.com/watch?v=abc').handler?.id, 'generic');
      expect(resolveLink('https://notinstagram.com/p/abc/').handler?.id, 'generic');
    });

    test('a link without a scheme is accepted like before', () {
      final r = resolveLink('media.example.org/clip/1');
      expect(r.status, LinkStatus.ok);
      expect(r.handler?.id, 'generic');
      expect(r.uri.toString(), 'https://media.example.org/clip/1');
    });

    test('the link is passed to yt-dlp unchanged and one link means one file', () {
      final u = Uri.parse('https://example.org/watch?v=1&t=5#x');
      expect(generic.normalize(u), u);
      expect(generic.infoArgs, contains('--no-playlist'));
      expect(generic.downloadArgs, contains('--no-playlist'));
      expect(generic.audioOnly, isFalse);
    });

    test('a download is named after the address of the site', () {
      expect(generic.platformNameFor(Uri.parse('https://www.Example.org/a')), 'example.org');
      expect(generic.platformNameFor(Uri.parse('https://media.example.org/a')), 'media.example.org');
    });

    test('a curated site keeps its own display name', () {
      final yt = resolveLink('https://youtu.be/abc123').handler!;
      expect(yt.platformNameFor(Uri.parse('https://youtu.be/abc123')), 'YouTube');
    });

    test('a failed read reaches the caller with the engine error', () async {
      final engine = _FailingEngine(EngineException('unknown', 'ERROR: [generic] Unable to download webpage: HTTP Error 404'));
      await expectLater(
        generic.fetchInfo(Uri.parse('https://example.org/video'), engine),
        throwsA(isA<EngineException>().having((e) => e.message, 'message', contains('HTTP Error 404'))),
      );
      expect(engine.urls, ['https://example.org/video']);
    });
  });

  group('error messages for sites without a handler', () {
    test('yt-dlp\'s own error is shown with the honest note', () {
      final e = EngineException('unsupported', 'ERROR: Unsupported URL: https://example.org/video');
      final m = friendlyError(e, generic: true);
      expect(m, startsWith('Unsupported URL: https://example.org/video'));
      expect(m, endsWith(genericSiteNote));
      expect(genericSiteNote, contains('login'));
      expect(genericSiteNote, contains('regions'));
    });

    test('an unknown failure shows the engine text too', () {
      final e = EngineException('unknown', 'ERROR: [generic] Unable to download webpage: HTTP Error 403: Forbidden');
      expect(friendlyError(e, generic: true), startsWith('[generic] Unable to download webpage: HTTP Error 403: Forbidden'));
    });

    test('without any engine text the usual message is used with the note', () {
      final e = EngineException('unknown', '');
      expect(friendlyError(e, generic: true), '${errorMessages[ErrorCode.unknown]}\n\n$genericSiteNote');
    });

    test('errors that already have a clear message keep it', () {
      for (final code in [
        ErrorCode.loginRequired,
        ErrorCode.geoBlocked,
        ErrorCode.private,
        ErrorCode.network,
        ErrorCode.timeout,
        ErrorCode.noSpace,
      ]) {
        expect(friendlyError(EngineException(code, 'raw'), generic: true), errorMessages[code], reason: code);
      }
    });

    test('curated sites and the default call are unchanged', () {
      final e = EngineException('unknown', 'ERROR: something');
      expect(friendlyError(e), errorMessages[ErrorCode.unknown]);
      expect(friendlyError(EngineException('unsupported', 'x')), 'Site not supported yet');
      expect(friendlyError(e, generic: false), errorMessages[ErrorCode.unknown]);
    });

    test('engineDetail keeps one clean line', () {
      expect(engineDetail(''), '');
      expect(engineDetail('  \n '), '');
      expect(engineDetail('ERROR: Unsupported URL: https://a.b/c'), 'Unsupported URL: https://a.b/c');
      expect(
        engineDetail('WARNING: x\nERROR: [generic] Unable to extract; please report this issue on https://github.com/yt-dlp/yt-dlp/issues'),
        '[generic] Unable to extract',
      );
      expect(engineDetail('plain text only'), 'plain text only');
      expect(engineDetail('ERROR: ${'a' * 400}').length, lessThanOrEqualTo(221));
    });
  });
}

/// An engine whose every read fails with [error]; remembers the links it was asked for.
class _FailingEngine extends EngineChannel {
  _FailingEngine(this.error);

  final EngineException error;
  final urls = <String>[];

  @override
  Future<Map<String, dynamic>> getInfo(String url, List<String> args,
      {Duration timeout = const Duration(seconds: 45)}) async {
    urls.add(url);
    throw error;
  }
}
