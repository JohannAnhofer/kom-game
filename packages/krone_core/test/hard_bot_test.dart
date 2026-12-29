import 'dart:math';

import 'package:krone_core/krone_core.dart';
import 'package:test/test.dart';

void main() {
  /// Eine Partie, in der die Runde mit [packs] begonnen hat.
  KroneMatch started(int players, List<int> packs, int seed) => KroneMatch(
        players: players,
        rules: KroneRules(packs: packs, rounds: 3),
        random: Random(seed),
      )
        ..lastFinishOrder = [for (var p = 0; p < players; p++) p]
        ..startNextRound();

  for (final (players, packs) in const [
    (4, [1, 2]),
    (5, [3, 4]),
    (6, [5, 6]),
    (4, [7, 8]),
    (5, [9, 10]),
    (8, [1, 5, 9]),
  ]) {
    test('spielt $players-mal gegen sich selbst, Packs $packs', () {
      final match = started(players, packs, players);
      final random = Random(1);
      while (match.toMove != null) {
        final p = match.toMove!;
        final asked = match.round.question != null;
        final search = KroneSearch(
          KroneView.of(match, p, sketched: true),
          random: random,
          deals: 4,
        );
        while (!search.isDone) {
          search.step();
        }
        // Nur mitten in einer Frage darf eine Verteilung nicht passen.
        if (!asked) expect(search.failed, 0);
        search.best.applyTo(match, p);
      }
      expect(match.lastFinishOrder, hasLength(players));
    });
  }

  test('es zählt nicht, wer die unbekannten Karten wirklich hat', () {
    final match = started(5, [1, 3, 9], 7);
    final medium = KroneMediumBot();
    var compared = 0;
    while (match.toMove != null) {
      final p = match.toMove!;
      final round = match.round;
      if (round.question == null) {
        KroneMove choose(KroneRound round) =>
            KroneHardBot(random: Random(3), deals: 5)
                .chooseMove(KroneView.ofRound(round, p, sketched: true));
        final other = round.sketch(p).draw(compared);
        expect(other.hand(p), round.hand(p));
        expect(_describe(choose(other)), _describe(choose(round)));
        compared++;
      }
      medium.chooseMove(KroneView.of(match, p)).applyTo(match, p);
    }
    expect(compared, greaterThan(20));
  });

  test('gesehene Karten bleiben, wo sie sind', () {
    final match = started(4, [1], 3);
    final bot = KroneMediumBot();
    while (match.round.events.whereType<KroneAlms>().length < 2) {
      final p = match.toMove!;
      bot.chooseMove(KroneView.of(match, p)).applyTo(match, p);
    }
    final gift = match.round.events.whereType<KroneAlms>().first;
    final kept = [
      for (final c in gift.cards!)
        if (match.round.hand(gift.to).contains(c)) c,
    ];
    expect(kept, isNotEmpty);
    for (var seed = 0; seed < 5; seed++) {
      final drawn = match.round.sketch(gift.from).draw(seed);
      expect(drawn.hand(gift.to), containsAll(kept));
      for (var p = 0; p < 4; p++) {
        expect(drawn.hand(p), hasLength(match.round.hand(p).length));
      }
    }
  });
}

String _describe(KroneMove move) => switch (move) {
      KronePlay() => '$move',
      KronePass() => 'passt',
      KroneGiveAlms(:final rank) => 'schenkt $rank',
      KroneAnswer(:final choices) => 'antwortet $choices',
    };
