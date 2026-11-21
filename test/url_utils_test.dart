import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/core/utils/file_names.dart';
import 'package:nexbyte/core/utils/url_utils.dart';

void main() {
  group('extractFirstUrl', () {
    test('finds the link inside shared text', () {
      expect(extractFirstUrl('Watch this https://youtu.be/abc123 now'), 'https://youtu.be/abc123');
    });
    test('removes trailing punctuation', () {
      expect(extractFirstUrl('see https://youtu.be/abc123.'), 'https://youtu.be/abc123');
    });
    test('returns null when there is no link', () {
      expect(extractFirstUrl('hello world'), isNull);
    });
  });

  group('parseLink', () {
    test('accepts links without scheme', () {
      expect(parseLink('youtu.be/abc123')?.host, 'youtu.be');
    });
    test('rejects plain words', () {
      expect(parseLink('hello'), isNull);
      expect(parseLink(''), isNull);
    });
  });

  test('safeFileName removes illegal characters', () {
    expect(safeFileName('a/b:c*d?'), 'a_b_c_d_');
    expect(safeFileName('   '), 'nexbyte');
  });
}
