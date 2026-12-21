import 'package:praesident_core/praesident_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  test('ein Päckchen hat 55 Karten mit 3 Jokern', () {
    final pack = buildPacks(1);
    expect(pack, hasLength(55));
    expect(pack.where((c) => c.isJoker), hasLength(3));
    expect(pack.where((c) => c.rank == Rank.ace), hasLength(4));
  });

  test('zwei Päckchen haben 110 Karten mit eindeutigen Ids', () {
    final packs = buildPacks(2);
    expect(packs, hasLength(110));
    expect(packs.map((c) => c.id).toSet(), hasLength(110));
  });

  test('Rangfolge: 3 niedrigste, 2 zweithöchste, Joker höchste Karte', () {
    expect(Rank.values.first, Rank.three);
    expect(Rank.two > Rank.ace, isTrue);
    expect(Rank.joker > Rank.two, isTrue);
  });

  test('bestCards nimmt Joker vor Zweiern', () {
    final hand = [
      ...cards([Rank.four, Rank.two, Rank.ace]),
      ...n(Rank.joker, 1)
    ];
    expect(bestCards(hand, 2).map((c) => c.rank), [Rank.joker, Rank.two]);
  });

  group('Kombinationen', () {
    const plain = RuleSettings();
    const wild = RuleSettings(jokersAreWild: true);

    test('gleicher Rang ist gültig, gemischt nicht', () {
      expect(Combination.tryCreate(n(Rank.nine, 3), plain)?.rank, Rank.nine);
      expect(
          Combination.tryCreate(cards([Rank.nine, Rank.ten]), plain), isNull);
    });

    test('Joker als Platzhalter nur mit Option', () {
      final combo = [...n(Rank.nine, 2), ...n(Rank.joker, 1)];
      expect(Combination.tryCreate(combo, plain), isNull);
      expect(Combination.tryCreate(combo, wild)?.rank, Rank.nine);
    });

    test('reine Joker-Kombination hat Rang Joker', () {
      expect(Combination.tryCreate(n(Rank.joker, 2), plain)?.rank, Rank.joker);
    });

    test('schlagen nur mit gleicher Anzahl und höherem Rang', () {
      final pairFives = Combination.tryCreate(n(Rank.five, 2), plain)!;
      final pairSixes = Combination.tryCreate(n(Rank.six, 2), plain)!;
      final threeSixes = Combination.tryCreate(n(Rank.six, 3), plain)!;
      final pairFivesAgain = Combination.tryCreate(n(Rank.five, 2), plain)!;
      expect(pairSixes.beats(pairFives), isTrue);
      expect(threeSixes.beats(pairFives), isFalse);
      expect(pairFivesAgain.beats(pairFives), isFalse);
    });

    test('zwei Joker schlagen zwei Zweier', () {
      final twos = Combination.tryCreate(n(Rank.two, 2), plain)!;
      final jokers = Combination.tryCreate(n(Rank.joker, 2), plain)!;
      expect(jokers.beats(twos), isTrue);
    });
  });

  group('legalCombinations', () {
    test('beim Anspielen jede Gruppengröße', () {
      final hand = [...n(Rank.four, 2), ...n(Rank.king, 1)];
      final plays = legalCombinations(hand, null, const RuleSettings());
      expect(plays.map((c) => '${c.size}${c.rank.label}').toSet(),
          {'14', '24', '1K'});
    });

    test('beim Bedienen nur gleiche Anzahl und höher', () {
      final hand = [
        ...n(Rank.four, 2),
        ...n(Rank.king, 3),
        ...n(Rank.joker, 1)
      ];
      final current =
          Combination.tryCreate(n(Rank.ten, 2), const RuleSettings())!;
      final plays = legalCombinations(hand, current, const RuleSettings());
      expect(plays.map((c) => c.rank).toSet(), {Rank.king});
      expect(plays.every((c) => c.size == 2), isTrue);
    });

    test('mit Platzhalter-Jokern werden Gruppen aufgefüllt', () {
      const wild = RuleSettings(jokersAreWild: true);
      final hand = [...n(Rank.queen, 1), ...n(Rank.joker, 1)];
      final current = Combination.tryCreate(n(Rank.ten, 2), wild)!;
      final plays = legalCombinations(hand, current, wild);
      expect(plays, hasLength(1));
      expect(plays.single.rank, Rank.queen);
      expect(plays.single.jokerCount, 1);
    });
  });
}
