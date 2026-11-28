import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/engine/engine_channel.dart';
import 'package:nexbyte/data/engine/engine_errors.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/data/platforms/dailymotion_handler.dart';
import 'package:nexbyte/data/platforms/platform_registry.dart';
import 'package:nexbyte/data/platforms/soundcloud_handler.dart';
import 'package:nexbyte/data/platforms/vimeo_handler.dart';

Uri u(String s) => Uri.parse(s);

void main() {
  soundcloudSetTests();
  group('Vimeo', () {
    const h = VimeoHandler();

    test('matches its domains only', () {
      expect(h.matches(u('https://vimeo.com/76979871')), isTrue);
      expect(h.matches(u('https://player.vimeo.com/video/76979871')), isTrue);
      expect(h.matches(u('https://notvimeo.com/76979871')), isFalse);
      expect(h.enabled, isTrue);
    });

    test('links are normalized to the video id', () {
      String n(String s) => h.normalize(u(s)).toString();
      expect(n('https://vimeo.com/76979871?share=copy&utm_source=x'), 'https://vimeo.com/76979871');
      expect(n('https://vimeo.com/channels/staffpicks/76979871'), 'https://vimeo.com/76979871');
      expect(n('https://vimeo.com/groups/shorts/videos/76979871'), 'https://vimeo.com/76979871');
      expect(n('https://vimeo.com/showcase/123/video/76979871'), 'https://vimeo.com/76979871');
      expect(n('https://player.vimeo.com/video/76979871'), 'https://vimeo.com/76979871');
    });

    test('the hash of an unlisted video is kept', () {
      String n(String s) => h.normalize(u(s)).toString();
      expect(n('https://vimeo.com/76979871/abcdef1234'), 'https://vimeo.com/76979871/abcdef1234');
      expect(n('https://player.vimeo.com/video/76979871?h=abcdef1234&autoplay=1'), 'https://vimeo.com/76979871/abcdef1234');
      expect(n('https://vimeo.com/76979871?h=abcdef1234'), 'https://vimeo.com/76979871/abcdef1234');
      expect(n('https://vimeo.com/76979871/notahash'), 'https://vimeo.com/76979871');
    });

    test('lists are told apart from single videos', () {
      expect(h.isPlaylist(u('https://vimeo.com/76979871')), isFalse);
      expect(h.isPlaylist(u('https://vimeo.com/showcase/123')), isTrue);
      expect(h.isPlaylist(u('https://vimeo.com/showcase/123/video/76979871')), isFalse);
      expect(h.isPlaylist(u('https://vimeo.com/channels/staffpicks')), isTrue);
      expect(h.isPlaylist(u('https://vimeo.com/someuser')), isTrue);
      expect(h.isPlaylist(u('https://vimeo.com/someuser/videos')), isTrue);
      expect(h.isPlaylist(u('https://vimeo.com/log_in')), isFalse);
      expect(h.isPlaylist(u('https://vimeo.com/')), isFalse);
    });
  });

  group('Dailymotion', () {
    const h = DailymotionHandler();

    test('matches its domains only', () {
      expect(h.matches(u('https://www.dailymotion.com/video/x8k5ayd')), isTrue);
      expect(h.matches(u('https://dai.ly/x8k5ayd')), isTrue);
      expect(h.matches(u('https://geo.dailymotion.com/player.html?video=x8k5ayd')), isTrue);
      expect(h.matches(u('https://example.com/video/x8k5ayd')), isFalse);
      expect(h.enabled, isTrue);
    });

    test('links are normalized to /video/<id>', () {
      String n(String s) => h.normalize(u(s)).toString();
      const want = 'https://www.dailymotion.com/video/x8k5ayd';
      expect(n('https://www.dailymotion.com/video/x8k5ayd?playlist=x6abc&utm_source=x'), want);
      expect(n('https://www.dailymotion.com/video/x8k5ayd_some-title_news'), want);
      expect(n('https://www.dailymotion.com/embed/video/x8k5ayd'), want);
      expect(n('https://dai.ly/x8k5ayd'), want);
      expect(n('https://geo.dailymotion.com/player/xyz.html?video=x8k5ayd'), want);
    });

    test('playlists are lists, videos are not', () {
      expect(h.isPlaylist(u('https://www.dailymotion.com/video/x8k5ayd')), isFalse);
      expect(h.isPlaylist(u('https://dai.ly/x8k5ayd')), isFalse);
      expect(h.isPlaylist(u('https://www.dailymotion.com/playlist/x6tqhw')), isTrue);
      expect(h.isPlaylist(u('https://www.dailymotion.com/someuser')), isTrue);
      expect(h.isPlaylist(u('https://www.dailymotion.com/')), isFalse);
    });
  });

  group('SoundCloud', () {
    const h = SoundcloudHandler();

    test('matches its domains only', () {
      expect(h.matches(u('https://soundcloud.com/artist/track')), isTrue);
      expect(h.matches(u('https://m.soundcloud.com/artist/track')), isTrue);
      expect(h.matches(u('https://on.soundcloud.com/AbC123')), isTrue);
      expect(h.matches(u('https://example.com/artist/track')), isFalse);
      expect(h.enabled, isTrue);
      expect(h.audioOnly, isTrue);
    });

    test('links are cleaned, private tracks keep their secret', () {
      String n(String s) => h.normalize(u(s)).toString();
      expect(n('https://m.soundcloud.com/artist/track?si=abc&utm_source=clipboard&in=artist/sets/x'), 'https://soundcloud.com/artist/track');
      expect(n('https://soundcloud.com/artist/track/s-AbCdE'), 'https://soundcloud.com/artist/track/s-AbCdE');
      expect(n('https://soundcloud.com/artist/track?secret_token=s-AbCdE'), 'https://soundcloud.com/artist/track/s-AbCdE');
      expect(n('https://on.soundcloud.com/AbC123?x=1'), 'https://on.soundcloud.com/AbC123');
      expect(n('https://api.soundcloud.com/tracks/123456'), 'https://api.soundcloud.com/tracks/123456');
    });

    test('sets and profiles are lists, tracks are not', () {
      expect(h.isPlaylist(u('https://soundcloud.com/artist/track')), isFalse);
      expect(h.isPlaylist(u('https://soundcloud.com/artist/track/s-AbCdE')), isFalse);
      expect(h.isPlaylist(u('https://soundcloud.com/artist/sets/album')), isTrue);
      expect(h.isPlaylist(u('https://soundcloud.com/artist/tracks')), isTrue);
      expect(h.isPlaylist(u('https://soundcloud.com/artist')), isTrue);
      expect(h.isPlaylist(u('https://soundcloud.com/discover')), isFalse);
      expect(h.isPlaylist(u('https://on.soundcloud.com/AbC123')), isFalse);
    });

    test('a track shows Audio and the cover, but no Video tab', () async {
      final engine = _JsonEngine({
        'id': '1',
        'title': 'Song',
        'uploader': 'Artist',
        'duration': 200,
        'thumbnail': 'https://i1.sndcdn.com/artworks-x-t500x500.jpg',
        'formats': [
          {'url': 'https://cf-media.sndcdn.com/a.mp3', 'ext': 'mp3', 'acodec': 'mp3', 'vcodec': 'none'},
        ],
      });
      final info = await h.fetchInfo(u('https://soundcloud.com/artist/track'), engine);
      expect(info.kinds, [MediaKind.audio, MediaKind.image]);
      expect(info.platformId, 'soundcloud');
    });

    test('a short link is resolved first, then the short link is the last resort', () async {
      final saved = SoundcloudHandler.resolver;
      addTearDown(() => SoundcloudHandler.resolver = saved);
      SoundcloudHandler.resolver = (_) async => u('https://soundcloud.com/artist/track?utm_source=x');
      final engine = _ScriptedEngine(ErrorCode.parse);
      await expectLater(
        h.fetchInfo(u('https://on.soundcloud.com/AbC123'), engine),
        throwsA(isA<EngineException>()),
      );
      expect(engine.urls.first, 'https://soundcloud.com/artist/track');
      expect(engine.urls.last, 'https://on.soundcloud.com/AbC123');
    });

    test('a short link that cannot be resolved is used as it is', () async {
      final saved = SoundcloudHandler.resolver;
      addTearDown(() => SoundcloudHandler.resolver = saved);
      SoundcloudHandler.resolver = (_) async => null;
      final engine = _ScriptedEngine(ErrorCode.parse);
      await expectLater(
        h.fetchInfo(u('https://on.soundcloud.com/AbC123'), engine),
        throwsA(isA<EngineException>()),
      );
      expect(engine.urls, ['https://on.soundcloud.com/AbC123']);
    });
  });

  group('registry', () {
    test('the three sites are live and no longer "Soon"', () {
      for (final link in [
        'https://vimeo.com/76979871',
        'https://dai.ly/x8k5ayd',
        'https://soundcloud.com/artist/track',
      ]) {
        final r = resolveLink(link);
        expect(r.status, LinkStatus.ok, reason: link);
        expect(r.handler?.enabled, isTrue);
      }
      expect(resolveLink('https://dai.ly/x8k5ayd').uri.toString(), 'https://www.dailymotion.com/video/x8k5ayd');
      expect(platformRegistry.handlers.map((e) => e.id).toSet().length, platformRegistry.handlers.length);
    });
  });

  test('a password-protected video has its own message', () {
    expect(errorMessages.containsKey(ErrorCode.password), isTrue);
    expect(friendlyError(EngineException('password', 'x')), errorMessages[ErrorCode.password]);
    expect(friendlyError(EngineException('password', 'x')), isNot(errorMessages[ErrorCode.unknown]));
  });
}

