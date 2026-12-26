import 'package:flutter_test/flutter_test.dart';
import 'package:iptv/playback/quality_policy.dart';

void main() {
  late QualityPolicy policy;
  setUp(() => policy = QualityPolicy());

  /// Fait passer la réserve de [from] à [to]; rend la première décision.
  (QualityMove, int) run(double from, double to, int seconds) {
    for (var i = 0; i < seconds; i++) {
      final reserve = from + (to - from) * i / seconds;
      final move = policy.tick(reserve: reserve, froze: false);
      if (move != QualityMove.stay) return (move, i);
    }
    return (QualityMove.stay, seconds);
  }

  test('réserve qui se remplit ou reste stable : on ne touche à rien', () {
    expect(run(5, 25, 280).$1, QualityMove.stay);
    policy = QualityPolicy();
    expect(run(8, 8, 600).$1, QualityMove.stay);
  });

  test('coupure de 34 s, réserve pleine : la réserve suffit', () {
    expect(run(60, 26, 34).$1, QualityMove.stay);
  });

  test('réserve basse qui fond : on descend avant le gel', () {
    final (move, at) = run(25, 0, 40);
    expect(move, QualityMove.down);
    expect(25 - 25 * at / 40, greaterThan(10));
  });

  test('un gel fait descendre tout de suite', () {
    expect(policy.tick(reserve: 0, froze: true), QualityMove.down);
  });

  test('remontée après 5 min de calme, deux fois plus après une rechute', () {
    expect(run(40, 40, 1000), (QualityMove.up, 299));
    policy.moved(QualityMove.up);
    run(40, 40, 60);
    policy.moved(QualityMove.down);
    expect(run(40, 40, 1000), (QualityMove.up, 599));
  });
}
