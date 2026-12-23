import 'dart:math';

import 'package:schnapsen_core/schnapsen_core.dart';
import 'package:test/test.dart';

import 'match_test.dart' show card, deal, play;

/// Punkte von [bot] minus Punkte von [other], jede Verteilung von beiden
/// Seiten gespielt.
int _lead(int deals, SchnapsenBot bot, SchnapsenBot other) {
  final random = Random(11);
  var sum = 0;
  for (var i = 0; i < deals; i++) {
    final deck = shuffled(schnapsenDeck, random);
    for (var side = 0; side < 2; side++) {
      final match = SchnapsenMatch()..deal(deck);
      while (match.toMove != null) {
        final p = match.toMove!;
        (p == side ? bot : other)
            .chooseMove(SchnapsenView.of(match, p))
            .applyTo(match, p);
      }
      sum += match.scores[side] - match.scores[1 - side];
    }
  }
  return sum;
}

void main() {
  test('„Mittel“ ist deutlich besser als „Leicht“', () {
    expect(
      _lead(300, SchnapsenMediumBot(), SchnapsenEasyBot(random: Random(2))),
      greaterThan(300),
    );
  });

  test('„Schwer“ ist deutlich besser als „Mittel“', () {
    expect(
      _lead(
        80,
        SchnapsenHardBot(random: Random(3), deals: 60),
        SchnapsenMediumBot(),
      ),
      greaterThan(40),
    );
  });

  test('tauscht den Buben, sagt an und dreht mit starken Karten zu', () {
    SchnapsenMove choose(SchnapsenBot bot, SchnapsenMatch m) =>
        bot.chooseMove(SchnapsenView.of(m, m.toMove!));
    final medium = SchnapsenMediumBot();
    final hard = SchnapsenHardBot(random: Random(1));
    for (final bot in [medium, hard]) {
      final m = deal('hB pX kK kD cB', 'pD pA hD cD cK', 'hA');
      expect(choose(bot, m).action, SchnapsenAction.swap);
    }
    final meld = deal('pB pX kK kD cB', 'pD pA hD cD cK', 'hA');
    expect(choose(medium, meld).card, card('kD'));
    final strong = deal('hA hX hK hD kA', 'pD pA pX cD cK', 'hB');
    expect(choose(medium, strong).action, SchnapsenAction.close);
  });

  test('meldet 66, sobald es sich ausgeht, auch mit einem Paar', () {
    for (final bot in [
      SchnapsenMediumBot(),
      SchnapsenHardBot(random: Random(1)),
    ]) {
      final m = deal('hA hK hD kA kX', 'cK pX cA pB kB', 'hB');
      play(m, 'kX pX kA cK');
      final move = bot.chooseMove(SchnapsenView.of(m, 0));
      expect(move.action, SchnapsenAction.claim);
      expect(move.card!.suit, Suit.hearts);
      play(m, 'hD pB');
      final later = bot.chooseMove(SchnapsenView.of(m, 0));
      expect(later.action, SchnapsenAction.claim);
      expect(later.card, isNull);
    }
  });

  test('ohne Talon spielt „Schwer“ perfekt', () {
    final random = Random(21);
    final hard = SchnapsenHardBot(random: random, deals: 2);
    var checked = 0;
    while (checked < 60) {
      final deck = shuffled(schnapsenDeck, random);
      final moves = <Card>[];
      var m = _replay(deck, moves);
      while (m.toMove != null && (m.board.talon > 0 || m.hand(0).length > 4)) {
        final legal = m.legalCards();
        moves.add(legal[random.nextInt(legal.length)]);
        m = _replay(deck, moves);
      }
      if (m.toMove == null) continue;
      checked++;
      final me = m.toMove!;
      final chosen = hard.chooseMove(SchnapsenView.of(m, me)).card!;
      expect(
        _value(deck, [...moves, chosen], me),
        _value(deck, moves, me),
        reason: '$deck $moves $chosen',
      );
    }
  });
}

SchnapsenMatch _replay(List<Card> deck, List<Card> moves) {
  final m = SchnapsenMatch()..deal(deck);
  for (final c in moves) {
    // Hier meldet sich jeder, sobald es sich ausgeht.
    final p = m.toMove!;
    SchnapsenView.of(m, p).claiming(SchnapsenMove.play(c)).applyTo(m, p);
    if (m.toMove case final p? when SchnapsenView.of(m, p).canProve66()) {
      m.claim(p);
    }
  }
  return m;
}

/// Bestes Ergebnis für [player] nach den echten Regeln, ohne Abkürzungen.
int _value(List<Card> deck, List<Card> moves, int player) {
  final m = _replay(deck, moves);
  if (m.board.result case final r?) {
    return r.winner == player ? r.points : -r.points;
  }
  final values = [
    for (final c in m.legalCards()) _value(deck, [...moves, c], player),
  ];
  return values.reduce(m.toMove == player ? max : min);
}
