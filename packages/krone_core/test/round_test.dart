import 'dart:math';

import 'package:krone_core/krone_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// Eine Runde mit den Händen [hands]. Platz [starter] legt zuerst die
/// Startkarte ab und spielt an.
KroneRound _round(
  List<String> hands, {
  int starter = 0,
  List<int>? lastFinishOrder,
}) =>
    KroneRound(
      hands: [
        for (final (i, h) in hands.indexed)
          [...cs(h), if (i == starter) c('♠D', pack: 2)],
      ],
      lastFinishOrder: lastFinishOrder,
      random: Random(1),
    );

void main() {
  final illegal = throwsA(isA<IllegalMoveException>());

  test('gleich viele Karten einer höheren Höhe stechen, jeder einmal', () {
    final r = _round(['♠3 ♥3 ♠4', '♠5 ♥5 ♠6', '♠7 ♥8 ♠9', '♠K ♥K ♠A']);
    expect(r.events.single, isA<KroneStartCard>());
    expect(r.toMove, 0);
    expect(() => r.pass(0), illegal);
    expect(() => r.lay(0, cs('♠3 ♠4')), illegal);
    expect(() => r.lay(1, cs('♠5')), illegal);
    r.lay(0, cs('♠3 ♥3'));
    expect(() => r.lay(1, cs('♠6')), illegal);
    r.lay(1, cs('♠5 ♥5'));
    // Platz 2 hat kein Paar und passt von selbst.
    expect(r.hasActed(2), isTrue);
    expect(r.toMove, 3);
    r.lay(3, cs('♠K ♥K'));
    // Jeder war einmal dran, auch wer noch stechen könnte.
    expect(r.events.last, isA<KroneTrickWon>());
    expect(r.toMove, 3);
    expect(r.toBeat, isNull);
  });

  test('Joker beenden den Stich nicht, aber niemand sticht sie', () {
    final r = _round(['Joker ♠4', '♠5 ♠6', '♠7 ♥8', '♠2 ♥K']);
    r.lay(0, [r.hand(0).last]);
    expect(
      r.events.whereType<KronePassed>().map((e) => (e.player, e.automatic)),
      [(1, true), (2, true), (3, true)],
    );
    expect(r.toMove, 0);
    expect(r.hand(0), cs('♠4'));
  });

  test('wer fertig ist und gewinnt, gibt das Ausspielen nach links', () {
    final r = _round(['♠3 ♥3', '♠A', '♠7 ♥8', '♠9 ♥9']);
    r.lay(0, cs('♠3'));
    r.lay(1, cs('♠A'));
    expect(r.finishOrder, [1]);
    expect(r.toMove, 2);
    r.lay(2, cs('♠7'));
    r.lay(3, cs('♠9'));
    expect(r.toMove, 3);
    r.lay(3, cs('♥9'));
    expect(r.finishOrder, [1, 3]);
    // Niemand kann stechen, links von Platz 3 geht es weiter.
    expect(r.toMove, 0);
    r.lay(0, cs('♥3'));
    expect(r.finishOrder, [1, 3, 0, 2]);
    expect(r.isOver, isTrue);
    expect(r.toMove, isNull);
  });

  test('ohne Startkarte beginnt der höchste Wurf, bei Gleichstand noch einmal',
      () {
    var ties = 0;
    for (var seed = 0; seed < 300; seed++) {
      final r = KroneRound(
        hands: [for (final h in 'Joker ♠4 ♠5 ♠6'.split(' ')) cs(h)],
        lastFinishOrder: null,
        random: Random(seed),
      );
      final rolls = r.events.cast<KroneRolled>();
      expect(rolls.first.rolls.keys, [0, 1, 2, 3]);
      for (final (i, roll) in rolls.indexed) {
        expect(roll.rolls.values, everyElement(inInclusiveRange(1, 20)));
        if (i > 0) expect(roll.rolls.keys, rolls[i - 1].best);
      }
      expect(rolls.last.best, [r.toMove]);
      if (rolls.length > 1) ties++;
    }
    expect(ties, greaterThan(10));
  });

  test('Tribut und Almosen, danach beginnt die Startkarte', () {
    // Platz 2 war König, 0 Prinz, 3 Hofnarr, 1 Verstoßener.
    final r = _round(
      ['♠4 ♥5 ♦5', '♠2 ♥A ♠3', '♦4 ♥6 ♦6 ♣6', '♠K ♥7'],
      starter: 3,
      lastFinishOrder: [2, 0, 3, 1],
    );
    final [first as KroneTribute, second as KroneTribute] = r.events;
    expect((first.from, first.to), (1, 2));
    expect(first.cards, unorderedEquals(cs('♠2 ♥A')));
    expect((second.from, second.to), (3, 0));
    expect(second.cards, cs('♠K'));

    expect(r.awaitsAlms, isTrue);
    expect(r.toMove, 2);
    expect(() => r.lay(2, cs('♦4')), illegal);
    expect(() => r.giveAlms(0, Rank.five), illegal);
    expect(() => r.giveAlms(2, Rank.king), illegal);
    r.giveAlms(2, Rank.six);
    expect(r.hand(2), unorderedEquals(cs('♦4 ♠2 ♥A')));
    expect(r.hand(1), unorderedEquals(cs('♠3 ♥6 ♦6 ♣6')));
    expect(r.toMove, 0);
    r.giveAlms(0, Rank.five);
    expect(r.hand(3), unorderedEquals(cs('♥7 ♥5 ♦5')));
    expect(r.awaitsAlms, isFalse);
    expect(r.toMove, 3);
    expect(() => r.giveAlms(3, Rank.five), illegal);
  });

  test('Tribut: Unter gleich hohen Karten wählt, wer ihn zahlt', () {
    final r = _round(
      ['♠4 ♥5 ♦5', '♠2 ♥A ♠A ♦A ♠3', '♦4 ♥6 ♦6', '♠K ♥K ♥7'],
      starter: 3,
      lastFinishOrder: [2, 0, 3, 1],
    );
    // Die 2 geht auf jeden Fall weg, zur Wahl steht nur ein Ass.
    expect(r.events, isEmpty);
    expect(r.awaitsAlms, isFalse);
    expect(r.toMove, 1);
    final question = r.question!;
    expect(question.ability, isNull);
    expect((question.to, question.count), (2, 1));
    expect(question.cards, unorderedEquals(cs('♥A ♠A ♦A')));
    final seen = KroneQuestion.fromJson(question.toJson());
    expect(seen.toJson(), question.toJson());
    expect(() => r.answer(1, []), illegal);
    expect(() => r.lay(1, cs('♠3')), illegal);
    r.choose(cs('♦A'));
    expect(r.hand(1), unorderedEquals(cs('♥A ♠A ♠3')));
    expect(r.hand(2), containsAll(cs('♠2 ♦A')));
    // Dann der Hofnarr, erst danach die Almosen.
    expect(r.toMove, 3);
    r.choose(cs('♥K'));
    expect(r.hand(0), contains(c('♥K')));
    expect(r.awaitsAlms, isTrue);
    expect(r.toMove, 2);
  });

  test('Tribut: Ohne echte Wahl wird nicht gefragt', () {
    final r = KroneRound(
      hands: [
        cs('♠4 ♥5'),
        [c('♠A'), c('♠A', pack: 4), c('♠A', pack: 5), c('♠3')],
        cs('♦4 ♥6'),
        cs('♠K ♥7'),
      ],
      lastFinishOrder: [2, 0, 3, 1],
      random: Random(1),
    );
    expect(r.question, isNull);
    expect(r.hand(1), hasLength(2));
    expect(r.awaitsAlms, isTrue);
  });

  test('auch die Startkarte kann verschenkt werden', () {
    final r = _round(
      ['♠4 ♥5', '♠2 ♥A ♠3', '♥4 ♥D', '♠K ♥7'],
      starter: 2,
      lastFinishOrder: [2, 0, 3, 1],
    );
    r
      ..giveAlms(2, Rank.queen)
      ..giveAlms(0, Rank.four);
    expect((r.events.last as KroneStartCard).player, 1);
    expect(r.toMove, 1);
    expect(r.hand(1), unorderedEquals(cs('♠3 ♥D')));
  });

  test('fremde Geschenke bleiben verdeckt', () {
    final gift = KroneTribute(3, 1, 1, cs('♠K'));
    final forKing = gift.seenBy(1, 4);
    expect((forKing.from, forKing.to), (2, 0));
    expect(forKing.cards, cs('♠K'));
    final forOther = KroneEvent.fromJson(gift.seenBy(0, 4).toJson());
    expect((forOther as KroneTribute).cards, isNull);
    expect(forOther.count, 1);
  });
}
