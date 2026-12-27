import 'package:krone_core/krone_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

Card g(String name) => c(name, pack: 4);
final spy = g('♥D');
final gangBoss = g('♦D');
final gambler = g('♣D');
final trapper = g('♠D');
final shellGamer = g('♥K');
final impostor = g('♦K');
final coiner = g('♣K');
final fence = g('♠K');
final traitor = kroneDeck[165 + 52];
final graveRobber = kroneDeck[165 + 53];
final stringPuller = kroneDeck[165 + 54];
final apprentice = c('♥D', pack: 3);
final poltergeist = c('♦K', pack: 3);

/// Alle anderen passen, bis [player] wieder an der Reihe ist.
void _backTo(KroneRound r, int player) {
  while (r.toMove != player) {
    r.pass(r.toMove!);
  }
}

void main() {
  final illegal = throwsA(isA<IllegalMoveException>());
  List<(Rank, int)> as(KroneSituation s, List<Card> cards) =>
      [for (final r in s.readings(cards)) (r.rank, r.size)];

  test('Halunken wirken zu zweit, auch mit Skeletten', () {
    final lead = KroneSituation();
    final [one, two] = [g('♠B'), g('♥B')];
    final skeleton = c('♠B', pack: 3);
    expect(as(lead, [one]), [(Rank.jack, 1), (Rank.jack, 2)]);
    expect(as(lead, [one, two]), [(Rank.queen, 2), (Rank.jack, 3)]);
    // Von jeder Sorte darf einer doppelt zählen.
    expect(
      as(lead, [one, skeleton]).toSet(),
      {(Rank.queen, 2), (Rank.jack, 3), (Rank.jack, 4)},
    );
  });

  test('Bandenchefin: je zwei Damen erhöhen um eins', () {
    final lead = KroneSituation();
    expect(as(lead, [gangBoss]), [(Rank.queen, 1)]);
    expect(as(lead, [gangBoss, c('♠D')]), [(Rank.king, 2)]);
    expect(as(lead, [gangBoss, ...cs('♠D ♥D')]), [(Rank.king, 3)]);
    expect(as(lead, [gangBoss, ...cs('♠D ♥D ♣D')]), [(Rank.ace, 4)]);
    expect(as(lead, cs('♠D ♥D')), [(Rank.queen, 2)]);
    final used = lead.readings([gangBoss, c('♠D')]).single.used;
    expect(used, {gangBoss});
  });

  test('Hochstapler: eine bis vier Karten, sticht auch Könige', () {
    final lead = KroneSituation();
    expect(as(lead, [impostor]), [for (var n = 1; n < 5; n++) (Rank.king, n)]);
    KroneSituation over(List<Card> cards) =>
        KroneSituation(toBeat: KronePlayed(1, cards));
    expect(as(over(cs('♠K ♥K ♦K')), [impostor]), [(Rank.king, 3)]);
    expect(as(over(cs('♠K ♥K')), [impostor, c('♣K')]), [(Rank.king, 2)]);
    expect(as(over(cs('♠A')), [impostor]), isEmpty);
    // Verbraucht ist er nur, wenn er dafür etwas tun musste.
    expect(over(cs('♠D')).readings([impostor]).single.used, isEmpty);
    expect(over(cs('♠K')).readings([impostor]).single.used, {impostor});
  });

  test('Spionin: Nur wer sie spielt, sieht die Karten', () {
    final r = newRound([
      [spy, ...cs('♠3 ♥3')],
      cs('♠5 ♥5'),
      cs('♦5 ♣5'),
      cs('♦6 ♣6'),
    ])
      ..lay(0, [spy]);
    final q = r.question!;
    expect((q.player, q.ask), (0, KroneAsk.look));
    expect(q.cards, hasLength(6));
    expect(q.owners, [1, 1, 2, 2, 3, 3]);
    expect(() => r.answer(0, [0]), illegal);
    r.answer(0, []);
    expect(r.question, isNull);
  });

  test('Glücksspielerin: Der Würfel sagt, wen es trifft', () {
    final seen = <int>{};
    for (var seed = 0; seed < 60; seed++) {
      final r = newRound([
        [gambler, ...cs('♠3 ♥3')],
        cs('♠A ♥5'),
        cs('♦A ♣5'),
        cs('♥A ♣A'),
      ], seed: seed)
        ..lay(0, [gambler]);
      final roll = r.events.whereType<KroneCast>().single.roll;
      seen.add(roll);
      final rounds = roll.isOdd ? 1 : 2;
      if (roll > 2 && roll < 5) {
        expect(r.question!.optional, isFalse);
        r.choose([2]);
      }
      if (roll > 4) {
        // Alle drei setzen schon in diesem Stich aus.
        expect(lockedOut(r).take(3), [1, 2, 3]);
        continue;
      }
      expect(
        [for (var p = 0; p < 4; p++) r.lockedFor(p)],
        roll < 3 ? [rounds, 0, 0, 0] : [0, 0, rounds, 0],
      );
    }
    expect(seen, {1, 2, 3, 4, 5, 6});
  });

  test('Fallenstellerin: Der Nächste, der sticht, ist gesperrt', () {
    final r = newRound([
      [trapper, ...cs('♠3 ♥4')],
      cs('♠5 ♥5'),
      cs('♦5 ♣K ♦A'),
      cs('♦6 ♣A'),
    ])
      ..lay(0, [trapper]);
    expect(
      r.statuses.map((s) => (s.player, s.mark)),
      [(0, KroneMark.trapping)],
    );
    r.lay(2, [c('♣K')]);
    expect(r.lockedFor(2), 2);
    expect(r.statuses.any((s) => s.mark == KroneMark.trapping), isFalse);
    // Wer danach sticht, sticht nicht mehr sie.
    r.lay(3, [c('♣A')]);
    expect(r.lockedFor(3), 0);
  });

  test('Fallenstellerin: wirkt auch noch in späteren Stichen', () {
    final r = newRound([
      [trapper, ...cs('♠3 ♥4')],
      cs('♠5 ♥5'),
      cs('♦5 ♣5'),
      cs('♦6 ♣6'),
    ])
      ..lay(0, [trapper]);
    _backTo(r, 0);
    r
      ..lay(0, [c('♠3')])
      ..lay(1, [c('♠5')]);
    expect(r.lockedFor(1), 2);
  });

  test('Hütchenspieler: Zwei gleich hohe Karten tauschen', () {
    final r = newRound([
      [shellGamer, judge, ...cs('♠3 ♥3')],
      [giant, spy, ...cs('♠A')],
      cs('♦5 ♣5'),
      cs('♦6 ♣6'),
    ])
      ..lay(0, [shellGamer]);
    final q = r.question!;
    expect(q.ask, KroneAsk.pair);
    // Die Spionin hat kein Gegenstück.
    expect(q.cards, unorderedEquals([judge, giant]));
    expect(() => r.answer(0, [0]), illegal);
    r.choose([judge, giant]);
    expect(r.situation(0).abilityOf(judge), KroneAbility.giant);
    expect(r.situation(1).abilityOf(giant), KroneAbility.judge);
    r.lay(1, [c('♠A')]);
    _backTo(r, 1);
    r.lay(1, [giant]);
    expect((r.question!.player, r.question!.ability), (1, KroneAbility.judge));
  });

  test('Falschmünzer: Karten einer Farbe zählen für die anderen nicht', () {
    final r = newRound([
      [coiner, ...cs('♠3 ♥3')],
      cs('♥A ♠A ♥2 ♦2'),
      cs('♦5 ♣5'),
      cs('♦6 ♣6'),
    ])
      ..lay(0, [coiner]);
    expect(r.question!.options, hasLength(4));
    r.answer(0, [Suit.hearts.index]);
    final cast = r.events.whereType<KroneCast>().single;
    expect(cast.value, Suit.hearts.index);
    final now = r.situation(1);
    expect(now.readings([c('♥A')]), isEmpty);
    expect(as(now, [c('♠A')]), [(Rank.ace, 1)]);
    // Die Herzkarte geht mit, ohne zu zählen.
    expect(as(now, cs('♥A ♠A')), [(Rank.ace, 1)]);
    expect(r.situation(0).muted, isEmpty);
    expect(
      now.plays(r.hand(1)).expand((p) => p.cards).toSet(),
      cs('♥A ♠A ♥2 ♦2').toSet(),
    );
  });

  test('Falschmünzer: Auch Fähigkeiten dieser Farbe ruhen', () {
    final now = KroneSituation(muted: {Suit.spades});
    expect(now.abilityOf(giant), isNull);
    expect(now.abilityOf(judge), KroneAbility.judge);
    expect(now.isMuted(traitor), isFalse);
  });

  test('Hehler: verteilt die Karten des Stichs an die anderen', () {
    final r = newRound([
      [fence, ...cs('♠3 ♥3')],
      [...cs('♠5 ♥5')],
      cs('♦A ♣5'),
      cs('♦6 ♣6'),
    ])
      ..lay(0, [fence])
      ..lay(2, [c('♦A')]);
    final q = r.question!;
    expect((q.player, q.ask), (0, KroneAsk.deal));
    expect(q.cards, [fence, c('♦A')]);
    expect(q.players, [0, 1, 2, 3]);
    r.answer(0, [3, 0]);
    expect(r.hand(3), contains(fence));
    // Erneuert: Der Nächste kann ihn wieder nutzen.
    expect(r.spent, isNot(contains(fence)));
    expect(r.hand(0), hasLength(2));
    expect(r.events.whereType<KroneTaken>().single.player, 3);
  });

  test('Verräter: auf der Hand lässt er nur negative Fähigkeiten', () {
    final r = newRound([
      [huntress, gambler, poltergeist, apprentice, traitor, ...cs('♠3')],
      cs('♠5 ♥5'),
      cs('♦5 ♣5'),
      cs('♦6 ♣6'),
    ]);
    final now = r.situation(0);
    expect((now.betrayed, now.silenced), (true, false));
    expect(r.situation(1).betrayed, isFalse);
    expect(now.abilityOf(huntress), isNull);
    // Halb negativ genügt.
    for (final card in [gambler, poltergeist, apprentice, traitor]) {
      expect(now.abilityOf(card), kroneAbilityOf(card));
    }
    r.lay(0, [huntress]);
    expect(r.question, isNull);
    _backTo(r, 0);
    r.lay(0, [traitor]);
    expect(r.situation(0).betrayed, isFalse);
    expect(r.situation(0).abilityOf(gambler), KroneAbility.gambler);
  });

  test('Verräter: Der Poltergeist wirkt trotzdem', () {
    final r = newRound([
      [poltergeist, traitor, ...cs('♠3 ♥3')],
      cs('♠5 ♥5'),
      cs('♦5 ♣5'),
      cs('♦6 ♣6'),
    ])
      ..lay(0, [poltergeist]);
    expect(r.question!.ability, KroneAbility.poltergeist);
  });

  test('Grabräuber: holt eine Karte aus früheren Stichen', () {
    final r = newRound([
      [graveRobber, ...cs('♠3 ♥3')],
      [spy, ...cs('♠5 ♥5')],
      cs('♦5 ♣5 ♠7'),
      cs('♦6 ♣6 ♠8'),
    ])
      ..lay(0, [c('♠3')])
      ..lay(1, [spy])
      ..answer(1, []);
    _backTo(r, 1);
    r.lay(1, [c('♠5')]);
    _backTo(r, 0);
    r.lay(0, [graveRobber]);
    // Der laufende Stich gehört noch nicht dazu.
    expect(r.question!.cards, unorderedEquals([c('♠3'), spy]));
    r.choose([spy]);
    expect(r.hand(0), contains(spy));
    expect(r.spent, isNot(contains(spy)));
  });

  group('Drahtzieher', () {
    KroneRound start() => newRound([
          [stringPuller, ...cs('♠3 ♥3')],
          [jailer, judge, ...cs('♠5 ♥5')],
          [dragon, ...cs('♦5 ♣5 ♦7')],
          cs('♦6 ♣6 ♦A'),
        ])
          ..lay(0, [stringPuller]);

    /// Danach spielt Platz 1 an.
    KroneRound led() {
      final r = start();
      _backTo(r, 0);
      r
        ..lay(0, [c('♠3')])
        ..lay(1, [c('♠5')]);
      _backTo(r, 1);
      return r;
    }

    test('bestimmt bei der ersten Fähigkeit eines anderen', () {
      final r = led();
      expect(r.laidBy(0), [stringPuller]);
      r.lay(1, [jailer]);
      var q = r.question!;
      expect((q.player, q.ability, q.to), (0, KroneAbility.stringPuller, 1));
      r.answer(0, [0]);
      q = r.question!;
      expect((q.player, q.on, q.ability), (0, 1, KroneAbility.jailer));
      expect(q.players, [2, 3, 0]);
      r.choose([2]);
      expect(r.lockedFor(2), greaterThan(0));
      final jailed = r.events.whereType<KroneJailed>().single;
      expect((jailed.player, jailed.target), (1, 2));
    });

    test('oder erst bei der zweiten, dann ist es bei diesem vorbei', () {
      final r = led()
        ..lay(1, [judge])
        ..answer(0, []);
      expect((r.question!.player, r.question!.on), (1, 1));
      r.answer(1, []);
      _backTo(r, 1);
      r
        ..lay(1, [jailer])
        ..answer(0, []);
      expect(r.question!.player, 1);
    });

    test('ohne Karten endet er', () {
      final r = newRound([
        [stringPuller, c('♠3')],
        [jailer, ...cs('♠5 ♥5')],
        cs('♦5 ♣5'),
        cs('♦6 ♣6'),
      ])
        ..lay(0, [stringPuller]);
      _backTo(r, 0);
      r.lay(0, [c('♠3')]);
      expect(r.laidBy(0), isEmpty);
      r.lay(1, [jailer]);
      expect(r.question!.player, 1);
    });

    test('lenkt er den Falschmünzer, trifft der ihn nicht', () {
      final r = newRound([
        [stringPuller, ...cs('♠3 ♥3')],
        [coiner, ...cs('♠5 ♥5')],
        cs('♦5 ♣5 ♦A'),
        cs('♦6 ♣6 ♠A'),
      ])
        ..lay(0, [stringPuller]);
      _backTo(r, 0);
      r
        ..lay(0, [c('♠3')])
        ..lay(1, [coiner])
        ..answer(0, [0])
        ..answer(0, [Suit.hearts.index]);
      expect(
        [for (final s in r.statuses) s.player],
        [2, 3],
      );
    });
  });
}
