import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:bingo_caller/audio_catalog.dart';

void main() {
  test('each caller resolves every number to a real asset', () {
    for (final caller in callers.keys) {
      for (var number = 1; number <= 90; number++) {
        final path = recordingFor(number, caller, true, Random(number));
        expect(File('assets/$path').existsSync(), isTrue, reason: path);
      }
    }
  });
  test('alternatives are optional and only selected when available', () {
    const caller = 'traditional/adult/au-en/lance';
    for (var number = 1; number <= 90; number++) {
      for (var seed = 0; seed < 10; seed++) {
        final path = recordingFor(number, caller, true, Random(seed));
        if (path.contains('traditional-alt')) expect(alternativeNumbers, contains(number));
        expect(recordingFor(number, caller, false, Random(seed)), startsWith('audio/traditional/'));
      }
    }
  });
}
