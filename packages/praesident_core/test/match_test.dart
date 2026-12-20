import 'dart:math';

import 'package:praesident_core/praesident_core.dart';
import 'package:test/test.dart';

void main() {
  test('Titel je Spielerzahl', () {
    expect(
        titlesForPlayerCount(3), [Title.president, Title.citizen, Title.scum]);
    expect(titlesForPlayerCount(4), [
      Title.president,
      Title.vicePresident,
      Title.viceScum,
      Title.scum,
    ]);
    expect(
        titlesForPlayerCount(6).where((t) => t == Title.citizen), hasLength(2));
  });

  test('erste Runde: links vom Geber beginnt und bekommt Extrakarten', () {
    final match = Match(playerCount: 4, firstDealer: 2, random: Random(1));
    match.startNextRound();
    expect(match.phase, MatchPhase.playing);
    expect(match.round!.toMove, 3);
    // 110 Karten auf 4 Spieler: Sitz 3 und 0 bekommen 28, Sitz 1 und 2 27.
    expect(
        [for (var p = 0; p < 4; p++) match.hand(p).length], [28, 27, 27, 28]);
  });

  test('Kartentausch ab Runde 2: beste Karten zum Präsidenten', () {
    final random = Random(7);
    final match = Match(playerCount: 4, random: random);
    final bots = List<Bot>.generate(4, (_) => MediumBot());
    // Runde 1 spielen.
    match.startNextRound();
    while (!match.round!.isOver) {
      bots[match.round!.toMove].playTurn(match.round!);
    }
    match.checkRoundEnd();
    final order = match.lastFinishOrder!;
    final president = order.first;
    final scum = order.last;

    match.startNextRound();
    expect(match.phase, MatchPhase.exchange);
    final big = match.exchanges.firstWhere((e) => e.to == president);
    expect(big.from, scum);
    expect(big.count, 2);
    // Der Arschloch-Spieler hat nach dem Abgeben keine stärkere Karte
    // mehr als die abgegebenen.
    final weakestGiven = big.forcedCards.map((c) => c.rank.index).reduce(min);
    expect(match.hand(scum).every((c) => c.rank.index <= weakestGiven), isTrue);
    // Präsident bekommt beim Austeilen die Extrakarten (110 / 4).
    expect(match.hand(president).length, 28 + 2);

    for (final ex in match.pendingReturns) {
      match.returnCards(
          ex.to, bots[ex.to].chooseReturnCards(match.hand(ex.to), ex.count));
    }
    expect(match.phase, MatchPhase.playing);
    expect(match.round!.toMove, president);
    expect(match.hand(president).length, 28);
    expect(match.hand(scum).length, 27);
  });

  test('ganze Partie mit Bots: Kartenzahl bleibt erhalten, Punkte stimmen', () {
    for (var seed = 0; seed < 30; seed++) {
      final random = Random(seed);
      final players = 3 + seed % 6;
      final settings = RuleSettings(
        packs: RuleSettings.suggestedPacks(players),
        jokersAreWild: seed.isEven,
        passIsFinal: seed % 3 != 0,
      );
      final match =
          Match(playerCount: players, settings: settings, random: random);
      final bots = <Bot>[
        for (var p = 0; p < players; p++)
          p.isEven ? MediumBot() : EasyBot(random: random),
      ];
      playBotMatch(match, bots);
      expect(match.phase, MatchPhase.matchOver);
      expect(match.roundNumber, settings.rounds);
      final round = match.round!;
      // Der Letzte behält seine Restkarten; alles andere wurde gelegt.
      final last = round.finishOrder.last;
      expect(round.playedCards.length + round.handSize(last),
          settings.packs * cardsPerPack);
      final pointsPerRound =
          titlesForPlayerCount(players).fold<int>(0, (s, t) => s + t.points);
      expect(match.scores.reduce((a, b) => a + b),
          pointsPerRound * settings.rounds);
    }
  });
}
