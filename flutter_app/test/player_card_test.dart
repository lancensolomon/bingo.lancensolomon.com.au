import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:bingo_caller/player_card.dart';

void main() {
  test('75 ball cards have correct columns and a free centre', () {
    for (var seed = 0; seed < 100; seed++) {
      final card = generateCard(75, Random(seed));
      final numbers = card.expand((r) => r).whereType<int>().toList();
      expect(numbers.length, 24); expect(numbers.toSet().length, 24); expect(card[2][2], isNull);
      for (var c = 0; c < 5; c++) { for (var r = 0; r < 5; r++) { final n = card[r][c]; if (n != null) expect(n, inInclusiveRange(c * 15 + 1, c * 15 + 15)); } }
    }
  });
  test('90 ball tickets have five numbers per row and ordered columns', () {
    for (var seed = 0; seed < 100; seed++) {
      final card = generateCard(90, Random(seed));
      final numbers = card.expand((r) => r).whereType<int>().toList();
      expect(numbers.length, 15); expect(numbers.toSet().length, 15);
      for (final row in card) { expect(row.whereType<int>().length, 5); }
      for (var c = 0; c < 9; c++) { final column = card.map((r) => r[c]).whereType<int>().toList(); expect(column, isNotEmpty); expect(column, orderedEquals([...column]..sort())); for (final n in column) { expect(n, inInclusiveRange(c == 0 ? 1 : c * 10, c == 8 ? 90 : c * 10 + 9)); } }
    }
  });
}
