import 'package:praesident_core/praesident_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  const manual = RuleSettings(autoPassWhenUnable: false);

  test('Stich: wer zuletzt gelegt hat, spielt neu an', () {
    final hands = [
      cards([Rank.three, Rank.nine]),
      cards([Rank.five, Rank.four]),
      cards([Rank.seven, Rank.six]),
    ];
    final r = RoundState(hands: hands, leader: 0, settings: manual);
    r.play(0, [hands[0][0]]); // 3
    r.play(1, [hands[1][0]]); // 5
    r.play(2, [hands[2][0]]); // 7
    r.pass(0);
    r.pass(1);
    expect(r.currentCombination, isNull);
    expect(r.toMove, 2);
    expect(r.events.whereType<TrickWonEvent>().single.player, 2);
  });

  test('Passen ist endgültig: wer gepasst hat, wird übersprungen', () {
    final hands = [
      cards([Rank.three, Rank.ace, Rank.four]),
      cards([Rank.five, Rank.king, Rank.four]),
      cards([Rank.six, Rank.queen, Rank.four]),
    ];
    final r = RoundState(hands: hands, leader: 0, settings: manual);
    r.play(0, [hands[0][0]]); // 3
    r.pass(1);
    r.play(2, [hands[2][0]]); // 6
    // Spieler 1 hat gepasst und kommt nicht mehr dran.
    expect(r.toMove, 0);
    r.play(0, [hands[0][1]]); // A
    expect(r.hasPassed(1), isTrue);
    expect(r.toMove, 2);
    r.pass(2);
    expect(r.currentCombination, isNull);
    expect(r.toMove, 0);
  });

  test('Option Wieder-Einsteigen: gepasster Spieler darf später legen', () {
    const reentry = RuleSettings(passIsFinal: false, autoPassWhenUnable: false);
    final hands = [
      cards([Rank.three, Rank.ace, Rank.four]),
      cards([Rank.five, Rank.two, Rank.four]),
      cards([Rank.six, Rank.queen, Rank.four]),
    ];
    final r = RoundState(hands: hands, leader: 0, settings: reentry);
    r.play(0, [hands[0][0]]); // 3
    r.pass(1);
    r.play(2, [hands[2][0]]); // 6
    r.play(0, [hands[0][1]]); // A
    expect(r.toMove, 1);
    r.play(1, [hands[1][1]]); // 2
    expect(r.lastPlayer, 1);
  });

  test('beim Anspielen kann nicht gepasst werden', () {
    final hands = [
      cards([Rank.three]),
      cards([Rank.four])
    ];
    final r = RoundState(hands: hands, leader: 0, settings: manual);
    expect(() => r.pass(0), throwsA(isA<IllegalMoveException>()));
  });

  test('unerlaubte Züge werden abgelehnt', () {
    final hands = [
      cards([Rank.nine, Rank.three]),
      cards([Rank.eight, Rank.ten]),
    ];
    final r = RoundState(hands: hands, leader: 0, settings: manual);
    expect(
        () => r.play(1, [hands[1][0]]), throwsA(isA<IllegalMoveException>()));
    r.play(0, [hands[0][0]]); // 9
    expect(
        () => r.play(1, [hands[1][0]]), throwsA(isA<IllegalMoveException>()));
    expect(
        () => r.play(1, [hands[0][1]]), throwsA(isA<IllegalMoveException>()));
  });

  test('automatisches Passen ohne erlaubten Zug', () {
    final hands = [
      cards([Rank.two, Rank.three]),
      cards([Rank.four, Rank.five]),
      cards([Rank.six, Rank.seven]),
    ];
    final r =
        RoundState(hands: hands, leader: 0, settings: const RuleSettings());
    r.play(0, [hands[0][0]]); // 2: niemand kann schlagen
    expect(r.currentCombination, isNull);
    expect(r.toMove, 0);
    expect(r.events.whereType<PassedEvent>().every((e) => e.automatic), isTrue);
  });

  test('Platzierung und Rundenende', () {
    final hands = [
      cards([Rank.ace]),
      cards([Rank.three, Rank.four]),
      cards([Rank.five, Rank.six]),
    ];
    final r = RoundState(hands: hands, leader: 0, settings: manual);
    r.play(0, [hands[0][0]]); // Spieler 0 fertig
    expect(r.finishOrder, [0]);
    r.pass(1);
    r.pass(2);
    // Stichgewinner ist fertig: linker Nachbar spielt an.
    expect(r.toMove, 1);
    r.play(1, [hands[1][0]]); // 3
    r.play(2, [hands[2][0]]); // 5
    r.pass(1);
    r.play(2, [hands[2][1]]); // 6, Spieler 2 fertig
    expect(r.isOver, isTrue);
    expect(r.finishOrder, [0, 2, 1]);
  });
}
