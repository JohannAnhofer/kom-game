import 'package:krone_core/krone_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

Card o(String name) => c(name, pack: 6);
final tiltyard = o('♥B');
final fairyGrove = o('♦B');
final cityWall = o('♣B');
final barracks = o('♠B');
final courier = o('♥D');
final cook = o('♦D');
final treasury = o('♣D');
final monastery = o('♠D');
final postStation = o('♥K');
final tavern = o('♦K');
final schemer = o('♣K');
final scholar = o('♠K');
final dungeon = kroneDeck[275 + 52];
final masterBuilder = kroneDeck[275 + 53];
final basilisk = kroneDeck[275 + 54];
final warBanner = kroneDeck[220 + 52];
final runeShield = c('♣K', pack: 5);
final wingedShoes = c('♥B', pack: 5);
final figurehead = c('♣D', pack: 2);
final willOWisp = kroneDeck[110 + 52];

/// Alle passen, bis der Stich vorbei ist oder jemand gefragt wird.
void _finish(KroneRound r) {
  while (r.toBeat != null && r.question == null) {
    r.pass(r.toMove!);
  }
}

/// Lehnt alles ab, bis [player] am Zug ist, ohne gefragt zu werden.
void _backTo(KroneRound r, int player) {
  while (r.toMove != player || r.question != null) {
    r.question != null ? r.answer(r.toMove!, []) : r.pass(r.toMove!);
  }
}

/// Platz 0 legt [place] vor sich und ist gleich wieder dran.
KroneRound _withPlace(Card place, List<List<Card>> hands, {int seed = 1}) {
  final r = newRound(
    [
      [place, ...hands.first],
      ...hands.skip(1),
    ],
    seed: seed,
  )..lay(0, [place]);
  _finish(r);
  expect(r.laidBy(0), [place]);
  return r;
}

/// Eine Runde, in der [test] zutrifft, mit dem ersten passenden Zufall.
KroneRound _until(
    KroneRound Function(int seed) make, bool Function(KroneRound) test) {
  for (var seed = 0; seed < 400; seed++) {
    final r = make(seed);
    if (test(r)) return r;
  }
  throw StateError('kein passender Wurf');
}

