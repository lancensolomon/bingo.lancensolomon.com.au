import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:bingo_caller/game.dart';
void main(){
  for(final total in [75,90]){
    test('$total balls are unique and exhausted correctly',(){
      final g=BingoGame(total:total);final random=Random(42);
      for(var i=0;i<total;i++){expect(g.draw(random),isNotNull);}
      expect(g.balls.toSet().length,total);expect(g.balls.every((n)=>n>=1&&n<=total),isTrue);expect(g.draw(),isNull);
    });
  }
  test('75 ball labels',(){final g=BingoGame(total:75);expect(g.label(1),'B 1');expect(g.label(75),'O 75');});
}
