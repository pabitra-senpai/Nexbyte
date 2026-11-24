import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/core/utils/formatters.dart';

void main() {
  final now = DateTime(2026, 11, 24, 12);

  test('formatAgo says how long ago something happened', () {
    expect(formatAgo(now.subtract(const Duration(seconds: 20)), now: now), 'just now');
    expect(formatAgo(now.subtract(const Duration(minutes: 5)), now: now), '5 min ago');
    expect(formatAgo(now.subtract(const Duration(hours: 3)), now: now), '3 h ago');
    expect(formatAgo(now.subtract(const Duration(days: 1, hours: 2)), now: now), '1 day ago');
    expect(formatAgo(now.subtract(const Duration(days: 4)), now: now), '4 days ago');
  });

  test('formatAgo treats a time in the future (clock changed) as just now', () {
    expect(formatAgo(now.add(const Duration(minutes: 10)), now: now), 'just now');
  });
}
