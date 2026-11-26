import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/platforms/facebook_handler.dart';
import 'package:nexbyte/data/platforms/platform_registry.dart';
import 'package:nexbyte/data/platforms/youtube_handler.dart';

void main() {
  const yt = YoutubeHandler();

  test('YouTube matches its domains', () {
    for (final u in [
      'https://www.youtube.com/watch?v=abc',
      'https://m.youtube.com/watch?v=abc',
      'https://music.youtube.com/watch?v=abc',
      'https://youtu.be/abc',
      'https://www.youtube.com/shorts/abc',
    ]) {
      expect(yt.matches(Uri.parse(u)), isTrue, reason: u);
    }
    expect(yt.matches(Uri.parse('https://example.com/watch?v=abc')), isFalse);
  });

  test('YouTube links are normalized to watch?v=ID', () {
    const expected = 'https://www.youtube.com/watch?v=abc123';
    expect(yt.normalize(Uri.parse('https://youtu.be/abc123?si=xyz&t=5')).toString(), expected);
    expect(yt.normalize(Uri.parse('https://www.youtube.com/shorts/abc123')).toString(), expected);
    expect(yt.normalize(Uri.parse('https://m.youtube.com/watch?v=abc123&feature=share')).toString(), expected);
    expect(yt.normalize(Uri.parse('https://music.youtube.com/watch?v=abc123&list=RD')).toString(), expected);
  });

  group('Facebook', () {
    const fb = FacebookHandler();

    test('matches its domains', () {
      for (final u in [
        'https://www.facebook.com/watch/?v=123',
        'https://m.facebook.com/reel/123',
        'https://web.facebook.com/user/videos/123',
        'https://fb.watch/abc123/',
        'https://fb.com/watch/?v=123',
      ]) {
        expect(fb.matches(Uri.parse(u)), isTrue, reason: u);
      }
      expect(fb.matches(Uri.parse('https://example.com/watch/?v=123')), isFalse);
      expect(fb.enabled, isTrue);
    });

    test('links are cleaned and moved to www.facebook.com', () {
      expect(
        fb.normalize(Uri.parse('https://m.facebook.com/watch/?v=123&fbclid=x&mibextid=y')).toString(),
        'https://www.facebook.com/watch/?v=123',
      );
      expect(
        fb.normalize(Uri.parse('https://www.facebook.com/reel/123?s=yWDuG2&fs=e&mibextid=abc')).toString(),
        'https://www.facebook.com/reel/123',
      );
      expect(
        fb.normalize(Uri.parse('https://www.facebook.com/share/v/AbC123/?mibextid=wwXIfr')).toString(),
        'https://www.facebook.com/share/v/AbC123/',
      );
      expect(
        fb.normalize(Uri.parse('https://web.facebook.com/permalink.php?story_fbid=11&id=22&ref=x')).toString(),
        'https://www.facebook.com/permalink.php?story_fbid=11&id=22',
      );
      expect(fb.normalize(Uri.parse('https://fb.watch/abc123/?mibextid=x')).toString(), 'https://fb.watch/abc123/');
      expect(fb.normalize(Uri.parse('https://fb.com/watch/?v=9')).toString(), 'https://www.facebook.com/watch/?v=9');
    });
  });

  group('resolveLink', () {
    test('ok for YouTube', () {
      final r = resolveLink('Check https://youtu.be/abc123?si=1');
      expect(r.status, LinkStatus.ok);
      expect(r.uri.toString(), 'https://www.youtube.com/watch?v=abc123');
      expect(r.handler?.id, 'youtube');
    });
    test('Instagram and Facebook are ok', () {
      expect(resolveLink('https://www.instagram.com/p/abc/').status, LinkStatus.ok);
      expect(resolveLink('https://fb.watch/abc/').status, LinkStatus.ok);
      expect(resolveLink('https://www.facebook.com/watch/?v=1').handler?.id, 'facebook');
    });
    test('unsupported site and invalid text', () {
      expect(resolveLink('https://example.org/video').status, LinkStatus.unsupported);
      expect(resolveLink('not a link').status, LinkStatus.invalid);
      expect(resolveLink('').status, LinkStatus.empty);
    });
  });
}
