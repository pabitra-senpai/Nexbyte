import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/platforms/browse_sites.dart';

void main() {
  test('every browse entry belongs to a real platform', () {
    expect(browseSitesWithoutHandler(), isEmpty);
  });

  test('every browse address is https', () {
    for (final e in browseHomeUrls.entries) {
      expect(e.value.startsWith('https://'), isTrue, reason: e.key);
    }
  });

  test('browseHomeUrl finds a site or returns null', () {
    expect(browseHomeUrl('youtube'), 'https://m.youtube.com/');
    expect(browseHomeUrl('nope'), isNull);
  });
}
