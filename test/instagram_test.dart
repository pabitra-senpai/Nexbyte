import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/engine/info_parser.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/data/platforms/instagram_handler.dart';
import 'package:nexbyte/data/platforms/platform_registry.dart';

void main() {
  const ig = InstagramHandler();

  test('Instagram matches its domains', () {
    for (final u in [
      'https://www.instagram.com/reel/abc/',
      'https://instagram.com/p/abc/',
      'https://instagr.am/p/abc/',
    ]) {
      expect(ig.matches(Uri.parse(u)), isTrue, reason: u);
    }
    expect(ig.matches(Uri.parse('https://example.com/p/abc/')), isFalse);
  });

  test('Instagram links are normalized to /<kind>/<id>/', () {
    String n(String u) => ig.normalize(Uri.parse(u)).toString();
    expect(n('https://www.instagram.com/reel/abc/?igsh=1&utm_source=x'), 'https://www.instagram.com/reel/abc/');
    expect(n('https://www.instagram.com/reels/abc/'), 'https://www.instagram.com/reel/abc/');
    expect(n('https://www.instagram.com/someuser/reel/abc/'), 'https://www.instagram.com/reel/abc/');
    expect(n('https://instagram.com/p/abc?img_index=2'), 'https://www.instagram.com/p/abc/');
    expect(n('https://www.instagram.com/tv/abc/'), 'https://www.instagram.com/tv/abc/');
  });

  test('resolveLink accepts an Instagram reel', () {
    final r = resolveLink('https://www.instagram.com/reel/Cabc123/?igsh=xyz');
    expect(r.status, LinkStatus.ok);
    expect(r.uri.toString(), 'https://www.instagram.com/reel/Cabc123/');
    expect(r.handler?.id, 'instagram');
  });

  test('photo-only carousel becomes images', () {
    final info = parseMediaInfo(
      {
        '_type': 'playlist',
        'id': 'post',
        'title': 'Post by someone',
        'entries': [
          {
            'id': '1',
            'formats': [],
            'thumbnails': [
              {'url': 'https://i/1_small.jpg', 'width': 320, 'height': 320},
              {'url': 'https://i/1_big.jpg', 'width': 1080, 'height': 1080},
            ],
          },
          {
            'id': '2',
            'formats': [],
            'thumbnails': [
              {'url': 'https://i/2_big.jpg', 'width': 1080, 'height': 1080},
            ],
          },
        ],
      },
      sourceUrl: 'u',
      platformId: 'instagram',
      platformName: 'Instagram',
    );
    expect(info.isPlaylist, isFalse);
    expect(info.kinds, [MediaKind.image]);
    expect(info.images.map((i) => i.original), ['https://i/1_big.jpg', 'https://i/2_big.jpg']);
  });

  test('carousel with videos becomes a list of the videos', () {
    final info = parseMediaInfo(
      {
        '_type': 'playlist',
        'id': 'post',
        'title': 'Post by someone',
        'entries': [
          {'id': '1', 'formats': [], 'thumbnails': []},
          {
            'id': '2',
            'formats': [
              {'url': 'https://v/low.mp4', 'width': 360, 'height': 640},
              {'url': 'https://v/high.mp4', 'width': 720, 'height': 1280},
            ],
            'duration': 9.5,
            'thumbnails': [
              {'url': 'https://i/2.jpg', 'width': 640, 'height': 640},
            ],
          },
        ],
      },
      sourceUrl: 'u',
      platformId: 'instagram',
      platformName: 'Instagram',
    );
    expect(info.isPlaylist, isTrue);
    expect(info.playlist.length, 1);
    expect(info.playlist.first.url, 'https://v/high.mp4');
  });
}
