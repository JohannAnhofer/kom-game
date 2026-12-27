import 'package:krone_core/krone_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

Card f(String name) => c(name, pack: 5);
final wingedShoes = f('♥B');
final magicMirror = f('♦B');
final strengthBelt = f('♣B');
final snakeDagger = f('♠B');
final cornucopia = f('♥D');
final worldKey = f('♦D');
final cursedRing = f('♣D');
final shackle = f('♠D');
final goldenScepter = f('♥K');
final lodestone = f('♦K');
final runeShield = f('♣K');
final banSeal = f('♠K');
final warBanner = kroneDeck[220 + 52];
final berserkerAxe = kroneDeck[220 + 53];
final twinBlade = kroneDeck[220 + 54];

/// Alle anderen passen, bis [player] wieder an der Reihe ist.
void _backTo(KroneRound r, int player) {
  while (r.toMove != player) {
    r.pass(r.toMove!);
  }
}

/// Platz 0 legt [item] vor sich und ist gleich wieder dran.
KroneRound _withItem(Card item, List<List<Card>> hands) {
  final r = newRound([
    [item, ...hands.first],
    ...hands.skip(1),
  ])
    ..lay(0, [item]);
  _backTo(r, 0);
  expect(r.laidBy(0), [item]);
  return r;
}

/// Wählt Karten nach ihrem Namen, egal aus welchem Pack.
void _name(KroneRound r, String names) => r.answer(r.toMove!, [
      for (final n in names.split(' '))
        r.question!.cards.indexWhere((c) => '$c' == n),
    ]);

