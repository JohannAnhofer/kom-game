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

  group('Honneurs', () {
    const ranks = [Rank.ace, Rank.king, Rank.queen, Rank.jack];

    /// Eine Runde, in der Paar 1 die [count] höchsten Honneurs hat und Paar 0
    /// die übrigen. Jeder legt die erste erlaubte Karte.
    WhistMatch play(int count, {bool honours = true}) {
      final match = WhistMatch(rules: WhistRules(honours: honours));
      // Der Geber 0 sitzt an letzter Stelle und deckt die Pik 2 auf.
      final own = [for (final r in ranks.take(count)) c(Suit.spades, r)];
      final last = c(Suit.spades, Rank.two);
      final rest = [
        for (final card in whistDeck)
          if (card != last && !own.contains(card)) card,
      ];
      final others = rest.where((c) => isWhistHonour(c, Suit.spades)).toList();
      final small = rest.where((c) => !isWhistHonour(c, Suit.spades)).toList();
      final one = [...others, ...small.take(13 - others.length)];
      final free = small.skip(13 - others.length).toList();
      match.deal(_stack([
        one,
        [...own, ...free.take(13 - own.length)],
        free.skip(13 - own.length).take(13).toList(),
        [...free.skip(26 - own.length), last],
      ]));
      expect(match.trump, Suit.spades);
      while (match.toMove != null) {
        match.play(match.toMove!, match.legalCards().first);
      }
      return match;
    }

    test('vier zählen 4, drei zählen 2, zwei nichts', () {
      for (final (count, expected) in [
        (4, [4, 0]),
        (3, [2, 0]),
        (2, [0, 0]),
        (1, [0, 2]),
        (0, [0, 4]),
      ]) {
        final match = play(count);
        final byTricks = [for (final t in match.tricks) whistPoints(t)];
        if (byTricks.every((p) => p < 5)) {
          expect(match.honourPoints, expected);
        }
        expect(match.scores, [
          for (var team = 0; team < 2; team++)
            byTricks[team] + match.honourPoints[team],
        ]);
      }
    });

    test('ohne die Regel zählen nur Stiche', () {
      final match = play(4, honours: false);
      expect(match.honourPoints, [0, 0]);
      expect(match.scores, [for (final t in match.tricks) whistPoints(t)]);
    });

    test('viele Partien: Stiche zuerst, mit einem fehlenden Punkt nichts', () {
      final random = Random(8);
      final bot = WhistEasyBot(random: random);
      var wonByHonours = 0;
      var cutOff = 0;
      var oneShort = 0;
      for (var i = 0; i < 400; i++) {
        final match = WhistMatch(
          rules: WhistRules(target: WhistRules.targets[i % 3], honours: true),
          random: random,
        );
        final target = match.rules.target;
        while (match.phase != WhistPhase.matchOver) {
          final before = [...match.scores];
          match.startNextRound();
          final held = [
            for (var t = 0; t < 2; t++)
              [...match.hand(t), ...match.hand(t + 2)]
                  .where((c) => isWhistHonour(c, match.trump))
                  .length,
          ];
          expect(held[0] + held[1], 4);
          while (match.toMove != null) {
            final p = match.toMove!;
            match.play(p, bot.chooseCard(WhistView.of(match, p)));
          }
          final byTricks = [
            for (var t = 0; t < 2; t++) before[t] + whistPoints(match.tricks[t])
          ];
          final decided = byTricks.any((s) => s >= target);
          for (var t = 0; t < 2; t++) {
            final due = whistHonourPoints(held[t]);
            final short = before[t] == target - 1;
            if (due > 0 && decided) cutOff++;
            if (due > 0 && short && !decided) oneShort++;
            expect(match.honourPoints[t], decided || short ? 0 : due);
            expect(match.scores[t], byTricks[t] + match.honourPoints[t]);
          }
          if (!decided && match.phase == WhistPhase.matchOver) wonByHonours++;
        }
        expect(match.scores.where((s) => s >= target), hasLength(1));
      }
      expect([wonByHonours, cutOff, oneShort], everyElement(greaterThan(10)));
    });

    test('die Regel übersteht Speichern, fehlt sie, ist sie aus', () {
      const rules = WhistRules(target: 10, honours: true);
      expect(WhistRules.fromJson(rules.toJson()).honours, isTrue);
      expect(WhistRules.fromJson(const {'target': 5}).honours, isFalse);
    });
  });

  group('Robber', () {
    test('zwei gewonnene Partien entscheiden, jede beginnt bei null', () {
      final random = Random(11);
      final bot = WhistEasyBot(random: random);
      final lengths = <int>{};
      for (var i = 0; i < 200; i++) {
        final match = WhistMatch(
          rules: WhistRules(
            target: WhistRules.targets[i % 3],
            honours: i.isEven,
            rubber: true,
          ),
          random: random,
        );
        final target = match.rules.target;
        final won = [0, 0];
        var dealer = match.dealer;
        while (match.phase != WhistPhase.matchOver) {
          expect(won, everyElement(lessThan(2)));
          final wasWon = match.scores.any((s) => s >= target);
          final before = wasWon ? [0, 0] : [...match.scores];
          match.startNextRound();
          expect(match.scores, before);
          expect(match.dealer, (dealer + 1) % 4);
          dealer = match.dealer;
          while (match.toMove != null) {
            final p = match.toMove!;
            match.play(p, bot.chooseCard(WhistView.of(match, p)));
          }
          for (var t = 0; t < 2; t++) {
            if (match.scores[t] >= target) won[t]++;
          }
          expect(match.games, won);
        }
        expect(won.where((w) => w == 2), hasLength(1));
        lengths.add(won[0] + won[1]);
      }
      expect(lengths, {2, 3});
    });

    test('Fortsetzen mit gewonnenen Partien, falsche Werte', () {
      WhistMatch resume(List<int> games, {bool rubber = true}) =>
          WhistMatch.resume(
            rules: WhistRules(rubber: rubber),
            completedRounds: 4,
            lastDealer: 0,
            scores: [3, 0],
            games: games,
          );
      expect(resume([1, 1]).games, [1, 1]);
      expect(() => resume([2, 0]), throwsArgumentError);
      expect(() => resume([-1, 0]), throwsArgumentError);
      expect(() => resume([1]), throwsArgumentError);
      expect(() => resume([1, 0], rubber: false), throwsArgumentError);
    });

    test('die Regel übersteht Speichern, fehlt sie, ist sie aus', () {
      const rules = WhistRules(target: 7, rubber: true);
      expect(WhistRules.fromJson(rules.toJson()).rubber, isTrue);
      expect(WhistRules.fromJson(const {'target': 5}).rubber, isFalse);
    });

    test('Platz 1 sieht seine Partien zuerst, die Nummer der Partie stimmt',
        () {
      final match = WhistMatch.resume(
        rules: const WhistRules(rubber: true),
        completedRounds: 4,
        lastDealer: 3,
        scores: [0, 0],
        games: [1, 0],
      );
      final seats = [
        for (var i = 0; i < 4; i++) SeatInfo('$i', SeatStatus.bot),
      ];
      WhistSnapshot seen() => WhistSnapshot.fromJson(
            WhistSnapshot.of(match, seats, 1).toJson(),
          );
      match.deal(_stack([
        _suit(Suit.hearts),
        _suit(Suit.clubs),
        _suit(Suit.diamonds),
        _suit(Suit.spades),
      ]));
      expect(seen().games, [0, 1]);
      expect((seen().gameNumber, seen().isGameOver), (2, false));
      while (match.toMove != null) {
        match.play(match.toMove!, match.legalCards().first);
      }
      expect(match.phase, WhistPhase.matchOver);
      expect(seen().games, [0, 2]);
      expect((seen().gameNumber, seen().isGameOver), (2, true));
    });
  });
}