void main() {
  final illegal = throwsA(isA<IllegalMoveException>());
  final low = cs('♦3 ♦4 ♦5');
  List<(Rank, int)> as(KroneRound r, int player, List<Card> cards) => [
        for (final p in r.situation(player).readings(cards)) (p.rank, p.size),
      ];
  T last<T extends KroneEvent>(KroneRound r) => r.events.whereType<T>().last;

  group('Orte', () {
    test('liegen nach dem Stich da, der erste offen, der zweite verdeckt', () {
      final r = newRound([
        [tiltyard, tavern, ...cs('♠3 ♠4')],
        [...low, c('♥2')],
        low,
        low,
      ])
        ..lay(0, [tiltyard]);
      expect(r.laidBy(0), isEmpty);
      _finish(r);
      expect(r.laidBy(0), [tiltyard]);
      expect(r.closed, isEmpty);
      r.lay(0, [tavern]);
      _finish(r);
      expect(r.laidBy(0), [tiltyard, tavern]);
      expect(r.closed, {tavern});
      // In der Zwischenrunde geht es darum, ob er wechselt.
      expect(r.question!.ability, KroneAbility.tavern);
      r.answer(0, [0]);
      // Das Wirtshaus ist höher, der Turnierplatz ist weg.
      expect(r.laidBy(0), [tavern]);
      expect(r.closed, isEmpty);
      expect(last<KroneMoved>(r).card, tavern);
    });

    test('Ist der neue gleich hoch, bleibt der alte verdeckt liegen', () {
      final r = _withPlace(tiltyard, [
        [barracks, ...cs('♠3 ♠4 ♠5')],
        low,
        low,
        low,
      ])
        ..lay(0, [barracks]);
      _finish(r);
      r.answer(0, [0]);
      expect(r.laidBy(0), [tiltyard, barracks]);
      expect(r.closed, {tiltyard});
      // Noch einmal wechseln geht erst nach dem nächsten Stich.
      expect(r.question, isNull);
      r.lay(0, [c('♠3')]);
      _finish(r);
      expect(r.question!.ability, KroneAbility.tiltyard);
    });

    test('Wer keine Karten mehr hat, verliert seine Orte', () {
      final r = _withPlace(tiltyard, [
        [c('♠3')],
        low,
        low,
        low,
      ])
        ..lay(0, [c('♠3')]);
      _finish(r);
      expect(r.hasFinished(0), isTrue);
      expect(r.laidBy(0), isEmpty);
    });

    test('Der Drache verhindert, dass sie liegen bleiben', () {
      final r = newRound([
        [tiltyard, ...cs('♠3')],
        [dragon, ...low],
        low,
        low,
      ])
        ..lay(0, [tiltyard])
        ..lay(1, [dragon]);
      _finish(r);
      expect(r.laidBy(0), isEmpty);
    });

    test('Der Wellenbrecher räumt sie ab', () {
      final breakwater = c('♥K', pack: 2);
      final r = _withPlace(tiltyard, [
        cs('♠3 ♠4'),
        [breakwater, ...low],
        low,
        low,
      ])
        ..lay(0, [c('♠3')])
        ..lay(1, [breakwater])
        ..choose([tiltyard]);
      expect(r.laidBy(0), isEmpty);
    });

    test('Der Runenschild kann sie beim Hinlegen verhindern', () {
      final r = newRound([
        [tiltyard, ...cs('♠3')],
        [runeShield, ...low],
        low,
        low,
      ])
        ..lay(0, [tiltyard]);
      _finish(r);
      expect(r.question!.ability, KroneAbility.runeShield);
      r.answer(1, [0]);
      expect(r.laidBy(0), isEmpty);
    });
  });

  test('Turnierplatz: sticht gleich hohe, aber keine Joker', () {
    final r = _withPlace(tiltyard, [cs('♠3 ♠9'), low, low, low]);
    expect(r.situation(0).tilt, 1);
    expect(r.situation(1).tilt, 0);
    final one = KroneSituation(toBeat: KronePlayed(1, cs('♥9')), tilt: 1);
    expect(one.readings(cs('♠9')).single.rank, Rank.nine);
    expect(one.readings(cs('♠8')), isEmpty);
    final s = KroneSituation(
      toBeat: KronePlayed(1, [shifter]),
      tilt: 1,
    );
    expect(s.readings([jailer]), isEmpty);
    // Ausgebaut auch um eins niedrigere.
    final two = KroneSituation(toBeat: KronePlayed(1, cs('♥9')), tilt: 2);
    expect(two.readings(cs('♠8')), hasLength(1));
    expect(two.readings(cs('♠7')), isEmpty);
  });

  test('Feenhain: sticht mit einer Karte weniger, die Anzahl bleibt', () {
    final s = KroneSituation(toBeat: KronePlayed(1, cs('♥9 ♠9 ♦9')), aid: 1);
    expect(s.readings(cs('♠10 ♥10')).single.size, 3);
    expect(s.readings(cs('♠10')), isEmpty);
    expect(s.plays(cs('♠10 ♥10 ♣4')), hasLength(1));
    // Beim Anspielen gilt das nicht.
    expect(KroneSituation(aid: 1).readings(cs('♠10 ♥10')).single.size, 2);
  });

  test('Kaserne: sticht mit bis zu zwei Karten mehr', () {
    final s = KroneSituation(toBeat: KronePlayed(1, cs('♥9')), extra: 2);
    expect(s.readings(cs('♠10 ♥10 ♦10')).single.size, 3);
    expect(s.readings(cs('♠10 ♥10 ♦10 ♣10')), isEmpty);
    expect(
      s.plays(cs('♠10 ♥10 ♦10 ♣10')).map((p) => p.size).toSet(),
      {1, 2, 3},
    );
  });

  test('Stadtmauer: Die anderen müssen zwei höher sein, Joker nicht', () {
    final r = _withPlace(cityWall, [
      cs('♠9 ♠2'),
      [...cs('♥10 ♥B ♥2'), jailer],
      low,
      low,
    ])
      ..lay(0, [c('♠9')]);
    expect(as(r, 1, [c('♥10')]), isEmpty);
    expect(as(r, 1, [c('♥B')]), [(Rank.jack, 1)]);
    r.lay(1, [c('♥B')]);
    // Nur gegen seine eigenen Karten.
    expect(as(r, 0, [c('♠2')]), hasLength(1));
    final s = KroneSituation(toBeat: KronePlayed(1, cs('♥2')), wall: 2);
    expect(s.readings([jailer]), hasLength(1));
    // Gegen die Mauer hilft auch der Turnierplatz nicht.
    final t =
        KroneSituation(toBeat: KronePlayed(1, cs('♥9')), wall: 2, tilt: 1);
    expect(t.readings(cs('♠9')), isEmpty);
  });

  group('Eilbotin', () {
    /// Platz 1 sperrt Platz 2, dann nutzt Platz 0 die Eilbotin.
    KroneRound locked(int seed, {bool post = false}) {
      final r = newRound(
        [
          [courier, if (post) postStation, ...cs('♠3 ♠2 ♥2')],
          [jailer, ...low],
          cs('♠4 ♠5'),
          low,
        ],
        seed: seed,
      );
      if (post) {
        r.lay(0, [postStation]);
        _finish(r);
      }
      r
        ..lay(0, [c('♠3')])
        ..lay(1, [jailer])
        ..choose([2]);
      while (r.question?.ability != KroneAbility.courier &&
          r.question?.ability != KroneAbility.postStation) {
        // Bei einer 1 ist nichts mehr zu halbieren.
        if (r.toBeat == null) return r;
        r.pass(r.toMove!);
      }
      if (post) r.answer(0, []);
      return r;
    }

    int roll(KroneRound r) => last<KroneJailed>(r).roll;

    test('halbiert alle Zeiten und rundet ab', () {
      for (final (thrown, left) in [(2, 0), (4, 1), (6, 2)]) {
        final r = _until(locked, (r) => roll(r) == thrown);
        // Der Stich, in dem er gesperrt wurde, ist schon vorbei.
        expect(r.lockedFor(2), thrown - 1);
        r.answer(0, [0]);
        expect(r.lockedFor(2), left, reason: '$thrown');
        expect(r.hand(0), isNot(contains(courier)));
      }
    });

    test('nach der Poststation noch eine Runde weniger', () {
      final r = _until((s) => locked(s, post: true), (r) => roll(r) == 5);
      expect(r.lockedFor(2), 4);
      r.answer(0, [0]);
      expect(r.lockedFor(2), 1);
    });

    test('fragt nur, wenn etwas läuft', () {
      final r = newRound([
        [courier, ...cs('♠3 ♠4')],
        low,
        low,
        low,
      ])
        ..lay(0, [c('♠3')]);
      _finish(r);
      expect(r.question, isNull);
    });
  });

  group('Köchin', () {
    test('muss jedem eine Karte ab Bube schenken', () {
      final r = newRound([
        [cook, ...cs('♠3 ♠B ♠D ♠2')],
        low,
        low,
        low,
      ])
        ..lay(0, [cook]);
      final q = r.question!;
      expect((q.ask, q.to, q.optional), (KroneAsk.gift, 1, false));
      expect(q.cards, cs('♠B ♠D ♠2'));
      expect(() => r.answer(0, []), illegal);
      r
        ..choose(cs('♠B'))
        ..choose(cs('♠D'));
      // Für den Letzten bleibt nur noch eine.
      expect(r.hand(3), contains(c('♠2')));
      expect(r.hand(0), cs('♠3'));
      expect(r.question, isNull);
    });

    test('nach dem Wirtshaus darf sie, muss aber nicht', () {
      final r = newRound([
        [cook, ...cs('♠3 ♠B')],
        [tavern, ...low],
        low,
        low,
      ])
        ..lay(0, [cs('♠3').single])
        ..lay(1, [tavern]);
      _backTo(r, 1);
      r.lay(1, [c('♦3')]);
      _backTo(r, 0);
      r.lay(0, [cook]);
      expect((r.question!.ask, r.question!.to), (KroneAsk.cards, 1));
      r
        ..answer(0, [])
        ..answer(0, [0]);
      expect(r.hand(2), contains(c('♠B')));
    });
  });

  group('Schatzkammer', () {
    KroneRound filled(List<Card> hand, List<List<Card>> others) {
      final r = _withPlace(treasury, [hand, ...others]);
      expect(r.question!.ability, KroneAbility.treasury);
      r.choose([hand.last]);
      expect(r.storedBy(0), {hand.last});
      expect(r.uses, {treasury: 1});
      return r;
    }

    test('schützt vor Zöllner, Spionin und Richter', () {
      final spy = c('♥D', pack: 4);
      final r = filled(cs('♠3 ♠4 ♠K ♠2'), [
        [collector, spy, judge, ...low],
        low,
        low,
      ])
        ..lay(0, [c('♠3')])
        ..lay(1, [spy]);
      expect(r.question!.cards, isNot(contains(c('♠2'))));
      r.answer(1, []);
      _backTo(r, 1);
      // Der Zöllner bekommt nur den König.
      r.lay(1, [c('♦3')]);
      while (r.question?.ability != KroneAbility.collector) {
        r.question != null ? r.answer(r.toMove!, []) : r.pass(r.toMove!);
      }
      r.choose([0]);
      expect(r.hand(1), contains(c('♠K')));
      expect(r.hand(0), contains(c('♠2')));
    });

    test('Verbote gelten dort nicht, und ausspielen geht immer', () {
      final s = KroneSituation(
        bans: cs('♠2 ♠A'),
        sealed: {Rank.two},
        muted: {Suit.spades},
        stored: cs('♠2').toSet(),
      );
      expect(s.readings(cs('♠2')), hasLength(1));
      expect(s.readings(cs('♠A')), isEmpty);
      final r = filled(cs('♠3 ♠4 ♠2'), [low, low, low])..lay(0, [c('♠2')]);
      expect(r.storedBy(0), isEmpty);
    });

    test('Höchstens zwei, herausnehmen geht auch', () {
      final r = filled(cs('♠3 ♠4 ♠5 ♠6 ♠7'), [low, low, low]);
      r.lay(0, [c('♠3')]);
      _finish(r);
      r.choose([c('♠6')]);
      expect(r.storedBy(0), cs('♠7 ♠6').toSet());
      r.lay(0, [c('♠4')]);
      _finish(r);
      expect(r.question!.cards, cs('♠6 ♠7'));
      r.choose([c('♠6')]);
      expect(r.storedBy(0), {c('♠7')});
    });

    test('Beim Wechsel ist alles wieder auf der Hand', () {
      final r = filled([postStation, ...cs('♠3 ♠7')], [low, low, low])
        ..lay(0, [postStation]);
      _finish(r);
      expect(r.question!.cards, [treasury, postStation]);
      r.choose([postStation]);
      expect(r.storedBy(0), isEmpty);
      expect(r.laidBy(0), [postStation]);
    });
  });

  test('Kloster: nimmt jede zweite Runde einer Karte die Fähigkeit', () {
    final r = _withPlace(monastery, [
      cs('♠3 ♠4 ♠5 ♠6'),
      [huntress, ...low],
      low,
      low,
    ]);
    expect(r.question!.ability, KroneAbility.monastery);
    r.choose([huntress]);
    expect(r.spent, contains(huntress));
    r.lay(0, [c('♠3')]);
    expect(r.situation(1).abilityOf(huntress), isNull);
    _finish(r);
    // In der nächsten Runde wirkt sie wieder, und gefragt wird nicht.
    expect(r.question, isNull);
    expect(r.spent, isNot(contains(huntress)));
    r.lay(0, [c('♠4')]);
    _finish(r);
    expect(r.question!.ability, KroneAbility.monastery);
  });

  test('Kloster: Auch ein aktiver Ort kann verstummen', () {
    final r = _withPlace(monastery, [
      cs('♠3 ♠9'),
      [cityWall, c('♥5'), c('♥2')],
      low,
      cs('♦4 ♦10'),
    ])
      ..answer(0, [])
      ..lay(0, [c('♠3')])
      ..lay(1, [cityWall]);
    _backTo(r, 1);
    r.lay(1, [c('♥5')]);
    expect(r.situation(0).wall, 2);
    r.lay(0 == r.toMove ? 0 : r.toMove!, [
      if (r.toMove == 3) c('♦10') else c('♠9'),
    ]);
  });

  group('Poststation', () {
    test('nimmt nach dem Stich eine Karte bis 10', () {
      final r = newRound([
        [postStation, ...cs('♠3 ♠9')],
        cs('♥4 ♥B ♥3'),
        cs('♦10 ♦3'),
        low,
      ])
        ..lay(0, [postStation]);
      _finish(r);
      // Der König selbst ist zu hoch.
      expect(r.question, isNull);
      r
        ..lay(0, [c('♠3')])
        ..lay(1, [c('♥4')])
        ..lay(2, [c('♦10')]);
      _finish(r);
      expect(r.question!.cards, cs('♠3 ♥4 ♦10'));
      r.choose([c('♦10')]);
      expect(r.hand(0), cs('♠9 ♦10'));
      expect(last<KroneTaken>(r).ability, KroneAbility.postStation);
      expect(r.toMove, 2);
    });

    test('kommt nach Diebin und Hehler', () {
      final r = _withPlace(postStation, [
        cs('♠3 ♠9'),
        [thief, c('♥3')],
        low,
        low,
      ])
        ..lay(0, [c('♠3')])
        ..lay(1, [thief]);
      _finish(r);
      r.choose([c('♠3')]);
      expect(r.question, isNull);
      expect(r.hand(0), cs('♠9'));
    });
  });

  group('Wirtshaus', () {
    KroneRound at(int seed) => _withPlace(
          tavern,
          [
            cs('♠3 ♠4 ♠5 ♠6'),
            cs('♦3 ♦8'),
            low,
            low,
          ],
          seed: seed,
        );

    test('macht höher, zählt mehr oder beides', () {
      for (final (what, options) in [
        (1, [(Rank.four, 1)]),
        (2, [(Rank.three, 1), (Rank.three, 2)]),
        (3, [(Rank.four, 1), (Rank.four, 2)]),
      ]) {
        final r = _until(
          at,
          (r) => r.question == null && last<KroneCast>(r).value == what,
        );
        expect(as(r, 0, [c('♠3')]), options, reason: '$what');
        r.lay(0, [c('♠3')]);
        _finish(r);
        // Nur in dieser Runde, und erst in der übernächsten wieder.
        expect(r.situation(0).shift, 0);
        expect(r.events.whereType<KroneCast>(), hasLength(1));
        r.lay(0, [c('♠4')]);
        _finish(r);
        expect(
          r.events.whereType<KroneCast>().length == 2 || r.question != null,
          isTrue,
        );
      }
    });

    test('Bei 3 sucht man sich aus', () {
      final r = _until(at, (r) => r.question != null)..answer(0, [1]);
      expect(last<KroneCast>(r).value, 2);
      expect(r.situation(0).more, 1);
    });

    test('Nach der Köchin darf man neu würfeln', () {
      final r = newRound([
        [tavern, ...cs('♠3 ♠4 ♠5')],
        [cook, ...low],
        low,
        low,
      ])
        ..lay(0, [c('♠3')])
        ..lay(1, [cook]);
      _backTo(r, 1);
      r.lay(1, [c('♦3')]);
      _backTo(r, 0);
      r.lay(0, [tavern]);
      while (r.question == null) {
        r.pass(r.toMove!);
      }
      expect(r.question!.options.single.first, 0);
      r.answer(0, [0]);
      // Ein zweites Mal geht es nicht.
      expect(r.question?.options.first.first, isNot(0));
    });
  });

  group('Intrigant', () {
    test('macht eine Karte dauerhaft niedriger', () {
      final r = newRound([
        [schemer, ...cs('♠3')],
        cs('♥A ♠A ♥4'),
        low,
        low,
      ])
        ..lay(0, [schemer])
        ..choose([c('♥A')]);
      final cast = last<KroneCast>(r);
      final by = kroneOneAsFive(cast.roll);
      expect(cast.card, c('♥A'));
      expect(r.situation(1).lifts, {c('♥A'): -by});
      _backTo(r, 0);
      final lead = KroneSituation(lifts: {c('♥A'): -4});
      List<(Rank, int)> of(List<Card> cards) =>
          [for (final p in lead.readings(cards)) (p.rank, p.size)];
      expect(of(cs('♥A')), [(Rank.ten, 1)]);
      expect(of(cs('♥A ♥10')), [(Rank.ten, 2)]);
      // Mit Assen gelegt, zieht sie die anderen mit.
      expect(of(cs('♥A ♠A')), [(Rank.ten, 2)]);
      expect(of(cs('♠A')), [(Rank.ace, 1)]);
    });

    test('Die Galionsfigur schützt die Karten', () {
      final r = newRound([
        [schemer, ...cs('♠3 ♠4')],
        [figurehead, ...cs('♥A ♥4')],
        low,
        low,
      ])
        ..lay(0, [c('♠3')])
        ..lay(1, [figurehead]);
      _backTo(r, 1);
      r.lay(1, [c('♥4')]);
      _backTo(r, 0);
      r
        ..lay(0, [schemer])
        ..choose([c('♥A')]);
      expect(r.question!.ability, KroneAbility.figurehead);
      r.answer(1, [0]);
      expect(r.situation(1).lifts, isEmpty);
    });
  });

  group('Gelehrter', () {
    KroneRound withScholar(List<Card> hand) => newRound([
          [scholar, ...hand],
          [...low, ...cs('♦6 ♥A')],
          low,
          low,
        ])
          ..lay(0, [scholar]);

    test('lernt zwei Fähigkeiten und hat dann beide', () {
      final spy = c('♥D', pack: 4);
      final r = withScholar([thief, spy, ...cs('♠3 ♠4')]);
      _finish(r);
      r.lay(0, [spy]);
      final q = r.question!;
      expect((q.ability, q.cause), (KroneAbility.scholar, KroneAbility.spy));
      expect(q.options, [
        [0],
        [1],
      ]);
      // Nutzen und beibringen.
      r.answer(0, [0]);
      expect(r.question!.ask, KroneAsk.look);
      r.answer(0, []);
      expect(r.uses, {scholar: 1});
      _finish(r);
      // Die zweite nur noch statt sie zu nutzen.
      r.lay(0, [thief]);
      expect(r.question!.options, [
        [1],
      ]);
      r.answer(0, [0]);
      expect(r.hand(0), contains(scholar));
      expect(r.laidBy(0), isEmpty);
      expect(r.spent, contains(thief));
      _finish(r);
      expect(r.question, isNull);
      expect(r.situation(0).abilitiesOf(scholar), [
        KroneAbility.spy,
        KroneAbility.thief,
      ]);
      // Gelegt wirken beide.
      r.lay(0, [scholar]);
      expect(r.question!.ask, KroneAsk.look);
      r
        ..answer(0, [])
        ..lay(1, [c('♥A')]);
      _finish(r);
      expect(r.question!.ability, KroneAbility.thief);
      r.choose([c('♥A')]);
      expect(r.hand(0), contains(c('♥A')));
    });

    test('Was beim Legen zählt, gehört dazu', () {
      final s = KroneSituation(
        toBeat: KronePlayed(1, cs('♥9 ♠9')),
        learned: {
          scholar: [KroneAbility.thief, KroneAbility.giant],
        },
      );
      final play = s.readings([scholar]).single;
      expect((play.rank, play.size), (Rank.king, 2));
      expect(play.used, {scholar});
    });

    test('Orte und den Wiedergänger lernt er nicht', () {
      final r = withScholar([tiltyard, revenant, ...cs('♠3')]);
      _finish(r);
      r.lay(0, [tiltyard]);
      expect(r.question, isNull);
      _finish(r);
      r.lay(0, [revenant]);
      expect(r.question, isNull);
    });

    test('Erneuert hat er wieder seine eigene Fähigkeit', () {
      final fishmonger = c('♦D', pack: 2);
      final spy = c('♥D', pack: 4);
      final r = newRound([
        [scholar, spy, huntress, ...cs('♠3')],
        [fishmonger, ...cs('♦3 ♥2')],
        low,
        low,
      ])
        ..lay(0, [scholar]);
      _finish(r);
      r
        ..lay(0, [spy])
        ..answer(0, [1]);
      _finish(r);
      r
        ..lay(0, [huntress])
        ..answer(0, [1]);
      expect(r.situation(0).abilitiesOf(scholar), hasLength(2));
      _finish(r);
      r
        ..lay(0, [c('♠3')])
        ..lay(1, [fishmonger])
        ..choose([0])
        ..choose([c('♦3')]);
      expect(r.hand(1), contains(scholar));
      expect(r.situation(1).abilitiesOf(scholar), [KroneAbility.scholar]);
    });
  });

  test('Verlies: sperrt nie sich selbst oder den, der anspielt', () {
    for (var seed = 0; seed < 40; seed++) {
      final r = _withPlace(dungeon, [cs('♠3 ♠4'), low, low, low], seed: seed);
      final cast = last<KroneCast>(r);
      expect(cast.target, isNot(0));
      expect(cast.target, cast.roll % 4);
      expect(r.lockedFor(cast.target!), 1);
      expect(r.toMove, 0);
      r.lay(0, [c('♠3')]);
      _finish(r);
      expect(lockedOut(r), [cast.target]);
      expect(r.lockedFor(cast.target!), 0);
    }
    expect(
      [for (var n = 4; n <= 8; n++) kroneDungeonDie(n).sides],
      [4, 6, 6, 8, 8],
    );
  });

  group('Baumeister', () {
    test('baut den eigenen Ort aus', () {
      final r = _withPlace(cityWall, [
        [masterBuilder, ...cs('♠3 ♠9')],
        [dragon, ...low],
        low,
        low,
      ])
        ..lay(0, [masterBuilder]);
      expect(r.question!.options, [
        [0],
        [1],
      ]);
      r.answer(0, [0]);
      expect(r.laidBy(0), [cityWall]);
      _finish(r);
      expect(r.laidBy(0), [cityWall, masterBuilder]);
      r.lay(0, [c('♠3')]);
      expect(r.situation(1).wall, 4);
    });

    test('reißt den Ort eines anderen sofort ab', () {
      final r = _withPlace(cityWall, [
        cs('♠3 ♠9'),
        [masterBuilder, ...low],
        low,
        low,
      ])
        ..lay(0, [c('♠3')])
        ..lay(1, [masterBuilder]);
      expect(r.question!.options, [
        [1],
      ]);
      r.answer(1, [0]);
      expect(r.laidBy(0), isEmpty);
    });

    test('bleibt bei seinem Ort, auch wenn der verdeckt ist', () {
      final r = newRound([
        [tiltyard, barracks, masterBuilder, ...cs('♠3 ♠4 ♠5')],
        low,
        low,
        low,
      ])
        ..lay(0, [tiltyard]);
      _finish(r);
      r
        ..lay(0, [masterBuilder])
        ..answer(0, [0]);
      _finish(r);
      r.lay(0, [barracks]);
      _finish(r);
      r.answer(0, [0]);
      expect(r.laidBy(0), [tiltyard, masterBuilder, barracks]);
      expect((r.situation(0).tilt, r.situation(0).extra), (0, 2));
      r.lay(0, [c('♠3')]);
      _finish(r);
      r.answer(0, [0]);
      expect((r.situation(0).tilt, r.situation(0).extra), (2, 0));
    });

    test('Wird der Ort abgelegt, geht er mit', () {
      final r = newRound([
        [tiltyard, tavern, masterBuilder, ...cs('♠3 ♠4 ♠5')],
        low,
        low,
        low,
      ])
        ..lay(0, [tiltyard]);
      _finish(r);
      r
        ..lay(0, [masterBuilder])
        ..answer(0, [0]);
      _finish(r);
      r.lay(0, [tavern]);
      _finish(r);
      r.answer(0, [0]);
      expect(r.laidBy(0), [tavern]);
    });
  });

  group('Basilisk', () {
    test('sperrt alle anderen für die nächsten zwei Runden', () {
      final r = newRound([
        [basilisk, thief, ...cs('♠3 ♠4 ♠5 ♠6')],
        [figurehead, ...low],
        low,
        low,
      ])
        ..lay(0, [basilisk]);
      expect(r.question, isNull);
      _finish(r);
      for (var i = 0; i < 2; i++) {
        expect(r.toMove, 0);
        expect(r.situation(0).abilityOf(thief), isNull);
        r.lay(0, [r.hand(0).first]);
        expect(lockedOut(r), hasLength(3 * (i + 1)));
      }
      expect(r.situation(0).abilityOf(thief), KroneAbility.thief);
      r.lay(0, [r.hand(0).first]);
      expect(r.toMove, 1);
    });

    test('Der Drache löst die Sperre nicht, und er kommt nicht zurück', () {
      final r = newRound([
        [basilisk, ...cs('♠3 ♠4 ♠5')],
        [dragon, thief, ...low],
        low,
        low,
      ])
        ..lay(0, [basilisk])
        ..lay(1, [dragon]);
      _finish(r);
      expect(r.lockedFor(1), 2);
      expect(r.toMove, 0);
    });

    test('Niemand sieht oder fordert ihn, und nichts erniedrigt ihn', () {
      final spy = c('♥D', pack: 4);
      final r = newRound([
        [spy, ...cs('♠3')],
        [basilisk, ...low],
        low,
        low,
      ])
        ..lay(0, [spy]);
      expect(r.question!.cards, isNot(contains(basilisk)));
      final s = KroneSituation(
        toBeat: KronePlayed(1, cs('♥2')),
        shift: -3,
        silenced: true,
        bans: [basilisk],
      );
      expect(s.readings([basilisk]).single.rank, Rank.joker);
      expect(s.abilityOf(basilisk), KroneAbility.basilisk);
    });
  });

  test('Der Stand übersteht den Weg übers Netz', () {
    final now = KroneSituation(
      tilt: 1,
      aid: 1,
      extra: 2,
      wall: 2,
      stored: cs('♠2').toSet(),
      learned: {
        scholar: [KroneAbility.thief, KroneAbility.giant],
      },
    );
    final copy = KroneSituation.fromJson(now.toJson(), const []);
    expect(copy.toJson(), now.toJson());
    final moved = KroneEvent.fromJson(KroneMoved(1, tavern).toJson());
    expect(moved, isA<KroneMoved>());
  });
}
