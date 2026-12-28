import 'dart:math';

import 'package:schnapsen_core/schnapsen_core.dart';
import 'package:test/test.dart';

import 'match_test.dart' show cards;

void main() {
  // Aus einer echten Partie: Die KI legte die Herz-Zehn ab und behielt König
  // und Dame. Der Zehnergang war damit genauso sicher, aber für die anderen
  // sah das Auflegen falsch aus.
  test('von sicheren Karten einer Farbe behält die KI die höchsten', () {
    final random = Random(4);
    const kept = 'hD hK cB cD cK cX';
    const johny = 'pK pX hB kK kA cA';
    for (final other in ['pB', 'pD', 'pA', 'kB', 'kD', 'kX', 'hA']) {
      final eight = cards('$kept hX $other');
      final franz = [
        for (final c in schnapsenDeck)
          if (!eight.contains(c) && !cards(johny).contains(c)) c,
      ];
      for (var i = 0; i < 12; i++) {
        final own = shuffled(eight, random);
        final hands = [cards(johny), own.take(6).toList(), franz];
        for (final bot in [
          ContractBot.medium(random: random),
          ContractBot.hard(random: random),
        ]) {
          final m = ContractMatch(ContractSeats.three, firstDealer: 2)
            ..deal([
              for (final h in hands) ...h.take(3),
              ...own.skip(6),
              for (final h in hands) ...h.skip(3),
            ])
            ..nameTrump(0)
            ..bid(0)
            ..bid(1, Contract.zehnergang.plain)
            ..bid(2);
          expect(m.board.step, ContractStep.discard);
          final move = bot.chooseMove(ContractView.of(m, 1));
          expect(move.action, ContractAction.discard, reason: '$move');
          expect(move.cards, isNot(contains(cards('hX').single)),
              reason: '$own');
          expect(move.cards, isNot(contains(cards('cX').single)),
              reason: '$own');
        }
      }
    }
  });
}
