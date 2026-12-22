import 'package:praesident_core/praesident_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  RoundState start(List<List<Rank>> hands, RuleSettings settings) => RoundState(
        hands: [for (final h in hands) cards(h)],
        leader: 0,
        settings: settings,
      );

  void play(RoundState round, int player, Rank rank, [int count = 1]) =>
      round.play(
        player,
        round.hand(player).where((c) => c.rank == rank).take(count).toList(),
      );

  group('Joker beendet den Stich sofort', () {
    // Ohne automatisches Passen müssten die anderen sonst noch reagieren.
    const settings = RuleSettings(autoPassWhenUnable: false);

    test('wer ihn legt, spielt neu an', () {
      final round = start([
        [Rank.three, Rank.four],
        [Rank.joker, Rank.five],
        [Rank.six, Rank.seven],
      ], settings);
      play(round, 0, Rank.three);
      play(round, 1, Rank.joker);
      expect(round.currentCombination, isNull);
      expect(round.toMove, 1);
      expect(round.events.last, isA<TrickWonEvent>());
    });

    test('auch beim Anspielen mit mehreren Jokern', () {
      final round = start([
        [Rank.joker, Rank.joker, Rank.four],
        [Rank.five],
        [Rank.six],
      ], settings);
      play(round, 0, Rank.joker, 2);
      expect(round.currentCombination, isNull);
      expect(round.toMove, 0);
    });

    test('ist er die letzte Karte, spielt der linke Nachbar an', () {
      final round = start([
        [Rank.three, Rank.four],
        [Rank.joker],
        [Rank.six, Rank.seven],
      ], settings);
      play(round, 0, Rank.three);
      play(round, 1, Rank.joker);
      expect(round.finishOrder, [1]);
      expect(round.currentCombination, isNull);
      expect(round.toMove, 2);
    });

    test('als Platzhalter läuft der Stich weiter', () {
      final round = start(
        [
          [Rank.nine, Rank.joker, Rank.four],
          [Rank.ten, Rank.ten, Rank.five],
          [Rank.six, Rank.seven],
        ],
        settings.copyWith(jokersAreWild: true),
      );
      round.play(
        0,
        round.hand(0).where((c) => c.rank != Rank.four).toList(),
      );
      expect(round.currentCombination!.rank, Rank.nine);
      expect(round.toMove, 1);
    });
  });

  group('Jeder nur einmal', () {
    const settings =
        RuleSettings(oneTurnPerTrick: true, autoPassWhenUnable: false);
    const hands = [
      [Rank.three, Rank.ace],
      [Rank.five, Rank.king],
      [Rank.six, Rank.two],
    ];

    test('nach einem Umlauf gewinnt, wer zuletzt gelegt hat', () {
      final round = start(hands, settings);
      play(round, 0, Rank.three);
      play(round, 1, Rank.five);
      expect(round.currentCombination, isNotNull);
      round.pass(2);
      expect(round.currentCombination, isNull);
      expect(round.toMove, 1);
      // Im nächsten Stich zählt der Umlauf von vorn.
      play(round, 1, Rank.king);
      expect(round.toMove, 2);
    });

    test('ohne die Option darf der Anspieler noch einmal', () {
      final round = start(hands, settings.copyWith(oneTurnPerTrick: false));
      play(round, 0, Rank.three);
      play(round, 1, Rank.five);
      round.pass(2);
      expect(round.currentCombination, isNotNull);
      expect(round.toMove, 0);
    });

    test('wer dabei fertig wird, muss nicht mehr reagieren', () {
      final round = start([
        [Rank.three],
        [Rank.five, Rank.king],
        [Rank.six, Rank.two],
      ], settings);
      play(round, 0, Rank.three);
      round.pass(1);
      play(round, 2, Rank.six);
      expect(round.currentCombination, isNull);
      expect(round.toMove, 2);
    });
  });
}
