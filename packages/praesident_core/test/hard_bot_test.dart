import 'dart:math';

import 'package:praesident_core/praesident_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  HardBot bot([int seed = 1]) => HardBot(random: Random(seed), deals: 60);

  test('legt die letzten Karten, statt zu passen', () {
    final round = RoundState(
      hands: [
        cards([Rank.five, Rank.six, Rank.seven]),
        cards([Rank.king, Rank.king]),
        cards([Rank.four, Rank.eight, Rank.nine]),
      ],
      leader: 0,
      settings: const RuleSettings(),
    );
    round.play(0, [round.hand(0).first]);
    // Platz 1 kann mit einem König übernehmen und danach ausmachen.
    expect(round.toMove, 1);
    bot().playTurn(round);
    expect(round.handSize(1), 1);
  });

  group('Anspielen mit Jokern', () {
    final bots = [EasyBot(random: Random(4)), MediumBot(), bot()];

    BotMove lead(Bot bot, List<Rank> hand) {
      final round = RoundState(
        hands: [
          cards(hand),
          n(Rank.ten, 6),
          n(Rank.queen, 6),
        ],
        leader: 0,
        settings: const RuleSettings(),
      );
      return bot.chooseMove(PlayerView.fromRound(round, 0));
    }

    test('verschenkt keinen Joker', () {
      for (final b in bots) {
        for (var i = 0; i < 20; i++) {
          final move = lead(b, [
            Rank.three,
            Rank.four,
            Rank.four,
            Rank.joker,
            Rank.joker,
          ]);
          expect(move.cards!.any((c) => c.isJoker), isFalse, reason: b.name);
        }
      }
    });

    test('macht mit Jokern und einer letzten Gruppe sicher aus', () {
      for (final b in bots) {
        final move = lead(b, [
          Rank.three,
          Rank.three,
          Rank.joker,
          Rank.joker,
        ]);
        expect(move.cards!.map((c) => c.rank), [Rank.joker, Rank.joker],
            reason: b.name);
      }
    });
  });

  for (final passIsFinal in [true, false]) {
    for (final wild in [true, false]) {
      test('spielt gültig zu Ende (passIsFinal: $passIsFinal, wild: $wild)',
          () {
        final random = Random(7);
        final match = playBotMatch(
          Match(
            playerCount: 5,
            settings: RuleSettings(
              rounds: 2,
              passIsFinal: passIsFinal,
              jokersAreWild: wild,
              autoPassWhenUnable: passIsFinal,
            ),
            random: random,
          ),
          [for (var p = 0; p < 5; p++) HardBot(random: random, deals: 20)],
        );
        expect(match.phase, MatchPhase.matchOver);
      });
    }
  }

  test('spielt mit „Jeder nur einmal“ gültig zu Ende', () {
    final random = Random(8);
    final match = playBotMatch(
      Match(
        playerCount: 4,
        settings: const RuleSettings(rounds: 2, oneTurnPerTrick: true),
        random: random,
      ),
      [for (var p = 0; p < 4; p++) HardBot(random: random, deals: 20)],
    );
    expect(match.phase, MatchPhase.matchOver);
  });

  test('ist im Schnitt stärker als „Mittel“', () {
    final random = Random(3);
    var hard = 0;
    var medium = 0;
    for (var i = 0; i < 80; i++) {
      final deck = shuffled(buildPacks(2), random);
      final hands = List.generate(4, (_) => <Card>[]);
      for (var j = 0; j < deck.length; j++) {
        hands[j % 4].add(deck[j]);
      }
      final round = RoundState(
        hands: hands,
        leader: random.nextInt(4),
        settings: const RuleSettings(),
      );
      final bots = [
        for (var p = 0; p < 4; p++)
          p.isEven == i.isEven
              ? HardBot(random: random, deals: 60)
              : MediumBot(),
      ];
      while (!round.isOver) {
        bots[round.toMove].playTurn(round);
      }
      final points = titlesForPlayerCount(4);
      for (var place = 0; place < 4; place++) {
        if (bots[round.finishOrder[place]] is HardBot) {
          hard += points[place].points;
        } else {
          medium += points[place].points;
        }
      }
    }
    expect(hard, greaterThan(medium));
  });

  test('Partie lässt sich nach einer Runde fortsetzen', () {
    final match = Match.resume(
      settings: const RuleSettings(rounds: 3),
      completedRounds: 1,
      scores: [3, 0, 2, 0],
      lastFinishOrder: [0, 2, 3, 1],
      random: Random(2),
    );
    match.startNextRound();
    expect(match.roundNumber, 2);
    expect(match.phase, MatchPhase.exchange);
    expect(match.exchanges.first.from, 1);
    expect(match.exchanges.first.to, 0);
    expect(
      () => Match.resume(
        settings: const RuleSettings(rounds: 3),
        completedRounds: 3,
        scores: [3, 0, 2, 0],
        lastFinishOrder: [0, 2, 3, 1],
      ),
      throwsArgumentError,
    );
  });
}
