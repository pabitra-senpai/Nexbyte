import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/engine/engine_channel.dart';

void main() {
  test('nothing imported by default', () {
    expect(CookiesInfo.fromMap(null).imported, isFalse);
    expect(CookiesInfo.fromMap({'imported': false}).imported, isFalse);
  });

  test('reads what the native side reports', () {
    final i = CookiesInfo.fromMap({
      'imported': true,
      'count': 12,
      'domains': ['youtube.com', 'google.com'],
      'domainCount': 3,
      'savedAt': 1700000000000,
    });
    expect(i.imported, isTrue);
    expect(i.count, 12);
    expect(i.domains, ['youtube.com', 'google.com']);
    expect(i.domainCount, 3);
    expect(i.savedAt, DateTime.fromMillisecondsSinceEpoch(1700000000000));
  });
}
