import 'package:flutter_test/flutter_test.dart';
import 'package:hum/plays.dart';

void main() {
  test('counts a play once after enough listening, not after seeking', () {
    final counter = PlayCounter();
    var counted = 0;
    void play(String id, int from, int to, int length) {
      for (var s = from; s <= to; s++) {
        if (counter.tick(id, Duration(seconds: s), Duration(seconds: length))) counted++;
      }
    }

    play('a', 0, 10, 200);
    play('a', 190, 200, 200);
    expect(counted, 0);
    play('b', 0, 100, 200);
    expect(counted, 1);
    play('b', 0, 31, 200);
    expect(counted, 2);
    play('c', 0, 10, 20);
    expect(counted, 3);
  });
}
