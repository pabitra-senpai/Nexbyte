import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/engine/engine_channel.dart';
import 'package:nexbyte/data/engine/engine_errors.dart';
import 'package:nexbyte/data/platforms/pinterest_handler.dart';
import 'package:nexbyte/data/platforms/platform_registry.dart';

void main() {
  const pin = PinterestHandler();

  test('Pinterest matches its domains', () {
    for (final u in [
      'https://www.pinterest.com/pin/123456789/',
      'https://pinterest.com/pin/123456789/',
      'https://in.pinterest.com/pin/123456789/',
      'https://www.pinterest.co.uk/pin/123456789/',
      'https://www.pinterest.com.au/pin/123456789/',
      'https://www.pinterest.fr/pin/123456789/',
      'https://pin.it/AbC123',
    ]) {
      expect(pin.matches(Uri.parse(u)), isTrue, reason: u);
    }
    expect(pin.matches(Uri.parse('https://example.com/pin/123456789/')), isFalse);
    expect(pin.matches(Uri.parse('https://notpinterest.com/pin/123456789/')), isFalse);
    expect(pin.enabled, isTrue);
  });

  test('pin id is read from the link forms that carry one', () {
    String? id(String u) => PinterestHandler.pinId(Uri.parse(u));
    expect(id('https://www.pinterest.com/pin/123456789/'), '123456789');
    expect(id('https://www.pinterest.com/pin/some-title--123456789/'), '123456789');
    expect(id('https://www.pinterest.com/pin/123456789/sent/?invite_code=x'), '123456789');
    expect(id('https://www.pinterest.com/someuser/some-board/'), isNull);
    expect(id('https://pin.it/AbC123'), isNull);
  });

  test('links are normalized to /pin/<id>/ on www.pinterest.com', () {
    String n(String u) => pin.normalize(Uri.parse(u)).toString();
    expect(n('https://www.pinterest.com/pin/123456789/?utm_source=x&sfo=1'), 'https://www.pinterest.com/pin/123456789/');
    expect(n('https://in.pinterest.com/pin/123456789'), 'https://www.pinterest.com/pin/123456789/');
    expect(n('https://www.pinterest.co.uk/pin/some-title--123456789/'), 'https://www.pinterest.com/pin/123456789/');
    expect(n('https://www.pinterest.com/pin/123456789/sent/?invite_code=x'), 'https://www.pinterest.com/pin/123456789/');
    expect(n('https://pin.it/AbC123?x=1'), 'https://pin.it/AbC123');
  });

  test('resolveLink accepts a Pinterest pin', () {
    final r = resolveLink('https://www.pinterest.com/pin/123456789/?utm_source=x');
    expect(r.status, LinkStatus.ok);
    expect(r.uri.toString(), 'https://www.pinterest.com/pin/123456789/');
    expect(r.handler?.id, 'pinterest');
    expect(resolveLink('https://pin.it/AbC123').status, LinkStatus.ok);
  });

  test('image pins are read even without a video format', () {
    expect(pin.infoArgs, contains('--ignore-no-formats-error'));
  });

  group('short links', () {
    final saved = PinterestHandler.resolver;
    tearDown(() => PinterestHandler.resolver = saved);

    test('a pin.it link is resolved to the real pin first', () async {
      PinterestHandler.resolver =
          (_) async => Uri.parse('https://www.pinterest.com/pin/123456789/sent/?invite_code=x&sfo=1');
      final engine = _ScriptedEngine(ErrorCode.parse);
      await expectLater(
        pin.fetchInfo(Uri.parse('https://pin.it/AbC123'), engine),
        throwsA(isA<EngineException>()),
      );
      expect(engine.urls.first, 'https://www.pinterest.com/pin/123456789/');
      expect(engine.urls.last, 'https://pin.it/AbC123'); // last resort
    });

    test('when it cannot be resolved the short link itself is used', () async {
      PinterestHandler.resolver = (_) async => null;
      final engine = _ScriptedEngine(ErrorCode.parse);
      await expectLater(
        pin.fetchInfo(Uri.parse('https://pin.it/AbC123'), engine),
        throwsA(isA<EngineException>()),
      );
      expect(engine.urls, ['https://pin.it/AbC123']);
    });

    test('a normal pin link is read once, without resolving', () async {
      var resolved = false;
      PinterestHandler.resolver = (_) async {
        resolved = true;
        return null;
      };
      final engine = _ScriptedEngine(ErrorCode.parse);
      await expectLater(
        pin.fetchInfo(Uri.parse('https://www.pinterest.com/pin/123456789/'), engine),
        throwsA(isA<EngineException>()),
      );
      expect(resolved, isFalse);
      expect(engine.urls.length, 1);
    });

    test('a network error does not retry', () async {
      PinterestHandler.resolver = (_) async => Uri.parse('https://www.pinterest.com/pin/123456789/');
      final engine = _ScriptedEngine(ErrorCode.network);
      await expectLater(
        pin.fetchInfo(Uri.parse('https://pin.it/AbC123'), engine),
        throwsA(isA<EngineException>()),
      );
      expect(engine.urls.length, 1);
    });
  });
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
