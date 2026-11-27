import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/platforms/platform_registry.dart';
import 'package:nexbyte/data/platforms/upcoming_handlers.dart';

void main() {
  test('upcoming sites are recognised but marked as soon', () {
    expect(resolveLink('https://www.tiktok.com/@a/video/1').status, LinkStatus.soon);
    expect(resolveLink('https://x.com/a/status/1').status, LinkStatus.soon);
    expect(resolveLink('https://www.reddit.com/r/a/comments/1/x/').status, LinkStatus.soon);
  });

  test('every handler has a unique id', () {
    final ids = platformRegistry.handlers.map((h) => h.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  test('no upcoming handler is enabled', () {
    expect(upcomingHandlers.any((h) => h.enabled), isFalse);
  });
}
