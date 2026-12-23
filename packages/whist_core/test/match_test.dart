import 'dart:math';

import 'package:test/test.dart';
import 'package:whist_core/whist_core.dart';

Card c(Suit suit, Rank rank) =>
    whistDeck.firstWhere((c) => c.suit == suit && c.rank == rank);

/// Ein Stapel, bei dem Geber 0 die Hände so verteilt; `hands[3]` endet mit
/// der Trumpfkarte des Gebers. Reihenfolge: links vom Geber beginnend.
List<Card> _stack(List<List<Card>> hands) => [
      for (var i = 0; i < 13; i++)
        for (final h in hands) h[i],
    ];

List<Card> _suit(Suit s) => whistSorted(whistDeck.where((c) => c.suit == s));

void main() {
  test('52 Karten, die Trumpfkarte gehört dem Geber', () {
    expect(whistDeck, hasLength(52));
    expect([for (final (i, c) in whistDeck.indexed) c.id == i],
        everyElement(isTrue));
    final match = WhistMatch(firstDealer: 2, random: Random(3))
      ..startNextRound();
    expect(match.dealer, 2);
    expect(match.toMove, 3);
    expect(match.hand(2), contains(match.trumpCard));
    for (var p = 0; p < 4; p++) {
      expect(match.hand(p), hasLength(13));
    }
  });

  test('die 2 ist die niedrigste, das Ass die höchste Karte', () {
    final hearts = _suit(Suit.hearts);
    expect(hearts.first.rank, Rank.two);
    expect(hearts.last.rank, Rank.ace);
  });

  test('wer sticht: höchste Karte der Farbe, sonst höchster Trumpf', () {
    int winner(List<Card> trick) => whistWinner(trick, Suit.spades);
    expect(
      winner([
        c(Suit.hearts, Rank.two),
        c(Suit.hearts, Rank.king),
        c(Suit.clubs, Rank.ace),
        c(Suit.hearts, Rank.ten),
      ]),
      1,
    );
    expect(
      winner([
        c(Suit.hearts, Rank.ace),
        c(Suit.spades, Rank.two),
        c(Suit.spades, Rank.three),
        c(Suit.hearts, Rank.king),
      ]),
      2,
    );
  });

  test('Farbe bedienen ist Pflicht, sonst ist alles erlaubt', () {
    final hand = [c(Suit.hearts, Rank.two), c(Suit.clubs, Rank.ace)];
    expect(whistLegal(hand, Suit.hearts), [hand.first]);
    expect(whistLegal(hand, Suit.diamonds), hand);
    expect(whistLegal(hand, null), hand);
  });

  test('unerlaubte Züge werden abgelehnt und ändern nichts', () {
    final match = WhistMatch(random: Random(1))..startNextRound();
    final lead = match.hand(1).first;
    expect(() => match.play(2, match.hand(2).first),
        throwsA(isA<IllegalMoveException>()));
    expect(() => match.play(1, match.hand(2).first),
        throwsA(isA<IllegalMoveException>()));
    match.play(1, lead);
    final hand = match.hand(2);
    if (hand.any((c) => c.suit == lead.suit)) {
      final wrong = hand.firstWhere((c) => c.suit != lead.suit);
      expect(() => match.play(2, wrong), throwsA(isA<IllegalMoveException>()));
    }
    expect(match.events, hasLength(1));
    expect(match.toMove, 2);
  });

  test('alle 13 Stiche geben 7 Punkte und gewinnen kurzes Whist', () {
    // Der Geber (Platz 0) hat alle Trümpfe.
    final match = WhistMatch()
      ..deal(_stack([
        _suit(Suit.hearts),
        _suit(Suit.clubs),
        _suit(Suit.diamonds),
        _suit(Suit.spades),
      ]));
    expect(match.trump, Suit.spades);
    while (match.toMove != null) {
      match.play(match.toMove!, match.legalCards().first);
    }
    expect(match.tricks, [13, 0]);
    expect(match.scores, [7, 0]);
    expect(match.phase, WhistPhase.matchOver);
  });

  test('der Geber wechselt, bis ein Paar das Ziel erreicht', () {
    final random = Random(5);
    final match =
        WhistMatch(rules: const WhistRules(target: 10), random: random);
    final bot = WhistMediumBot();
    var previous = 3;
    while (match.phase != WhistPhase.matchOver) {
      final before = match.scores[0] + match.scores[1];
      match.startNextRound();
      expect(match.dealer, (previous + 1) % 4);
      previous = match.dealer;
      while (match.toMove != null) {
        final p = match.toMove!;
        match.play(p, bot.chooseCard(WhistView.of(match, p)));
      }
      expect(match.tricks[0] + match.tricks[1], 13);
      expect(match.scores[0] + match.scores[1] - before,
          match.tricks.reduce(max) - 6);
    }
    expect(match.scores.where((s) => s >= 10), hasLength(1));
  });

  test('Fortsetzen: nächster Geber, Punkte, falsche Werte', () {
    WhistMatch resume(int rounds, int dealer, List<int> scores) =>
        WhistMatch.resume(
          rules: const WhistRules(),
          completedRounds: rounds,
          lastDealer: dealer,
          scores: scores,
        );
    final match = resume(2, 3, [4, 1])..startNextRound();
    expect(match.roundNumber, 3);
    expect(match.dealer, 0);
    expect(match.scores, [4, 1]);
    expect(() => resume(0, 0, [0, 0]), throwsArgumentError);
    expect(() => resume(1, 4, [0, 0]), throwsArgumentError);
    expect(() => resume(1, 0, [5, 0]), throwsArgumentError);
    expect(() => resume(1, 0, [1]), throwsArgumentError);
  });
}
