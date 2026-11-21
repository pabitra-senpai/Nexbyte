import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/core/utils/semver.dart';

void main() {
  test('compareVersions', () {
    expect(compareVersions('1.0.0', '1.0.0'), 0);
    expect(compareVersions('1.0.1', '1.0.0'), greaterThan(0));
    expect(compareVersions('1.2.0', '1.10.0'), lessThan(0));
    expect(compareVersions('v2.0.0', '1.9.9'), greaterThan(0));
  });

  test('isNewerVersion', () {
    expect(isNewerVersion('1.1.0', '1.0.0'), isTrue);
    expect(isNewerVersion('1.0.0', '1.0.0'), isFalse);
    expect(isNewerVersion('0.9.0', '1.0.0'), isFalse);
    expect(isNewerVersion('garbage', '1.0.0'), isFalse);
  });
}
