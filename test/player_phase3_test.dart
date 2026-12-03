import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/features/player/player_screen.dart';

void main() {
  group('playerErrorReason', () {
    test('a file that is gone says so', () {
      expect(playerErrorReason(Exception('x'), fileMissing: true), contains('not there any more'));
    });

    test('a format the phone cannot decode says another app may help', () {
      final e = PlatformException(code: 'VideoError', message: 'Source error: unsupported container format');
      expect(playerErrorReason(e, fileMissing: false), contains('Another app may be able to'));
    });

    test('anything else gets the general line', () {
      expect(playerErrorReason(Exception('boom'), fileMissing: false), contains('could not open this file'));
      expect(playerErrorReason(null, fileMissing: false), contains('could not open this file'));
    });
  });
}
