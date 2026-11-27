import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/platforms/platform_registry.dart';
import 'package:nexbyte/data/platforms/upcoming_handlers.dart';

void main() {
  test('upcoming sites are recognised but marked as soon', () {
    expect(resolveLink('https://x.com/a/status/1').status, LinkStatus.soon);
    expect(resolveLink('https://www.threads.net/@a/post/1').status, LinkStatus.soon);
    expect(resolveLink('https://www.linkedin.com/posts/a').status, LinkStatus.soon);
  });

  test('every handler has a unique id', () {
    final ids = platformRegistry.handlers.map((h) => h.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  test('no upcoming handler is enabled', () {
    expect(upcomingHandlers.any((h) => h.enabled), isFalse);
  });
}
