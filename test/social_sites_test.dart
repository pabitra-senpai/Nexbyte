import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/engine/engine_channel.dart';
import 'package:nexbyte/data/engine/engine_errors.dart';
import 'package:nexbyte/data/platforms/bilibili_handler.dart';
import 'package:nexbyte/data/platforms/platform_registry.dart';
import 'package:nexbyte/data/platforms/reddit_handler.dart';
import 'package:nexbyte/data/platforms/tiktok_handler.dart';
import 'package:nexbyte/data/platforms/twitch_handler.dart';
import 'package:nexbyte/data/platforms/upcoming_handlers.dart';

Uri u(String s) => Uri.parse(s);

void main() {
  group('TikTok', () {
    const h = TiktokHandler();

    test('matches its domains only', () {
      expect(h.matches(u('https://www.tiktok.com/@scout2015/video/6718335390845095173')), isTrue);
      expect(h.matches(u('https://vm.tiktok.com/ZMabc123/')), isTrue);
      expect(h.matches(u('https://m.tiktok.com/v/6718335390845095173.html')), isTrue);
      expect(h.matches(u('https://nottiktok.com/@a/video/1')), isFalse);
      expect(h.matches(u('https://tiktok.com.example.com/@a/video/1')), isFalse);
      expect(h.enabled, isTrue);
    });

    test('links are normalized to the video', () {
      String n(String s) => h.normalize(u(s)).toString();
      const want = 'https://www.tiktok.com/@scout2015/video/6718335390845095173';
      expect(n('$want?_t=8abc&_r=1&is_from_webapp=1&sender_device=pc'), want);
      expect(n('https://tiktok.com/@scout2015/video/6718335390845095173/'), want);
      expect(n('https://m.tiktok.com/v/6718335390845095173.html'), 'https://www.tiktok.com/@/video/6718335390845095173');
    });

    test('short links keep their host and lose the tracking', () {
      String n(String s) => h.normalize(u(s)).toString();
      expect(n('https://vm.tiktok.com/ZMabc123/?x=1'), 'https://vm.tiktok.com/ZMabc123/');
      expect(n('https://vt.tiktok.com/ZSabc123/'), 'https://vt.tiktok.com/ZSabc123/');
      expect(n('https://www.tiktok.com/t/ZTabc123/?x=1'), 'https://www.tiktok.com/t/ZTabc123/');
    });

    test('a person and a collection are lists, a video is not', () {
      expect(h.isPlaylist(u('https://www.tiktok.com/@scout2015/video/6718335390845095173')), isFalse);
      expect(h.isPlaylist(u('https://www.tiktok.com/@scout2015')), isTrue);
      expect(h.isPlaylist(u('https://www.tiktok.com/@scout2015/collection/best-123')), isTrue);
      expect(h.isPlaylist(u('https://vm.tiktok.com/ZMabc123/')), isFalse);
      expect(h.isPlaylist(u('https://www.tiktok.com/')), isFalse);
      expect(h.isPlaylist(u('https://www.tiktok.com/tag/funny')), isFalse);
    });
  });

  group('Reddit', () {
    const h = RedditHandler();

    test('matches its domains only', () {
      expect(h.matches(u('https://www.reddit.com/r/videos/comments/6rrwyj/title/')), isTrue);
      expect(h.matches(u('https://old.reddit.com/r/videos/comments/6rrwyj/title/')), isTrue);
      expect(h.matches(u('https://redd.it/6rrwyj')), isTrue);
      expect(h.matches(u('https://v.redd.it/zv89llsvexdz')), isTrue);
      expect(h.matches(u('https://i.redd.it/abc.jpg')), isFalse);
      expect(h.matches(u('https://notreddit.com/r/a/comments/1/x')), isFalse);
      expect(h.enabled, isTrue);
    });

    test('links are cleaned and moved to www', () {
      String n(String s) => h.normalize(u(s)).toString();
      const want = 'https://www.reddit.com/r/videos/comments/6rrwyj/that_small_heart_attack';
      expect(n('https://old.reddit.com/r/videos/comments/6rrwyj/that_small_heart_attack/?utm_source=share&context=3'), want);
      expect(n('https://m.reddit.com/r/videos/comments/6rrwyj/that_small_heart_attack/'), want);
      expect(n('https://www.reddit.com/r/videos/s/AbCdEfGhIj?utm_source=share'), 'https://www.reddit.com/r/videos/s/AbCdEfGhIj');
      expect(n('https://redd.it/6rrwyj?x=1'), 'https://redd.it/6rrwyj');
    });

    test('a short link is resolved first, then the short link is the last resort', () async {
      final saved = RedditHandler.resolver;
      addTearDown(() => RedditHandler.resolver = saved);
      RedditHandler.resolver =
          (_) async => u('https://www.reddit.com/r/videos/comments/6rrwyj/title/?utm_source=share');
      final engine = _ScriptedEngine(ErrorCode.parse);
      expect(await _codeOf(h.fetchInfo(u('https://redd.it/6rrwyj'), engine)), ErrorCode.parse);
      expect(engine.urls.first, 'https://www.reddit.com/r/videos/comments/6rrwyj/title');
      expect(engine.urls.last, 'https://redd.it/6rrwyj');
    });

    test('a share link that cannot be resolved is used as it is, and never says "not supported"', () async {
      final saved = RedditHandler.resolver;
      addTearDown(() => RedditHandler.resolver = saved);
      RedditHandler.resolver = (_) async => null;
      final engine = _ScriptedEngine(ErrorCode.unsupported);
      expect(await _codeOf(h.fetchInfo(u('https://www.reddit.com/r/videos/s/AbCdEfGhIj'), engine)), ErrorCode.parse);
      expect(engine.urls, ['https://www.reddit.com/r/videos/s/AbCdEfGhIj']);
    });

    test('a post is read directly, without resolving', () async {
      final saved = RedditHandler.resolver;
      addTearDown(() => RedditHandler.resolver = saved);
      var resolved = false;
      RedditHandler.resolver = (_) async {
        resolved = true;
        return null;
      };
      final engine = _ScriptedEngine(ErrorCode.unsupported);
      expect(await _codeOf(h.fetchInfo(u('https://www.reddit.com/r/videos/comments/6rrwyj/title'), engine)),
          ErrorCode.unsupported);
      expect(resolved, isFalse);
    });
  });

  group('Twitch', () {
    const h = TwitchHandler();

    test('matches its domains only', () {
      expect(h.matches(u('https://www.twitch.tv/videos/1234567890')), isTrue);
      expect(h.matches(u('https://clips.twitch.tv/FamousSlugName-abc')), isTrue);
      expect(h.matches(u('https://m.twitch.tv/videos/1234567890')), isTrue);
      expect(h.matches(u('https://nottwitch.tv/videos/1')), isFalse);
      expect(h.enabled, isTrue);
    });

    test('links are cleaned and moved to www', () {
      String n(String s) => h.normalize(u(s)).toString();
      expect(n('https://m.twitch.tv/videos/1234567890?t=1h2m3s&sr=a'), 'https://www.twitch.tv/videos/1234567890');
      expect(n('https://www.twitch.tv/somechannel/clip/FamousSlugName-abc?filter=clips'),
          'https://www.twitch.tv/somechannel/clip/FamousSlugName-abc');
      expect(n('https://clips.twitch.tv/FamousSlugName-abc?tt_medium=x'), 'https://clips.twitch.tv/FamousSlugName-abc');
    });

    test('player and embed links become normal links', () {
      String n(String s) => h.normalize(u(s)).toString();
      expect(n('https://player.twitch.tv/?video=v1234567890&parent=example.com'), 'https://www.twitch.tv/videos/1234567890');
      expect(n('https://player.twitch.tv/?video=1234567890'), 'https://www.twitch.tv/videos/1234567890');
      expect(n('https://player.twitch.tv/?channel=somechannel'), 'https://www.twitch.tv/somechannel');
      expect(n('https://clips.twitch.tv/embed?clip=FamousSlugName-abc&parent=x'), 'https://clips.twitch.tv/FamousSlugName-abc');
    });

    test('collections and channel pages are lists, a video or a clip is not', () {
      expect(h.isPlaylist(u('https://www.twitch.tv/videos/1234567890')), isFalse);
      expect(h.isPlaylist(u('https://clips.twitch.tv/FamousSlugName-abc')), isFalse);
      expect(h.isPlaylist(u('https://www.twitch.tv/somechannel/clip/FamousSlugName-abc')), isFalse);
      expect(h.isPlaylist(u('https://www.twitch.tv/somechannel/video/1234567890')), isFalse);
      expect(h.isPlaylist(u('https://www.twitch.tv/somechannel/videos')), isTrue);
      expect(h.isPlaylist(u('https://www.twitch.tv/somechannel/videos/all')), isTrue);
      expect(h.isPlaylist(u('https://www.twitch.tv/somechannel/clips')), isTrue);
      expect(h.isPlaylist(u('https://www.twitch.tv/collections/abc123')), isTrue);
      expect(h.isPlaylist(u('https://www.twitch.tv/somechannel')), isFalse); // a live stream
      expect(h.isPlaylist(u('https://www.twitch.tv/')), isFalse);
    });
  });

  group('Bilibili', () {
    const h = BilibiliHandler();

    test('matches its domains only', () {
      expect(h.matches(u('https://www.bilibili.com/video/BV1xx411c7mD')), isTrue);
      expect(h.matches(u('https://m.bilibili.com/video/BV1xx411c7mD')), isTrue);
      expect(h.matches(u('https://b23.tv/AbCdEf')), isTrue);
      expect(h.matches(u('https://www.bilibili.tv/en/video/2045730385')), isTrue);
      expect(h.matches(u('https://bilibili.com.example.com/video/BV1xx411c7mD')), isFalse);
      expect(h.matches(u('https://notbilibili.com/video/BV1xx411c7mD')), isFalse);
      expect(h.enabled, isTrue);
    });

    test('links are cleaned and moved to www, the part number stays', () {
      String n(String s) => h.normalize(u(s)).toString();
      expect(n('https://www.bilibili.com/video/BV1xx411c7mD/?spm_id_from=333.1007&vd_source=abc'),
          'https://www.bilibili.com/video/BV1xx411c7mD');
      expect(n('https://m.bilibili.com/video/BV1xx411c7mD?share_source=copy_web'), 'https://www.bilibili.com/video/BV1xx411c7mD');
      expect(n('https://www.bilibili.com/video/BV1xx411c7mD?p=3&spm_id_from=x'), 'https://www.bilibili.com/video/BV1xx411c7mD?p=3');
      expect(n('https://www.bilibili.com/video/BV1xx411c7mD?p=abc'), 'https://www.bilibili.com/video/BV1xx411c7mD');
      expect(n('https://www.bilibili.com/video/av170001'), 'https://www.bilibili.com/video/av170001');
      expect(n('https://www.bilibili.tv/en/video/2045730385?bstar_from=x'), 'https://www.bilibili.tv/en/video/2045730385');
      expect(n('https://b23.tv/AbCdEf?share_medium=android'), 'https://b23.tv/AbCdEf');
    });

    test('people, collections and lists are lists, a video is not', () {
      expect(h.isPlaylist(u('https://www.bilibili.com/video/BV1xx411c7mD')), isFalse);
      expect(h.isPlaylist(u('https://b23.tv/AbCdEf')), isFalse);
      expect(h.isPlaylist(u('https://www.bilibili.tv/en/video/2045730385')), isFalse);
      expect(h.isPlaylist(u('https://space.bilibili.com/123456')), isTrue);
      expect(h.isPlaylist(u('https://space.bilibili.com/123456/video')), isTrue);
      expect(h.isPlaylist(u('https://www.bilibili.com/medialist/play/ml123')), isTrue);
      expect(h.isPlaylist(u('https://www.bilibili.com/list/ml123')), isTrue);
      expect(h.isPlaylist(u('https://www.bilibili.com/')), isFalse);
    });

    test('a collection keeps its number', () {
      expect(
        h.normalize(u('https://space.bilibili.com/123456/channel/collectiondetail?sid=789&spm_id_from=x')).toString(),
        'https://space.bilibili.com/123456/channel/collectiondetail?sid=789',
      );
    });

    test('a short link is resolved first, then the short link is the last resort', () async {
      final saved = BilibiliHandler.resolver;
      addTearDown(() => BilibiliHandler.resolver = saved);
      BilibiliHandler.resolver = (_) async => u('https://m.bilibili.com/video/BV1xx411c7mD?share_source=copy_web');
      final engine = _ScriptedEngine(ErrorCode.parse);
      expect(await _codeOf(h.fetchInfo(u('https://b23.tv/AbCdEf'), engine)), ErrorCode.parse);
      expect(engine.urls.first, 'https://www.bilibili.com/video/BV1xx411c7mD');
      expect(engine.urls.last, 'https://b23.tv/AbCdEf');
    });

    test('a short link that cannot be resolved is used as it is, and never says "not supported"', () async {
      final saved = BilibiliHandler.resolver;
      addTearDown(() => BilibiliHandler.resolver = saved);
      BilibiliHandler.resolver = (_) async => null;
      final engine = _ScriptedEngine(ErrorCode.unsupported);
      expect(await _codeOf(h.fetchInfo(u('https://b23.tv/AbCdEf'), engine)), ErrorCode.parse);
      expect(engine.urls, ['https://b23.tv/AbCdEf']);
    });
  });

  group('registry', () {
    test('the four sites are live and no longer "Soon"', () {
      const links = {
        'https://www.tiktok.com/@scout2015/video/6718335390845095173': 'tiktok',
        'https://vm.tiktok.com/ZMabc123/': 'tiktok',
        'https://www.reddit.com/r/videos/comments/6rrwyj/title/': 'reddit',
        'https://redd.it/6rrwyj': 'reddit',
        'https://www.twitch.tv/videos/1234567890': 'twitch',
        'https://clips.twitch.tv/FamousSlugName-abc': 'twitch',
        'https://www.bilibili.com/video/BV1xx411c7mD': 'bilibili',
        'https://b23.tv/AbCdEf': 'bilibili',
      };
      links.forEach((link, id) {
        final r = resolveLink(link);
        expect(r.status, LinkStatus.ok, reason: link);
        expect(r.handler?.id, id, reason: link);
        expect(r.handler?.enabled, isTrue, reason: link);
      });
    });

    test('only four sites are still "Soon"', () {
      expect(upcomingHandlers.map((e) => e.id).toList(), ['x', 'threads', 'snapchat', 'linkedin']);
      expect(resolveLink('https://x.com/a/status/1').status, LinkStatus.soon);
      expect(resolveLink('https://www.linkedin.com/posts/a').status, LinkStatus.soon);
    });

    test('every handler has a unique id', () {
      final ids = platformRegistry.handlers.map((e) => e.id).toList();
      expect(ids.toSet().length, ids.length);
    });
  });
}

/// The error code of a failed read, or null when it worked.
Future<String?> _codeOf(Future<Object?> read) async {
  try {
    await read;
    return null;
  } on EngineException catch (e) {
    return e.code;
  }
}

/// An engine whose every read fails with [code]; remembers the links it was asked for.
class _ScriptedEngine extends EngineChannel {
  _ScriptedEngine(this.code);

  final String code;
  final urls = <String>[];

  @override
  Future<Map<String, dynamic>> getInfo(String url, List<String> args,
      {Duration timeout = const Duration(seconds: 45)}) async {
    urls.add(url);
    throw EngineException(code, 'scripted');
  }
}
