import 'dart:math';

import 'package:krone_core/krone_core.dart';
import 'package:test/test.dart';

/// Ein Würfel, den man samt seinem Zustand kopieren kann.
class CopyableRandom implements Random {
  CopyableRandom(this._state);

  int _state;

  CopyableRandom copy() => CopyableRandom(_state);

  @override
  int nextInt(int max) {
    _state = (_state * 1103515245 + 12345) & 0x7fffffff;
    return (_state >> 8) % max;
  }

  @override
  bool nextBool() => nextInt(2) == 1;

  @override
  double nextDouble() => nextInt(1 << 20) / (1 << 20);
}

void main() {
  for (final (i, packs) in const [
    [1, 2],
    [3, 4],
    [5, 6],
    [2, 7],
    [8, 9],
    [6, 10],
    [1, 3, 9],
  ].indexed) {
    test('eine Kopie geht genauso weiter wie die Runde, Packs $packs', () {
      final random = CopyableRandom(i + 1);
      final match = KroneMatch(
        players: 4 + i % 3,
        rules: KroneRules(packs: packs, rounds: 3),
        random: random,
      );
      final copies = <KroneRound>[];
      var moves = 0;
      KroneMove choose(KroneRound round) => (round.events.length % 3 == 0
              ? KroneMediumBot()
              : KroneEasyBot(random: Random(round.events.length)))
          .chooseMove(KroneView.ofRound(round, round.toMove!));
      while (match.phase != KronePhase.matchOver) {
        copies.clear();
        match.startNextRound();
        while (match.toMove != null) {
          if (moves++ % 7 == 0) {
            copies.add(match.round.sketch(0).copy(random.copy()));
          }
          final move = choose(match.round);
          for (final copy in copies) {
            choose(copy).tryOn(copy, copy.toMove!);
          }
          move.applyTo(match, match.toMove!);
          for (final copy in copies) {
            expect(copy.toMove, match.toMove);
            expect(copy.events.length, match.round.events.length);
            expect(
              copy.events.last.toJson(),
              match.round.events.last.toJson(),
            );
          }
          if (copies.length > 6) copies.removeAt(0);
        }
        for (final copy in copies) {
          expect(copy.finishOrder, match.round.finishOrder);
        }
      }
    });
  }
}
