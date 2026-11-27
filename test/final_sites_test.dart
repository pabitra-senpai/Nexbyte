import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/engine/engine_channel.dart';
import 'package:nexbyte/data/engine/engine_errors.dart';
import 'package:nexbyte/data/platforms/linkedin_handler.dart';
import 'package:nexbyte/data/platforms/platform_registry.dart';
import 'package:nexbyte/data/platforms/snapchat_handler.dart';
import 'package:nexbyte/data/platforms/threads_handler.dart';
import 'package:nexbyte/data/platforms/x_handler.dart';

Uri u(String s) => Uri.parse(s);

void main() {
  group('X (Twitter)', () {
    const h = XHandler();

    test('matches its domains only', () {
      expect(h.matches(u('https://x.com/a/status/1')), isTrue);
      expect(h.matches(u('https://twitter.com/a/status/1')), isTrue);
      expect(h.matches(u('https://mobile.twitter.com/a/status/1')), isTrue);
      expect(h.matches(u('https://t.co/AbC123')), isTrue);
      expect(h.matches(u('https://fxtwitter.com/a/status/1')), isTrue);
      expect(h.matches(u('https://notx.com/a/status/1')), isFalse);
      expect(h.matches(u('https://x.com.example.com/a/status/1')), isFalse);
      expect(h.enabled, isTrue);
    });

    test('links are normalized to x.com/<name>/status/<id>', () {
      String n(String s) => h.normalize(u(s)).toString();
      const want = 'https://x.com/jack/status/20';
      expect(n('https://twitter.com/jack/status/20?s=20&t=abc'), want);
      expect(n('https://mobile.twitter.com/jack/status/20'), want);
      expect(n('https://x.com/jack/status/20/video/1'), want);
      expect(n('https://fxtwitter.com/jack/status/20'), want);
      expect(n('https://x.com/i/status/20'), 'https://x.com/i/status/20');
      expect(n('https://x.com/i/web/status/20'), 'https://x.com/i/status/20');
      expect(n('https://t.co/AbC123?amp=1'), 'https://t.co/AbC123');
    });

    test('a short link is resolved first, then the short link is the last resort', () async {
      final saved = XHandler.resolver;
      addTearDown(() => XHandler.resolver = saved);
      XHandler.resolver = (_) async => u('https://twitter.com/jack/status/20?s=1');
      var engine = _ScriptedEngine(ErrorCode.unsupported);
      expect(await _codeOf(h.fetchInfo(u('https://t.co/AbC123'), engine)), ErrorCode.parse);
      expect(engine.urls, ['https://x.com/jack/status/20', 'https://t.co/AbC123']);

      XHandler.resolver = (_) async => null;
      engine = _ScriptedEngine(ErrorCode.unsupported);
      expect(await _codeOf(h.fetchInfo(u('https://t.co/AbC123'), engine)), ErrorCode.parse);
      expect(engine.urls, ['https://t.co/AbC123']);
    });
  });

  group('Threads', () {
    const h = ThreadsHandler();

    test('matches its domains only', () {
      expect(h.matches(u('https://www.threads.net/@a/post/C8abc')), isTrue);
      expect(h.matches(u('https://threads.com/@a/post/C8abc')), isTrue);
      expect(h.matches(u('https://notthreads.net/@a/post/C8abc')), isFalse);
      expect(h.enabled, isTrue);
    });

    test('links lose tracking and keep their post', () {
      String n(String s) => h.normalize(u(s)).toString();
      expect(n('https://threads.net/@a/post/C8abc?xmt=AQ&slof=1'), 'https://www.threads.net/@a/post/C8abc');
      expect(n('https://www.threads.com/@a/post/C8abc/media?igshid=x'), 'https://www.threads.com/@a/post/C8abc');
      expect(n('https://www.threads.net/t/C8abc?x=1'), 'https://www.threads.net/t/C8abc');
    });

    test('a post that the engine cannot read gets a readable message', () async {
      final engine = _ScriptedEngine(ErrorCode.unsupported);
      expect(await _codeOf(h.fetchInfo(u('https://www.threads.net/@a/post/C8abc'), engine)), ErrorCode.parse);
    });
  });

  group('Snapchat', () {
    const h = SnapchatHandler();

    test('matches its domains only', () {
      expect(h.matches(u('https://www.snapchat.com/spotlight/abc')), isTrue);
      expect(h.matches(u('https://story.snapchat.com/s/name')), isTrue);
      expect(h.matches(u('https://snapchat.com/t/AbC123')), isTrue);
      expect(h.matches(u('https://notsnapchat.com/spotlight/abc')), isFalse);
      expect(h.enabled, isTrue);
    });

    test('links lose tracking', () {
      String n(String s) => h.normalize(u(s)).toString();
      expect(n('https://snapchat.com/spotlight/abc?sender_web_id=1&device_type=desktop&is_copy_url=true'),
          'https://www.snapchat.com/spotlight/abc');
      expect(n('https://story.snapchat.com/s/name?x=1'), 'https://story.snapchat.com/s/name');
      expect(n('https://www.snapchat.com/t/AbC123?x=1'), 'https://www.snapchat.com/t/AbC123');
    });

    test('a short link is resolved first, then the short link is the last resort', () async {
      final saved = SnapchatHandler.resolver;
      addTearDown(() => SnapchatHandler.resolver = saved);
      SnapchatHandler.resolver = (_) async => u('https://www.snapchat.com/spotlight/abc?x=1');
      final engine = _ScriptedEngine(ErrorCode.unsupported);
      expect(await _codeOf(h.fetchInfo(u('https://www.snapchat.com/t/AbC123'), engine)), ErrorCode.parse);
      expect(engine.urls, ['https://www.snapchat.com/spotlight/abc', 'https://www.snapchat.com/t/AbC123']);
    });
  });

  group('LinkedIn', () {
    const h = LinkedinHandler();

    test('matches its domains only', () {
      expect(h.matches(u('https://www.linkedin.com/posts/a_b-activity-1-x')), isTrue);
      expect(h.matches(u('https://in.linkedin.com/posts/a_b-activity-1-x')), isTrue);
      expect(h.matches(u('https://lnkd.in/abc123')), isTrue);
      expect(h.matches(u('https://notlinkedin.com/posts/a')), isFalse);
      expect(h.enabled, isTrue);
    });

    test('links lose tracking and country sites', () {
      String n(String s) => h.normalize(u(s)).toString();
      expect(n('https://in.linkedin.com/posts/a_b-activity-1-x?utm_source=share&utm_medium=member_android&rcm=abc'),
          'https://www.linkedin.com/posts/a_b-activity-1-x');
      expect(n('https://www.linkedin.com/feed/update/urn:li:activity:123/?trk=x'),
          'https://www.linkedin.com/feed/update/urn:li:activity:123');
      expect(n('https://lnkd.in/abc123?x=1'), 'https://lnkd.in/abc123');
    });

    test('a short link is resolved first, then the short link is the last resort', () async {
      final saved = LinkedinHandler.resolver;
      addTearDown(() => LinkedinHandler.resolver = saved);
      LinkedinHandler.resolver = (_) async => u('https://www.linkedin.com/posts/a_b-activity-1-x?utm_source=s');
      final engine = _ScriptedEngine(ErrorCode.unsupported);
      expect(await _codeOf(h.fetchInfo(u('https://lnkd.in/abc123'), engine)), ErrorCode.parse);
      expect(engine.urls, ['https://www.linkedin.com/posts/a_b-activity-1-x', 'https://lnkd.in/abc123']);
    });
  });

  test('the four sites resolve to their own handler', () {
    const links = {
      'https://x.com/jack/status/20': 'x',
      'https://t.co/AbC123': 'x',
      'https://www.threads.net/@a/post/C8abc': 'threads',
      'https://www.snapchat.com/spotlight/abc': 'snapchat',
      'https://www.linkedin.com/posts/a_b-activity-1-x': 'linkedin',
      'https://lnkd.in/abc123': 'linkedin',
    };
    links.forEach((link, id) {
      final r = resolveLink(link);
      expect(r.status, LinkStatus.ok, reason: link);
      expect(r.handler?.id, id, reason: link);
    });
  });
}

Future<String?> _codeOf(Future<Object?> read) async {
  try {
    await read;
    return null;
  } on EngineException catch (e) {
    return e.code;
  }
}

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
