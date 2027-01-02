import 'dart:math';

import 'package:tarock_core/src/sim.dart';
import 'package:tarock_core/src/solver.dart';
import 'package:tarock_core/tarock_core.dart';
import 'package:test/test.dart';

void main() {
  /// Probiert alles durch, ohne Abkürzungen.
  bool tryAll(TarockSim sim) {
    if (sim.contract.isLostWith(sim.declarerTricks)) return false;
    if (sim.hands.every((h) => h == 0)) {
      return sim.declarerTricks == sim.contract.goal;
    }
    final mine = sim.toMove == sim.declarer;
    for (final card in sim.legal()) {
      if (tryAll(sim.copy()..play(card)) == mine) return mine;
    }
    return !mine;
  }

  test('offene Spiele werden genau ausgerechnet', () {
    final random = Random(5);
    var wins = 0;
    for (var i = 0; i < 400; i++) {
      final deck = List.of(tarockDeck)..shuffle(random);
      // Jede dritte Verteilung hat die Karten der Trull im Spiel.
      if (i % 3 == 0) deck.sort((a, b) => a.isTrull ? -1 : (b.isTrull ? 1 : 0));
      const each = 4;
      final cards = deck.sublist(0, each * tarockPlayers)..shuffle(random);
      final sim = TarockSim(
        contract: i.isEven ? TarockContract.bettler : TarockContract.piccolo,
        declarer: random.nextInt(4),
        toMove: random.nextInt(4),
        called: -1,
      );
      for (final (at, card) in cards.indexed) {
        sim.give(at % tarockPlayers, card.id);
      }
      for (var played = random.nextInt(4); played > 0; played--) {
        final legal = sim.legal();
        sim.play(legal[random.nextInt(legal.length)]);
      }
      final expected = tryAll(sim);
      if (expected) wins++;
      expect(TarockSolver(sim).solve(), expected, reason: 'Verteilung $i');
    }
    expect(wins, inInclusiveRange(40, 360));
  });
}
