import 'dart:math';

import 'package:krone_core/krone_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  test('Die KI wartet, wenn ein Mensch die Jägerin legen könnte', () {
    for (var seed = 0; seed < 40; seed++) {
      final match = KroneMatch(
        players: 4,
        rules: KroneRules(packs: [1]),
        random: Random(seed),
      );
      final table = KroneGame(
        settings: match.rules,
        createBot: KroneMediumBot.new,
        resume: (_) => match,
      ).begin(4, Random(seed))
        ..nextRound();
      final owner = [
        for (var p = 0; p < 4; p++)
          if (match.round.hand(p).contains(huntress)) p,
      ].firstOrNull;
      // Wer den Stich beginnt, lässt sich nicht überspringen.
      expect(table.hesitation((seat) => seat != owner), Duration.zero);
      final leader = table.toMove!;
      final low = match.round
          .hand(leader)
          .reduce((a, b) => a.rank.index <= b.rank.index ? a : b);
      match.play(leader, KronePlay.plain([low]));
      final waits = owner != null && owner != leader && owner != table.toMove;
      expect(
        table.hesitation((seat) => seat != owner),
        waits ? kroneJumpTime : Duration.zero,
      );
      expect(table.hesitation((seat) => true), Duration.zero);
    }
  });

  test('am gemeinsamen Tisch: Nachrichten werden geprüft', () {
    final match = KroneMatch.resume(
      rules: KroneRules(rounds: 3),
      completedRounds: 2,
      lastDealer: 0,
      scores: [0, 0, 0, 0],
      lastFinishOrder: [0, 1, 2, 3],
      random: Random(2),
    );
    final table = KroneGame(
      settings: KroneRules(rounds: 3),
      createBot: KroneMediumBot.new,
      resume: (_) => match,
    ).begin(4, Random(2))
      ..nextRound();
    payTribute(match);
    final illegal = throwsA(isA<IllegalMoveException>());
    void send(int seat, String action, [List<int> cards = const []]) =>
        table.move(seat, MoveMessage(table.time, action, cards));

    expect(table.toMove, 0);
    expect(table.awaited, [0]);
    for (final cards in [
      <int>[],
      [-1],
      [99],
      [0, 1],
    ]) {
      expect(() => send(0, 'alms', cards), illegal);
    }
    expect(() => send(0, 'pass'), illegal);
    expect(() => send(0, 'schummeln'), illegal);
    final events = table.time.$2;
    table.move(
      0,
      KroneMoveMessage(
          table.time, KroneGiveAlms(match.round.hand(0).first.rank)),
    );
    expect(table.time.$2, events + 1);
    expect(table.displayTime(events), const Duration(milliseconds: 2600));
    table.move(
      1,
      KroneMoveMessage(
          table.time, KroneGiveAlms(match.round.hand(1).first.rank)),
    );
    final leader = table.toMove!;
    final card = match.round.hand(leader).first;
    expect(() => send(leader, 'play', [9999]), illegal);
    expect(() => send((leader + 1) % 4, 'play', [card.id]), illegal);
    table.move(leader, KroneMoveMessage(table.time, KronePlay.plain([card])));
    expect(match.round.hand(leader), isNot(contains(card)));
  });

  test('die KI spielt eine Partie zu Ende', () async {
    final table = KroneGame(
      settings: KroneRules(rounds: 3),
      createBot: KroneMediumBot.new,
    ).begin(6, Random(4));
    while (!table.isOver) {
      table.nextRound();
      while (table.toMove != null) {
        (await table.think(table.toMove!))();
      }
      expect(table.isRoundOver || table.isOver, isTrue);
    }
  });

  test('Würfel zeigen nur Augen, die es gibt', () {
    final random = Random(1);
    for (final die in Die.values) {
      final rolls = {for (var i = 0; i < 500; i++) die.roll(random)};
      expect(rolls, {for (var n = 1; n <= die.sides; n++) n});
    }
  });
}
