import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/platforms/platform_registry.dart';
import 'package:nexbyte/data/platforms/upcoming_handlers.dart';

void main() {
  test('the sites that used to be "Soon" are live now', () {
    expect(resolveLink('https://x.com/a/status/1').status, LinkStatus.ok);
    expect(resolveLink('https://www.threads.net/@a/post/abc').status, LinkStatus.ok);
    expect(resolveLink('https://www.snapchat.com/spotlight/abc').status, LinkStatus.ok);
    expect(resolveLink('https://www.linkedin.com/posts/a-b_c-activity-1-x').status, LinkStatus.ok);
  });

  test('every handler has a unique id', () {
    final ids = platformRegistry.handlers.map((h) => h.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  test('no upcoming handler is enabled', () {
    expect(upcomingHandlers.any((h) => h.enabled), isFalse);
  });
}
