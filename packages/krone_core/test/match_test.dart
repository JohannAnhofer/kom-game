import 'dart:convert';
import 'dart:math';

import 'package:krone_core/krone_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

const _seats = [
  SeatInfo('A', SeatStatus.present),
  SeatInfo('B', SeatStatus.bot),
  SeatInfo('C', SeatStatus.bot),
  SeatInfo('D', SeatStatus.bot),
  SeatInfo('E', SeatStatus.bot),
];

void main() {
  test('zehn verschiedene Packs, genau eine Startkarte', () {
    expect(kroneDeck, hasLength(550));
    for (final (i, card) in kroneDeck.indexed) {
      expect(card.id, i);
    }
    expect(kroneDeck.where(isStartCard).map(kronePackOf), [2]);
    final deck = KroneRules(packs: [7, 2, 7]).deck;
    expect(deck, hasLength(110));
    expect(deck.map(kronePackOf).toSet(), {2, 7});
  });

  test('Unsinn in den Regeln wird abgelehnt', () {
    expect(() => KroneRules(packs: const []), throwsArgumentError);
    expect(() => KroneRules(packs: const [0]), throwsArgumentError);
    expect(() => KroneRules(packs: const [11]), throwsArgumentError);
    expect(() => KroneRules(rounds: 2), throwsArgumentError);
    expect(
      () => KroneRules.fromJson({'packs': 3, 'rounds': 4}),
      throwsFormatException,
    );
    for (final players in [3, 9]) {
      expect(
        () => KroneMatch(players: players, rules: KroneRules()),
        throwsArgumentError,
      );
    }
  });

  test('übrige Karten gehen reihum ab links vom Geber', () {
    final match = KroneMatch(
      players: 4,
      rules: KroneRules(packs: const [1]),
      firstDealer: 2,
    )..startNextRound();
    expect(match.dealer, 2);
    expect(match.dealtSizes, [14, 14, 13, 14]);
  });

  test('ganze Partien: Karten, Ränge und Punkte stimmen', () {
    final random = Random(5);
    for (var i = 0; i < 200; i++) {
      final players = 4 + i % 5;
      final rules = KroneRules(
        packs: [
          1 + random.nextInt(kronePacksWithAbilities),
          1 + random.nextInt(10)
        ],
        rounds: 3 + i % 3,
      );
      final bot = i.isEven ? KroneEasyBot(random: random) : KroneMediumBot();
      final match = KroneMatch(players: players, rules: rules, random: random);
      while (match.phase != KronePhase.matchOver) {
        final before = [...match.scores];
        final king = match.lastFinishOrder?.first;
        match.startNextRound();
        if (king != null) {
          expect(match.toMove, match.round.question?.player ?? king);
        }
        playRound(match, bot, check: () {
          final gone = <Card>[];
          for (final e in match.round.events) {
            switch (e) {
              case KronePlayed(:final cards):
                gone.addAll(cards);
              case KroneStartCard(:final card):
                gone.add(card);
              case KroneDiscarded(:final cards):
                gone.addAll(cards);
              case KroneTaken(:final cards):
                gone.removeWhere(cards.contains);
              default:
            }
          }
          final cards = [
            for (var p = 0; p < players; p++) ...match.round.hand(p),
            ...gone,
          ];
          expect(cards, hasLength(rules.deck.length));
          expect(cards.toSet(), hasLength(rules.deck.length));
        });
        final order = match.lastFinishOrder!;
        expect(order.toSet(), hasLength(players));
        expect(
          [for (final p in order) match.scores[p] - before[p]],
          [4, 2, for (var c = 4; c < players; c++) 1, 0, 0],
        );
        // Selbst der Letzte kann seine Karten noch verlieren.
        for (final p in order.take(players - 1)) {
          expect(match.round.hand(p), isEmpty);
        }
        expect(
          match.round.events.whereType<KroneStartCard>(),
          hasLength(rules.packs.contains(2) ? 1 : 0),
        );
      }
      expect(match.roundNumber, rules.rounds);
      expect(match.startNextRound, throwsStateError);
    }
  });

  test('Fortsetzen: nächster Geber, Tribut an den König', () {
    final match = KroneMatch.resume(
      rules: KroneRules(),
      completedRounds: 2,
      lastDealer: 3,
      scores: [4, 6, 1, 3],
      lastFinishOrder: [1, 0, 3, 2],
      random: Random(1),
    )..startNextRound();
    payTribute(match);
    expect(match.round.awaitsAlms, isTrue);
    expect(match.roundNumber, 3);
    expect(match.dealer, 0);
    expect(match.scores, [4, 6, 1, 3]);
    expect(match.toMove, 1);
    for (final (completed, dealer, order) in [
      (4, 0, [0, 1, 2, 3]),
      (0, 0, [0, 1, 2, 3]),
      (1, 4, [0, 1, 2, 3]),
      (1, 0, [0, 1, 2, 2]),
      (1, 0, [0, 1, 2]),
    ]) {
      expect(
        () => KroneMatch.resume(
          rules: KroneRules(),
          completedRounds: completed,
          lastDealer: dealer,
          scores: [0, 0, 0, 0],
          lastFinishOrder: order,
        ),
        throwsArgumentError,
      );
    }
  });

  test('Stand aus Sicht jedes Platzes, ohne fremde Karten', () {
    for (final packs in const [
      [2, 9],
      [3, 5],
      [4, 5],
    ]) {
      final match = KroneMatch.resume(
        rules: KroneRules(packs: packs),
        completedRounds: 1,
        lastDealer: 0,
        scores: [4, 2, 1, 0, 0],
        lastFinishOrder: [0, 1, 2, 3, 4],
        random: Random(3),
      )..startNextRound();
      playRound(match, KroneMediumBot(), check: () {
        for (var seat = 0; seat < 5; seat++) {
          final text = jsonEncode(KroneSnapshot.of(match, _seats, seat));
          final copy =
              KroneSnapshot.fromJson(jsonDecode(text) as Map<String, Object?>);
          expect(jsonEncode(copy), text);
          expect(copy.seats.first.name, _seats[seat].name);
          expect(copy.hand, match.round.hand(seat));
          final secret =
              match.round.question?.ability == KroneAbility.runeShield &&
                  match.toMove != seat;
          expect(copy.toMove, secret ? null : (match.toMove! - seat) % 5);
          // Was zur Wahl steht, geht nur den Gefragten etwas an.
          if (match.toMove != seat) expect(copy.question, isNull);
          expect(copy.scores.first, match.scores[seat]);
          for (final gift in copy.events.whereType<KroneGift>()) {
            expect(gift.cards == null, !gift.involves(0));
          }
        }
      });
    }
  });

  test('„Mittel“ schlägt „Leicht“ deutlich', () {
    final random = Random(9);
    final bots = [
      KroneMediumBot(),
      for (var i = 0; i < 3; i++) KroneEasyBot(random: random),
    ];
    var kings = 0;
    for (var i = 0; i < 60; i++) {
      final match =
          KroneMatch(players: 4, rules: KroneRules(rounds: 3), random: random)
            ..startNextRound();
      while (match.toMove != null) {
        final p = match.toMove!;
        bots[p].chooseMove(KroneView.of(match, p)).applyTo(match, p);
      }
      if (match.lastFinishOrder!.first == 0) kings++;
    }
    expect(kings, greaterThan(45));
  });
}
