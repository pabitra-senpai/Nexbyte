import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/platforms/login_sites.dart';
import 'package:nexbyte/data/platforms/platform_registry.dart';

void main() {
  test('every login site belongs to a real, enabled platform', () {
    final ids = {
      for (final h in platformRegistry.handlers)
        if (h.enabled) h.id,
    };
    for (final s in loginSites) {
      expect(ids.contains(s.id), isTrue, reason: s.id);
    }
  });

  test('ids are unique and every address is https', () {
    final seen = <String>{};
    for (final s in loginSites) {
      expect(seen.add(s.id), isTrue, reason: 'duplicate ${s.id}');
      expect(s.loginUrl.startsWith('https://'), isTrue, reason: s.id);
      expect(s.cookieUrls, isNotEmpty, reason: s.id);
      for (final u in s.cookieUrls) {
        expect(u.startsWith('https://'), isTrue, reason: '${s.id} $u');
      }
    }
  });

  test('loginSiteById finds a site or returns null', () {
    expect(loginSiteById('youtube')?.name, 'YouTube');
    expect(loginSiteById('nope'), isNull);
  });
}