void soundcloudSetTests() {
  group('SoundCloud set details', () {
    test('missing titles and covers are filled in; failures stay as they were', () async {
      final engine = _SetEngine();
      final info = await const SoundcloudHandler().fetchInfo(u('https://soundcloud.com/artist/sets/songs'), engine);
      expect(info.playlist.map((e) => e.title), ['Track 11', 'Untitled', 'Already named']);
      expect(info.playlist.first.thumbnailUrl, 'https://i1.sndcdn.com/11.jpg');
      expect(info.thumbnailUrl, 'https://i1.sndcdn.com/11.jpg');
      // The track that already had a title is not read again.
      expect(engine.calls.where((c) => c.endsWith('/13')), isEmpty);
    });
  });
}

/// An engine that answers every read with the same yt-dlp JSON.
class _JsonEngine extends EngineChannel {
  _JsonEngine(this.json);

  final Map<String, dynamic> json;

  @override
  Future<Map<String, dynamic>> getInfo(String url, List<String> args,
      {Duration timeout = const Duration(seconds: 45)}) async {
    return json;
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

/// A SoundCloud set whose list has only track links; each track answers with its own details.
class _SetEngine extends EngineChannel {
  final calls = <String>[];

  @override
  Future<Map<String, dynamic>> getInfo(String url, List<String> args,
      {Duration timeout = const Duration(seconds: 45)}) async {
    calls.add(url);
    if (args.contains('--flat-playlist')) {
      return {
        '_type': 'playlist',
        'id': '1',
        'title': 'Talwinder Songs',
        'entries': [
          {'_type': 'url', 'ie_key': 'Soundcloud', 'url': 'https://api-v2.soundcloud.com/tracks/11'},
          {'_type': 'url', 'ie_key': 'Soundcloud', 'url': 'https://api-v2.soundcloud.com/tracks/12'},
          {'_type': 'url', 'ie_key': 'Soundcloud', 'url': 'https://api-v2.soundcloud.com/tracks/13', 'title': 'Already named'},
        ],
      };
    }
    if (url.endsWith('/12')) throw EngineException('network', 'scripted');
    return {
      'id': url.split('/').last,
      'title': 'Track ${url.split('/').last}',
      'thumbnail': 'https://i1.sndcdn.com/${url.split('/').last}.jpg',
      'duration': 180,
    };
  }
}