void main() {
  final illegal = throwsA(isA<IllegalMoveException>());
  List<(Rank, int)> as(KroneSituation s, List<Card> cards) =>
      [for (final r in s.readings(cards)) (r.rank, r.size)];
  int roll(KroneRound r) => r.events.whereType<KroneCast>().last.roll;

  int winner(KroneRound r) => r.events.whereType<KroneTrickWon>().last.player;

  test('Flügelschuhe: Wer gelegt hat, holt sich den Stich', () {
    // Stechen könnte er nicht mehr: Auf der Hand ist nichts über der 2.
    final r = _withItem(wingedShoes, [
      cs('♠3 ♠9 ♠A'),
      cs('♠2 ♥5'),
      cs('♦5 ♦7'),
      cs('♦6 ♦10'),
    ])
      ..lay(0, [c('♠3')])
      ..lay(1, [c('♠2')]);
    final q = r.question!;
    expect((q.player, q.ability), (0, KroneAbility.wingedShoes));
    r.answer(0, [0]);
    expect(winner(r), 0);
    expect(r.laidBy(0), isEmpty);
    expect(r.hand(0), cs('♠9 ♠A'));
    // Er spielt den nächsten Stich an.
    expect((r.toMove, r.toBeat), (0, null));
  });

  test('Flügelschuhe: auch gegen die Wächterin', () {
    final r = _withItem(wingedShoes, [
      cs('♠3 ♠9'),
      [guard, c('♥5')],
      cs('♦5 ♦7'),
      cs('♦6 ♦10'),
    ])
      ..lay(0, [c('♠3')])
      ..lay(1, [guard]);
    expect(r.question!.ability, KroneAbility.wingedShoes);
    r.answer(0, [0]);
    expect(winner(r), 0);
  });

  test('Flügelschuhe: schon in dem Stich, in dem sie gelegt werden', () {
    final r = newRound([
      [wingedShoes, ...cs('♠3 ♠9')],
      cs('♠A ♥5'),
      cs('♦5 ♦7'),
      cs('♦6 ♦10'),
    ])
      ..lay(0, [wingedShoes])
      ..lay(1, [c('♠A')]);
    expect(r.question!.ability, KroneAbility.wingedShoes);
    r.answer(0, [0]);
    expect(winner(r), 0);
  });

  test('Flügelschuhe: nicht, wer in dem Stich nur gepasst hat', () {
    final r = _withItem(wingedShoes, [
      cs('♠3 ♠4 ♠A'),
      cs('♠5 ♥5 ♥6'),
      cs('♦5 ♦7'),
      cs('♦6 ♦10'),
    ])
      ..lay(0, [c('♠3')])
      ..lay(1, [c('♠5')])
      ..pass(2)
      ..pass(3)
      ..answer(0, []);
    expect(winner(r), 1);
    r.lay(1, [c('♥5')]);
    while (r.toBeat != null) {
      r.pass(r.toMove!);
    }
    expect(r.question, isNull);
    expect(winner(r), 1);
    expect(r.laidBy(0), [wingedShoes]);
  });

  test('Flügelschuhe: Der Wiedergänger gilt dann als nicht gestochen', () {
    final r = _withItem(wingedShoes, [
      [revenant, c('♠3')],
      cs('♠2 ♥5'),
      cs('♦5 ♦7'),
      cs('♦6 ♦10'),
    ])
      ..lay(0, [revenant])
      ..lay(1, [c('♠2')])
      ..answer(0, [0]);
    final q = r.question!;
    expect(q.ability, KroneAbility.revenant);
    expect(q.cards, containsAll([revenant, c('♠2')]));
  });

  test('Flügelschuhe: behalten geht auch', () {
    final r = _withItem(wingedShoes, [
      cs('♠3 ♠9 ♠A'),
      cs('♠5 ♥5'),
      cs('♦5 ♦7'),
      cs('♦6 ♦10'),
    ])
      ..lay(0, [c('♠3')])
      ..lay(1, [c('♠5')])
      ..pass(2)
      ..pass(3)
      ..answer(0, []);
    expect(r.toMove, 1);
    expect(r.laidBy(0), [wingedShoes]);
  });

  test('Zauberspiegel: zweimal eine Karte mehr, auch zugleich', () {
    final r = _withItem(magicMirror, [
      cs('♠9 ♥9 ♠A'),
      cs('♠5 ♥5'),
      cs('♦5 ♦7'),
      cs('♦6 ♦10'),
    ]);
    expect(
      as(r.situation(0), [c('♠9')]),
      [for (var n = 1; n < 4; n++) (Rank.nine, n)],
    );
    r.lay(0, [c('♠9')], size: 2);
    expect(r.events.whereType<KronePlayed>().last.size, 2);
    expect(r.uses, {magicMirror: 1});
    _backTo(r, 0);
    r.lay(0, cs('♥9'), size: 2);
    expect(r.laidBy(0), isEmpty);
  });

  test('Kraftgürtel: zweimal um eins höher, auch zugleich', () {
    final r = _withItem(strengthBelt, [
      cs('♠9 ♥9 ♠A'),
      cs('♠5 ♥5'),
      cs('♦5 ♦7'),
      cs('♦6 ♦10'),
    ]);
    expect(
      as(r.situation(0), [c('♠9')]),
      [(Rank.nine, 1), (Rank.ten, 1), (Rank.jack, 1)],
    );
    r.lay(0, [c('♠9')], rank: Rank.jack);
    expect(r.events.whereType<KronePlayed>().last.rank, Rank.jack);
    expect(r.laidBy(0), isEmpty);
  });

  test('Schlangendolch: sperrt den, den man sticht', () {
    final r = _withItem(snakeDagger, [
      cs('♠3 ♠9 ♠A'),
      cs('♠5 ♥5 ♥A'),
      cs('♦5 ♦7'),
      cs('♦6 ♦10'),
    ])
      ..lay(0, [c('♠3')])
      ..lay(1, [c('♠5')]);
    _backTo(r, 1);
    r.lay(1, [c('♥5')]);
    _backTo(r, 0);
    r.lay(0, [c('♠9')]);
    final q = r.question!;
    expect(q.to, 1);
    expect(q.options, [
      [1],
      [2],
    ]);
    r.answer(0, [1]);
    expect(r.laidBy(0), isEmpty);
    final jailed = r.events.whereType<KroneJailed>().single;
    expect((jailed.target, jailed.rounds), (1, 2));
  });

  test('Füllhorn: Geschenke ab Bube, die man annehmen kann', () {
    final r = newRound([
      [cornucopia, ...cs('♠3 ♥3')],
      [apprentice, ...cs('♠B ♥A ♥5')],
      cs('♦5 ♣5'),
      cs('♦2 ♣6'),
    ])
      ..lay(0, [cornucopia]);
    final rolls = r.events.whereType<KroneGiftsRolled>().single.rolls;
    expect(rolls.keys, [1, 2, 3]);
    if (r.question!.player == 1) r.answer(1, [0]);
    final q = r.question!;
    expect((q.player, q.ask), (0, KroneAsk.loot));
    // Negative und niedrige Karten sind nicht dabei.
    expect(q.cards, isNot(contains(apprentice)));
    expect(q.cards, contains(c('♦2')));
    r.choose([c('♦2')]);
    expect(r.hand(0), containsAll([c('♦2')]));
    expect(r.hand(1), hasLength(4));
  });

  test('Weltenschlüssel: eine Nebenrunde nach dem eigentlichen Stich', () {
    final r = newRound([
      [worldKey, huntress, ...cs('♠3 ♥3 ♠4')],
      [...cs('♠5 ♠A'), judge],
      cs('♦5 ♦7'),
      cs('♦6 ♦2 ♣2'),
    ])
      ..lay(0, [worldKey])
      ..lay(1, [c('♠A')]);
    _backTo(r, 0);
    expect(r.question!.ability, KroneAbility.worldKey);
    r.answer(0, [0]);
    expect(r.laidBy(0), isEmpty);
    // Platz 1 spielt an, wie immer, und alle können ihre Fähigkeiten nutzen.
    expect(r.toMove, 1);
    expect(r.situation(1).silenced, isFalse);
    r.lay(1, [c('♠5')]);
    r.lay(2, [c('♦7')]);
    r.pass(3);
    r.pass(0);
    // Platz 2 hat gewonnen, aber jetzt spielt Platz 0 noch einmal an.
    expect(r.events.last, isA<KroneFeat>());
    expect((r.toMove, r.toBeat), (0, null));
    r.lay(0, [c('♠3')]);
    // Nur er kann hier Fähigkeiten nutzen.
    expect(r.situation(1).abilityOf(judge), isNull);
    expect(r.situation(0).abilityOf(huntress), KroneAbility.huntress);
    r.lay(1, [judge]);
    expect(r.question, isNull);
    r.lay(3, [c('♦2')]);
    // Das zählt nicht: In der nächsten Runde beginnt Platz 2.
    expect((r.toMove, r.toBeat), (2, null));
    expect(r.situation(1).silenced, isFalse);
  });

  test('Weltenschlüssel: Eine Sperre aus der Nebenrunde dauert volle Runden',
      () {
    final r = newRound([
      [worldKey, jailer, ...cs('♠3 ♥3 ♠4')],
      cs('♠5 ♥5 ♠7 ♥7 ♠8 ♥8 ♠9 ♥9'),
      cs('♦5 ♣5'),
      cs('♦6 ♣6'),
    ])
      ..lay(0, [worldKey]);
    _backTo(r, 0);
    r.answer(0, [0]);
    playTrick(r, 0, c('♠3'));
    expect(r.toMove, 0);
    r
      ..lay(0, [jailer])
      ..choose([1]);
    final rounds = r.events.whereType<KroneJailed>().single.rounds;
    // Auch in der Nebenrunde selbst ist er schon gesperrt.
    expect(r.situation(1).dragonOnly, isTrue);
    expect(r.lockedFor(1), rounds);
  });

  test('Weltenschlüssel: Wer gesperrt wird, verliert die Nebenrunde', () {
    final r = newRound([
      [worldKey, ...cs('♠3 ♥3 ♠4')],
      [jailer, ...cs('♠5 ♥5 ♠A')],
      cs('♦5 ♣5'),
      cs('♦6 ♣6'),
    ])
      ..lay(0, [worldKey])
      ..lay(1, [c('♠A')]);
    _backTo(r, 0);
    r
      ..answer(0, [0])
      ..lay(1, [jailer])
      ..choose([0]);
    _backTo(r, 1);
    expect(r.events.whereType<KroneFeat>(), isEmpty);
    expect(r.events.whereType<KroneTrickWon>(), hasLength(2));
  });

  test('Unglücksring: erst Zeit, dann gleich lang gesperrt, dann von vorn', () {
    final r = newRound([
      cs('♠3 ♥3 ♦3 ♣3 ♠4 ♥4 ♦4 ♣4 ♠6 ♥6 ♦6 ♣6 ♠7 ♥7 ♦7 ♣7'),
      [cursedRing, ...cs('♠8 ♥8')],
      cs('♦8 ♣8 ♠9'),
      cs('♦9 ♣9 ♥9'),
    ]);
    expect(r.laidBy(1), [cursedRing]);
    final free = roll(r);
    for (var i = 0; i < free; i++) {
      expect(r.lockedFor(1), 0);
      expect(r.uses, {cursedRing: free - i});
      playTrick(r, 0, r.hand(0).first);
    }
    expect(r.uses, isEmpty);
    final jailed = r.events.whereType<KroneJailed>().single;
    expect((jailed.target, jailed.rounds), (1, free));
    for (var i = 0; i < free; i++) {
      expect(r.lockedFor(1), free - i);
      playTrick(r, 0, r.hand(0).first);
    }
    expect(r.lockedFor(1), 0);
    expect(r.events.whereType<KroneCast>(), hasLength(2));
  });

  test('Unglücksring: Ausgespielt schadet er nicht mehr', () {
    final r = newRound([
      cs('♠3 ♥3 ♦3 ♣3 ♠4 ♥4 ♦4 ♣4'),
      [cursedRing, ...cs('♠8 ♥8')],
      cs('♦8 ♣8 ♠9'),
      cs('♦9 ♣9 ♥9'),
    ])
      ..lay(0, [c('♠3')])
      ..lay(1, [cursedRing]);
    expect(r.laidBy(1), isEmpty);
    for (var i = 0; i < 6 && !r.isOver; i++) {
      final leader = r.toMove!;
      playTrick(r, leader, r.hand(leader).first);
    }
    expect(r.events.whereType<KroneJailed>(), isEmpty);
  });

  test('Unglücksring: lässt sich fordern und würfelt dann neu', () {
    final r = newRound([
      [collector, ...cs('♠3 ♥3 ♠4')],
      [cursedRing, ...cs('♠8 ♥8')],
      cs('♦8 ♣8 ♠9'),
      cs('♦9 ♣9 ♥9'),
    ])
      ..lay(0, [c('♠3')]);
    while (r.question == null) {
      r.pass(r.toMove!);
    }
    expect(r.question!.ability, KroneAbility.collector);
    r.choose([1]);
    expect(r.hand(0), contains(cursedRing));
    expect(r.hand(1), contains(collector));
    expect(r.laidBy(0), [cursedRing]);
    expect(r.laidBy(1), isEmpty);
    while (r.question != null) {
      r.answer(r.toMove!, []);
    }
    final casts = r.events.whereType<KroneCast>().toList();
    expect([for (final e in casts) e.player], [1, 0]);
    expect(r.uses, {cursedRing: casts.last.rounds});
  });

  test('Zauberfessel: nur noch mit dieser Karte, danach muss sie weg', () {
    final r = newRound([
      [shackle, ...cs('♠3 ♥3 ♦3 ♣3 ♠4 ♥4 ♦4 ♣4 ♠6')],
      [judge, ...cs('♠K ♠A ♥A')],
      cs('♦8 ♣8 ♠A'),
      cs('♦9 ♣9 ♣A'),
    ])
      ..lay(0, [shackle]);
    expect(r.question!.cards, [judge]);
    r.choose([judge]);
    final cast = r.events.whereType<KroneCast>().single;
    expect((cast.target, cast.card), (1, judge));
    final now = r.situation(1);
    expect(now.abilityOf(judge), isNull);
    expect(now.readings([c('♠A')]), isEmpty);
    expect(now.readings([judge]), isNotEmpty);
    for (var i = 0; i < cast.rounds; i++) {
      _backTo(r, 0);
      expect(r.situation(1).readings([c('♠A')]), isEmpty);
      r.lay(0, [r.hand(0).first]);
    }
    _backTo(r, 1);
    // Die Zeit ist um: Fähigkeit zurück, aber jetzt muss er.
    expect(r.situation(1).abilityOf(judge), KroneAbility.judge);
    expect(() => r.pass(1), illegal);
    expect(() => r.lay(1, [c('♠A')]), illegal);
    r
      ..lay(1, [judge])
      ..answer(1, []);
    expect(r.situation(1).readings([c('♠A')]), isNotEmpty);
  });

  test('Goldzepter: erhöht eine Karte, auf Wunsch mit ihresgleichen', () {
    final r = newRound([
      [goldenScepter, ...cs('♠3 ♥3 ♠8')],
      cs('♠5 ♥5'),
      cs('♦5 ♣5'),
      cs('♦6 ♣6'),
    ])
      ..lay(0, [goldenScepter])
      ..choose([c('♠3')]);
    final by = kroneOneAsFive(roll(r));
    final high = Rank.values[Rank.three.index + by];
    final now = KroneSituation(lifts: r.situation(0).lifts);
    expect(as(now, [c('♠3')]), [(high, 1)]);
    expect(as(now, [c('♥3')]), [(Rank.three, 1)]);
    expect(as(now, cs('♠3 ♥3')), [(high, 2)]);
    final same = c('♦${high.label}');
    expect(as(now, [c('♠3'), same]), [(high, 2)]);
    expect(now.readings([c('♥3'), same]), isEmpty);
  });

  test('Goldzepter: erhöht auch die Karte eines anderen', () {
    final r = newRound([
      [goldenScepter, ...cs('♠3 ♥3')],
      [judge, ...cs('♠5 ♥5 ♠3')],
      cs('♦5 ♣5 ♠5'),
      cs('♦6 ♣6'),
    ])
      ..lay(0, [goldenScepter]);
    final cards = r.question!.cards;
    // Die eigenen zuerst, gleiche Zahlen der anderen nur einmal.
    expect(cards.take(2), unorderedEquals(cs('♠3 ♥3')));
    expect(cards.skip(2).where((o) => kroneSameCard(o, c('♠5'))), hasLength(1));
    expect(cards.skip(2).where((o) => kroneSameCard(o, c('♠3'))), hasLength(1));
    r.choose([judge]);
    final cast = r.events.whereType<KroneCast>().single;
    expect((cast.target, cast.card), (1, judge));
    expect(r.situation(1).lifts, {judge: kroneOneAsFive(cast.roll)});
  });

  test('Magnetstein: Auch verbrauchte Karten kommen erneuert', () {
    final r = newRound([
      [lodestone, ...cs('♠3 ♥3')],
      [thief, ...cs('♠5')],
      [judge, ...cs('♦5 ♣5')],
      cs('♦6 ♣6'),
    ])
      ..lay(0, [c('♠3')])
      ..lay(1, [thief])
      ..lay(2, [judge])
      ..answer(2, [0]);
    // Die Diebin holt den genutzten Richter.
    while (r.question == null) {
      r.pass(r.toMove!);
    }
    r.choose([judge]);
    expect(r.spent, contains(judge));
    r.lay(2, [c('♦5')]);
    _backTo(r, 0);
    r.lay(0, [lodestone]);
    while (r.question?.single.isEmpty ?? false) {
      r.answer(0, []);
    }
    expect(r.question!.cards, [judge]);
    r.choose([judge]);
    expect(r.hand(0), contains(judge));
    expect(r.spent, isNot(contains(judge)));
  });

  test('Magnetstein: jeder zeigt eine Karte, zwei darf man nehmen', () {
    final r = newRound([
      [lodestone, ...cs('♠3 ♥3')],
      [judge, giant, goblin, ...cs('♠5')],
      [collector, ...cs('♦5')],
      cs('♦6 ♣6'),
    ])
      ..lay(0, [lodestone]);
    var q = r.question!;
    // Platz 1 sucht aus, der Kobold ist nicht dabei.
    expect((q.player, q.ask), (1, KroneAsk.gift));
    expect(q.cards, unorderedEquals([judge, giant]));
    r.choose([judge]);
    q = r.question!;
    expect(q.player, 0);
    expect(q.cards, [judge]);
    r.choose([judge]);
    // Eine andere hat er nur noch einmal.
    q = r.question!;
    expect((q.player, q.limit), (0, 2));
    expect(q.cards, [giant, collector]);
    expect(q.owners, [1, 2]);
    r.choose([giant, collector]);
    expect(r.hand(0), containsAll([giant, collector]));
    expect(r.hand(1), contains(judge));
  });

  test('Bannsiegel: Eine Höhe ist für die anderen verboten', () {
    final r = newRound([
      [banSeal, ...cs('♠A ♥3')],
      cs('♠A ♥5'),
      cs('♦A ♦2 ♣5'),
      cs('♦6 ♣A'),
    ])
      ..lay(0, [banSeal])
      ..answer(0, [Rank.ace.index]);
    final rounds = kroneOneAsFive(roll(r));
    final cast = r.events.whereType<KroneCast>().single;
    expect((cast.value, cast.rounds), (Rank.ace.index, rounds));
    expect(r.situation(2).isBanned(c('♦A')), isTrue);
    expect(r.situation(2).isBanned(c('♦2')), isFalse);
    expect(r.situation(0).isBanned(c('♠A')), isFalse);
    expect(
      r.statuses.firstWhere((s) => s.player == 2).amount,
      Rank.ace.index,
    );
  });

  test('Kriegsbanner: bis zu zwei mehr, danach eine weniger', () {
    for (var seed = 1; seed < 9; seed++) {
      final r = newRound([
        [warBanner, ...cs('♠3 ♥3 ♦3 ♣3 ♠4 ♥4 ♦4 ♣4 ♠7 ♥7')],
        cs('♠5 ♥5'),
        cs('♦5 ♣5'),
        cs('♦6 ♣6'),
      ], seed: seed)
        ..lay(0, [warBanner]);
      final rounds = roll(r);
      final tens = cs('♠10 ♥10 ♦10');
      KroneSituation now() {
        expect(r.toMove, 0);
        return r.situation(0);
      }

      for (var i = 0; i < rounds; i++) {
        expect(as(now(), [tens[0]]).map((e) => e.$2), [1, 2, 3]);
        r.lay(0, [r.hand(0).first], size: 1);
        _backTo(r, 0);
      }
      for (var i = 0; i < rounds ~/ 2; i++) {
        expect(as(now(), tens).map((e) => e.$2), [2]);
        expect(as(now(), [tens[0]]).map((e) => e.$2), [1]);
        r.lay(0, [r.hand(0).first]);
        _backTo(r, 0);
      }
      expect(as(now(), tens).map((e) => e.$2), [3]);
    }
  });

  test('Berserkeraxt: vier höher, danach halb so lange zwei niedriger', () {
    final r = newRound([
      [berserkerAxe, ...cs('♠3 ♥3 ♦3 ♣3 ♠4 ♥4 ♦4 ♣4 ♠7 ♥7')],
      cs('♠5 ♥5'),
      cs('♦5 ♣5'),
      cs('♦6 ♣6'),
    ])
      ..lay(0, [berserkerAxe]);
    final rounds = roll(r);
    for (var i = 0; i < rounds; i++) {
      expect(r.situation(0).shift, 4);
      r.lay(0, [r.hand(0).first]);
      _backTo(r, 0);
    }
    for (var i = 0; i < rounds ~/ 2; i++) {
      expect(r.situation(0).shift, -2);
      r.lay(0, [r.hand(0).first]);
      _backTo(r, 0);
    }
    expect(r.situation(0).shift, 0);
  });

  test('Doppelklinge: Karten der anderen gehen, dann eine eigene', () {
    final r = newRound([
      [twinBlade, ...cs('♠3 ♠9 ♠K')],
      cs('♠5 ♥5'),
      cs('♦2 ♠2 ♣5'),
      cs('♦6 ♣A ♣7'),
    ])
      ..lay(0, [twinBlade]);
    expect(r.question!.limit, 3);
    _name(r, '♦2 ♠2 ♣A');
    expect(r.hand(2), cs('♣5'));
    expect(r.hand(3), hasLength(2));
    // Wer am meisten verloren hat, nennt zuerst eine Karte.
    expect(r.question!.player, 2);
    _name(r, '♠5');
    expect(r.question!.player, 3);
    _name(r, '♠9');
    expect(r.hand(0), unorderedEquals(cs('♠3 ♠K')));
    expect(
      r.events.whereType<KroneClaimed>().map((e) => e.hit),
      [false, true],
    );
  });

  test('Doppelklinge: sonst die höchste', () {
    final r = newRound([
      [twinBlade, ...cs('♠3 ♠9 ♠K')],
      cs('♠5 ♥5'),
      cs('♦2 ♠2 ♣5'),
      cs('♦6 ♣A ♣7'),
    ])
      ..lay(0, [twinBlade]);
    _name(r, '♦2');
    r.answer(2, []);
    expect(r.hand(0), unorderedEquals(cs('♠3 ♠9')));
  });

  group('Runenschild', () {
    KroneRound start(Card card) => newRound([
          [card, ...cs('♠3 ♥3')],
          [runeShield, ...cs('♠5 ♥5')],
          cs('♦5 ♣5'),
          cs('♦6 ♣6'),
        ])
          ..lay(0, [card]);

    test('verhindert eine Fähigkeit und ist dann fort', () {
      final r = start(jailer)..choose([1]);
      final said = r.events.whereType<KroneAnnounced>().single;
      expect((said.ability, said.target), (KroneAbility.jailer, 1));
      final q = r.question!;
      expect((q.player, q.ability), (1, KroneAbility.runeShield));
      expect((q.cause, q.to), (KroneAbility.jailer, 0));
      expect(q.players, [1]);
      r.answer(1, [0]);
      expect(r.lockedFor(1), 0);
      expect(r.hand(1), cs('♠5 ♥5'));
      expect(r.spent, containsAll([jailer, runeShield]));
      expect(
        r.events.whereType<KroneFeat>().single.other,
        KroneAbility.jailer,
      );
    });

    test('ungenutzt wirkt die Fähigkeit, und das Ablehnen verrät niemanden',
        () {
      final r = start(jailer)..choose([1]);
      r.answer(1, []);
      expect(r.events.whereType<KroneDeclined>().single.player, 0);
      expect(r.events.whereType<KroneJailed>().single.target, 1);
      expect(r.hand(1), contains(runeShield));
    });

    test('hilft nicht gegen die eigenen Karten und nicht beim Legen', () {
      final r = newRound([
        [banSeal, runeShield, guard, ...cs('♠3 ♥3')],
        cs('♠5 ♥5'),
        cs('♦5 ♣5'),
        cs('♦6 ♣6'),
      ])
        ..lay(0, [banSeal])
        ..answer(0, [0]);
      expect(r.question, isNull);
      expect(r.events.whereType<KroneAnnounced>(), hasLength(1));
      _backTo(r, 0);
      r.lay(0, [guard]);
      expect(r.events.whereType<KroneAnnounced>(), hasLength(1));
    });

    test('rettet vor der eigenen Glücksspielerin', () {
      final gambler = c('♣D', pack: 4);
      final r = newRound([
        [gambler, runeShield, ...cs('♠3 ♥3')],
        cs('♠5 ♥5'),
        cs('♦5 ♣5'),
        cs('♦6 ♣6'),
      ])
        ..lay(0, [gambler])
        ..answer(0, [0]);
      expect(r.events.whereType<KroneCast>(), isEmpty);
    });

    test('ein verhinderter Zöllner bleibt auf der Hand', () {
      final r = newRound([
        [collector, ...cs('♠A ♥3')],
        [runeShield, ...cs('♠5 ♥5')],
        cs('♦5 ♣5'),
        cs('♦6 ♣6'),
      ]);
      playTrick(r, 0, c('♠A'));
      expect(r.question!.ability, KroneAbility.collector);
      r
        ..choose([1])
        ..answer(1, [0]);
      expect(r.hand(0), contains(collector));
      expect(r.spent, contains(collector));
      expect(r.hand(1), cs('♠5 ♥5'));
    });
  });

  test('jedes Ereignis übersteht die Reise durchs Netz', () {
    final events = <KroneEvent>[
      const KroneCast(1, KroneAbility.gambler, 3, rounds: 1),
      KroneCast(
        1,
        KroneAbility.shackle,
        2,
        rounds: 2,
        target: 2,
        card: judge,
      ),
      const KroneCast(1, KroneAbility.coiner, 2, rounds: 4, value: 1),
      const KroneGiftsRolled(1, {0: 3, 2: 1}),
      const KroneFeat(1, KroneAbility.trapper),
      KroneFeat(1, KroneAbility.shellGamer, cards: [judge, giant]),
      const KroneFeat(
        1,
        KroneAbility.runeShield,
        target: 2,
        other: KroneAbility.jailer,
      ),
      const KroneAnnounced(1, KroneAbility.jailer),
      const KroneAnnounced(1, KroneAbility.jailer, 2),
      KroneItemUsed(1, magicMirror, 1),
      KroneClaimed(1, 2, judge, hit: false, ability: KroneAbility.twinBlade),
    ];
    for (final e in events) {
      expect(KroneEvent.fromJson(e.toJson()).toJson(), e.toJson());
      expect(e.seenBy(1, 4).seenBy(3, 4).toJson(), e.toJson());
    }
  });

  test('Drache: Fallen, Tausch und Zepter aus diesem Stich enden', () {
    final r = newRound([
      [goldenScepter, ...cs('♠3 ♥3')],
      [dragon, ...cs('♠5 ♥5')],
      cs('♦5 ♣5'),
      cs('♦6 ♣6'),
    ])
      ..lay(0, [goldenScepter])
      ..choose([c('♠3')]);
    expect(r.situation(0).lifts, hasLength(1));
    r.lay(1, [dragon]);
    expect(r.situation(0).lifts, isEmpty);
  });
}

final apprentice = c('♥D', pack: 3);
