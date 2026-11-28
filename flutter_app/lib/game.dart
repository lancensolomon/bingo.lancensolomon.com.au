import 'dart:math';
class BingoGame {
  BingoGame({this.total = 90, List<int>? balls}) : balls = List.of(balls ?? []);
  final int total;
  final List<int> balls;
  int? get current => balls.isEmpty ? null : balls.last;
  int? draw([Random? random]) {
    final remaining = List.generate(total, (i) => i + 1).where((n) => !balls.contains(n)).toList();
    if (remaining.isEmpty) return null;
    final n = remaining[(random ?? Random.secure()).nextInt(remaining.length)];
    balls.add(n);
    return n;
  }
  String label(int n) => total == 75 ? '${'BINGO'[(n-1) ~/ 15]} $n' : '$n';
}
