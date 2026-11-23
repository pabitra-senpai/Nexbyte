import 'package:flutter_test/flutter_test.dart';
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

  group('resolveLink', () {
    test('ok for YouTube', () {
      final r = resolveLink('Check https://youtu.be/abc123?si=1');
      expect(r.status, LinkStatus.ok);
      expect(r.uri.toString(), 'https://www.youtube.com/watch?v=abc123');
      expect(r.handler?.id, 'youtube');
    });
    test('Instagram is ok, Facebook is soon', () {
      expect(resolveLink('https://www.instagram.com/p/abc/').status, LinkStatus.ok);
      expect(resolveLink('https://fb.watch/abc/').status, LinkStatus.soon);
    });
    test('unsupported site and invalid text', () {
      expect(resolveLink('https://example.org/video').status, LinkStatus.unsupported);
      expect(resolveLink('not a link').status, LinkStatus.invalid);
      expect(resolveLink('').status, LinkStatus.empty);
    });
  });
}
