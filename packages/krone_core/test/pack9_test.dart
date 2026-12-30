import 'package:krone_core/krone_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

Card n(String name) => c(name, pack: 9);
final masked = n('♣B');
final blackCat = n('♥D');
final midnight = n('♦D');
final mindReader = n('♣D');
final secretSociety = n('♠D');
final sphinx = n('♥K');
final secretPassage = n('♦K');
final privyCouncil = n('♣K');
final abyss = n('♠K');
final phantom = kroneDeck[440 + 52];
final seventhSense = kroneDeck[440 + 53];
final nameless = kroneDeck[440 + 54];
final darkMage = c('♦D', pack: 3);
final courier = c('♥D', pack: 6);
final breakwater = c('♥K', pack: 2);
final monastery = c('♠D', pack: 6);
final tavern = c('♦K', pack: 6);

/// Alle passen, bis der Stich vorbei ist oder jemand gefragt wird.
void finish(KroneRound r) {
  while (r.toBeat != null && r.question == null) {
    r.pass(r.toMove!);
  }
}

/// Lehnt alles ab und passt, bis neu angespielt wird.
void idle(KroneRound r) {
  while (r.toBeat != null || r.question != null) {
    r.question != null
        ? r.answer(r.toMove!, r.question!.optional ? [] : [0])
        : r.pass(r.toMove!);
  }
}

Iterable<KroneCast> casts(KroneRound r, KroneAbility ability) =>
    r.events.whereType<KroneCast>().where((e) => e.ability == ability);

/// Die Wirkung [mark] auf [player]; `null`, wenn es keine gibt.
KroneStatus? status(KroneRound r, int player, KroneMark mark) =>
    r.statuses.where((s) => s.player == player && s.mark == mark).firstOrNull;

/// [test] mit einer Runde, bei der [roll] stimmt, egal bei welchem Zufall.
KroneRound seeded(
  KroneRound Function(int seed) play,
  bool Function(KroneRound r) roll,
) {
  for (var seed = 1; seed < 400; seed++) {
    final r = play(seed);
    if (roll(r)) return r;
  }
  throw StateError('kein passender Wurf');
}

void main() {
  test('Maskierter: erhöht mit Skelett und Halunke oder zählt doppelt', () {
    final skeleton = c('♣B', pack: 3);
    List<(Rank, int)> as(List<Card> cards) => [
          for (final r in KroneSituation().readings(cards)) (r.rank, r.size),
        ];
    expect(as([masked]), unorderedEquals([(Rank.jack, 1), (Rank.jack, 2)]));
    expect(as([masked, skeleton]), contains((Rank.queen, 2)));
    expect(as([masked, n('♥B')]), contains((Rank.queen, 2)));
    // Je Sorte zählt nur einer doppelt.
    expect(as([masked, n('♥B')]), isNot(contains((Rank.jack, 4))));
    expect(as([masked, skeleton]), contains((Rank.jack, 4)));
  });

  test('Schwarze Katze: Die Karten zählen als zwei weniger', () {
    final r = newRound([
      [blackCat, ...cs('♠3 ♥3')],
      cs('♠4 ♥K ♣K ♦K ♠K'),
      cs('♦4 ♦5'),
      cs('♣4 ♣5'),
    ]);
    r.lay(0, [blackCat]);
    r.choose([1]);
    final cast = casts(r, KroneAbility.blackCat).single;
    expect(cast.rounds, kroneOneAsFive(cast.roll));
    expect(status(r, 1, KroneMark.fewer)!.amount, 2);
    expect(status(r, 1, KroneMark.lowered), isNull);
    // Drei Könige sind einer, vier wären zwei. Weniger als einer geht nicht.
    final now = r.situation(1);
    expect(now.readings(cs('♥K ♣K ♦K')).single.rank, Rank.king);
    expect(now.readings(cs('♥K ♣K ♦K ♠K')), isEmpty);
    expect(now.readings([c('♥K')]).single.size, 1);
  });

  group('Mitternacht', () {
    KroneRound halted({int seed = 1}) {
      final r = newRound(
        [
          [jailer, midnight, ...cs('♠3 ♥3 ♦3 ♣3 ♠4 ♠5')],
          cs('♠A ♥A ♦A ♣A'),
          cs('♠6 ♥6 ♦6 ♣6 ♠7 ♥7'),
          cs('♠8 ♥8 ♦8 ♣8 ♠9 ♥9'),
        ],
        seed: seed,
      );
      r.lay(0, [jailer]);
      r.choose([1]);
      return r;
    }

    test('Eine Sperre dauert zwei Runden länger', () {
      final r = halted();
      finish(r);
      final before = r.lockedFor(1);
      expect(r.question!.ability, KroneAbility.midnight);
      r.answer(0, [0]);
      expect(r.lockedFor(1), before + 2);
      expect(status(r, 0, KroneMark.timeless)!.rounds, 2);
      expect(r.hand(0), isNot(contains(midnight)));
    });

    test('Was in dieser Zeit beginnt, zählt erst danach', () {
      final r = newRound([
        [midnight, blackCat, ...cs('♠4 ♠3 ♥3 ♦3 ♣3')],
        cs('♠A ♥A ♦A ♣A ♠2'),
        cs('♠6 ♥6 ♦6 ♣6 ♠7 ♥7'),
        cs('♠8 ♥8 ♦8 ♣8 ♠9 ♥9'),
      ]);
      r.lay(0, [c('♠4')]);
      while (r.question == null) {
        r.pass(r.toMove!);
      }
      r.answer(0, [0]);
      r.lay(0, [blackCat]);
      r.choose([1]);
      final rounds = casts(r, KroneAbility.blackCat).single.rounds;
      expect(status(r, 1, KroneMark.fewer)!.rounds, rounds + 2);
    });

    test('Die Eilbotin hilft dann nicht', () {
      final r = newRound([
        [midnight, courier, ...cs('♠4 ♠3 ♥3 ♦3')],
        cs('♠6 ♥6'),
        cs('♠7 ♥7'),
        cs('♠8 ♥8'),
      ]);
      r.lay(0, [c('♠4')]);
      while (r.question == null) {
        r.pass(r.toMove!);
      }
      expect(r.question!.cards, unorderedEquals([midnight, courier]));
      r.choose([midnight]);
      if (r.question?.ability == KroneAbility.midnight) r.answer(0, [0]);
      expect(r.question, isNull);
      expect(r.toBeat, isNull);
      expect(r.toMove, 0);
    });
  });

  test('Gedankenleserin: eine der zwei höchsten Karten des Gestochenen', () {
    final r = newRound([
      [mindReader, ...cs('♠3 ♥3 ♠2')],
      cs('♠4 ♥4'),
      cs('♦A ♦K ♦5 ♦6'),
      cs('♣4 ♣5'),
    ]);
    r.lay(0, [mindReader]);
    idle(r);
    expect(r.laidBy(0), [mindReader]);
    r.lay(0, [c('♠3')]);
    r.pass(1);
    r.lay(2, [c('♦6')]);
    idle(r);
    // Erst im nächsten Stich ist Platz 0 wieder dran.
    r.lay(2, [c('♦5')]);
    r.lay(0, [c('♠2')]);
    expect(r.question!.ability, KroneAbility.mindReader);
    r.answer(0, [0]);
    expect(r.question!.cards, unorderedEquals(cs('♦A ♦K')));
    r.choose([c('♦A')]);
    expect(r.hand(0), contains(c('♦A')));
    expect(r.hand(2), [c('♦K')]);
    expect(r.laidBy(0), isEmpty);
  });

  test('Geheimbund: Die Karte zählt mehr, jedes Mal eins weniger', () {
    final r = newRound([
      [secretSociety, ...cs('♠3 ♥5 ♥6')],
      cs('♠4 ♥4'),
      cs('♦4 ♦5'),
      cs('♣4 ♣5'),
    ]);
    r.lay(0, [secretSociety]);
    r.choose([c('♠3')]);
    final roll = casts(r, KroneAbility.secretSociety).single.roll;
    final more = kroneOneAsFive(roll);
    expect(r.situation(0).crowds, {c('♠3'): more});
    idle(r);
    final sizes = {
      for (final p in r.situation(0).readings([c('♠3')])) p.size,
    };
    expect(sizes, {for (var k = 1; k <= more + 1; k++) k});
    r.lay(0, [c('♠3')], size: more + 1);
    expect(r.situation(0).crowds[c('♠3')], more == 1 ? null : more - 1);
    expect(r.events.whereType<KronePlayed>().last.size, more + 1);
  });

  group('Sphinx', () {
    KroneRound start(int seed) => newRound(
          [
            [sphinx, ...cs('♠3 ♥3 ♦3 ♣3 ♠4 ♥4 ♦4')],
            cs('♠6 ♥6 ♠A'),
            cs('♦6 ♦7'),
            cs('♣6 ♣7'),
          ],
          seed: seed,
        );

    test('liegt offen, und jede Runde trifft etwas anderes', () {
      for (var seed = 1; seed < 40; seed++) {
        final r = start(seed);
        expect(r.laidBy(0), [sphinx]);
        for (final name in ['♠3', '♥3', '♦3', '♣3']) {
          if (r.question != null) r.answer(0, [0]);
          final now = status(r, 0, KroneMark.silenced) ??
              status(r, 0, KroneMark.fewer) ??
              status(r, 0, KroneMark.lowered);
          expect(now!.rounds, 1);
          r.lay(0, [c(name)]);
          idle(r);
        }
        final what = [
          for (final e in casts(r, KroneAbility.sphinx)) e.value,
        ];
        for (var i = 1; i < what.length; i++) {
          expect(what[i], isNot(what[i - 1]));
        }
      }
    });

    test('Bei einer 4 sucht man es sich aus', () {
      final r = seeded(start, (r) => r.question != null);
      expect(r.question!.ability, KroneAbility.sphinx);
      expect(r.question!.options, [
        [1],
        [2],
        [3],
      ]);
      r.answer(0, [2]);
      expect(status(r, 0, KroneMark.silenced), isNotNull);
      expect(casts(r, KroneAbility.sphinx).single.roll, 4);
    });

    test('Wer sie ausspielt, ist sie los', () {
      final r = seeded(
        start,
        (r) => r.question == null && status(r, 0, KroneMark.fewer) == null,
      );
      r.lay(0, [sphinx]);
      idle(r);
      expect(r.laidBy(0), isEmpty);
      expect(casts(r, KroneAbility.sphinx), hasLength(1));
    });
  });

  group('Geheimgang', () {
    KroneRound open({int seed = 1}) {
      final r = newRound(
        [
          cs('♠3 ♥3 ♦3 ♣3'),
          [tavern, ...cs('♠6 ♥6 ♦6 ♣6 ♠7')],
          [secretPassage, ...cs('♠8 ♥8 ♦8 ♣8 ♠9')],
          cs('♣4 ♣5 ♣7 ♣9 ♣2'),
        ],
        seed: seed,
      );
      r.lay(0, [c('♠3')]);
      r.lay(1, [tavern]);
      idle(r);
      expect(r.laidBy(1), [tavern]);
      // Der Ort hat vielleicht schon gewirkt.
      r.lay(1, [c('♠6')]);
      if (r.toMove != 2) return r;
      r.lay(2, [secretPassage]);
      return r;
    }

    test('Die Orte der anderen gehören eine Weile einem selbst', () {
      final r = seeded(
        (s) => open(seed: s),
        (r) => casts(r, KroneAbility.secretPassage).isNotEmpty,
      );
      expect(r.laidBy(2), [tavern]);
      expect(r.laidBy(1), isEmpty);
      expect(status(r, 1, KroneMark.grounded), isNotNull);
      expect(status(r, 0, KroneMark.grounded), isNotNull);
      expect(status(r, 2, KroneMark.grounded), isNull);
      final rounds = casts(r, KroneAbility.secretPassage).single.rounds;
      expect(rounds, greaterThan(1));
    });

    test('Danach hat der andere sie wieder', () {
      final r = seeded(
        (s) => open(seed: s),
        (r) => casts(r, KroneAbility.secretPassage).firstOrNull?.rounds == 2,
      );
      for (var i = 0; i < 3; i++) {
        idle(r);
        if (r.laidBy(1).isNotEmpty) break;
        final p = r.toMove!;
        r.lay(p, [r.hand(p).firstWhere((c) => c.rank.index < 8)]);
      }
      idle(r);
      expect(r.laidBy(1), [tavern]);
      expect(status(r, 1, KroneMark.grounded), isNull);
    });
  });

  group('Geheimrat', () {
    KroneRound council({int seed = 1}) {
      final r = newRound(
        [
          [privyCouncil, ...cs('♠3 ♥3 ♦3')],
          cs('♠4 ♥4 ♠2'),
          [blackCat, ...cs('♦5 ♦6')],
          cs('♣4 ♣5'),
        ],
        seed: seed,
      );
      r.lay(0, [privyCouncil]);
      while (r.toBeat != null) {
        if (r.question != null) {
          r.answer(r.toMove!, []);
        } else {
          r.pass(r.toMove!);
        }
      }
      return r;
    }

    test('bestimmt vor jedem Stich, wer wann dran ist', () {
      final r = council();
      expect(r.question!.ask, KroneAsk.order);
      expect(r.question!.players, [1, 2, 3]);
      r.answer(0, [2, 0, 1]);
      expect(r.seating, [0, 3, 1, 2]);
      r.lay(0, [c('♠3')]);
      expect(r.toMove, 3);
      r.pass(3);
      expect(r.toMove, 1);
      r.pass(1);
      expect(r.toMove, 2);
      idle(r);
      expect(r.seating, [0, 1, 2, 3]);
    });

    test('zwingt jemanden, seine Karten zurückzunehmen', () {
      final r = council();
      r.answer(0, []);
      r.lay(0, [c('♠3')]);
      r.lay(1, [c('♠2')]);
      expect(r.question!.player, 0);
      expect(r.question!.to, 1);
      expect(r.question!.cards, [c('♠2')]);
      expect(r.toBeat!.player, 0);
      r.answer(0, [0]);
      expect(r.hand(1), contains(c('♠2')));
      expect(r.toMove, 2);
      expect(status(r, 0, KroneMark.presiding), isNull);
      // Danach fragt ihn niemand mehr.
      r.lay(2, [blackCat]);
      expect(r.question!.player, 2);
    });

    test('Wer anspielt, gibt so an den Nächsten ab', () {
      final r = council();
      r.answer(0, []);
      r.lay(0, [c('♠3')]);
      r.lay(1, [c('♠4')]);
      r.answer(0, []);
      idle(r);
      expect(r.toMove, 1);
      if (status(r, 0, KroneMark.presiding) == null) return;
      r.lay(1, [c('♥4')]);
      r.answer(0, [0]);
      expect(r.toBeat, isNull);
      expect(r.toMove, 2);
      r.lay(2, [c('♦5')]);
      idle(r);
    });
  });

  test('Abgrund: jeder eine Karte ab Bube je Pack im Spiel', () {
    // Karten aus Pack 2, 9 und 10, also drei.
    final r = newRound([
      [abyss, c('♠3')],
      cs('♠B ♠K ♠A ♠2 ♠4'),
      cs('♦B ♦4'),
      cs('♣4 ♣5'),
    ]);
    r.lay(0, [abyss]);
    expect(r.question!.player, 1);
    expect(r.question!.count, 3);
    r.choose(cs('♠B ♠K ♠A'));
    expect(r.hand(1), unorderedEquals(cs('♠2 ♠4')));
    expect(r.hand(2), [c('♦4')]);
    expect(r.hand(3), hasLength(2));
    expect(r.hand(0), [c('♠3')]);
  });

  group('Phantom', () {
    KroneRound haunted({int seed = 1}) => newRound(
          [
            [phantom, ...cs('♠3 ♥3')],
            cs('♠4 ♥4'),
            cs('♦4 ♦5'),
            cs('♣4 ♣5'),
          ],
          seed: seed,
        );

    test('Wer es bekommt, darf es dem Spieler vor ihm geben', () {
      final r = haunted();
      expect(r.question!.ability, KroneAbility.phantom);
      r.answer(0, [1]);
      expect(r.toMove, 3);
      expect(r.hand(3), contains(phantom));
      r.answer(3, [0]);
      final roll = casts(r, KroneAbility.phantom).single;
      expect(roll.player, 3);
      expect(r.uses[phantom], roll.rounds);
    });

    test('Was zur Wahl steht, geschieht auch: 0 behält, 1 gibt weiter', () {
      for (final keeps in [true, false]) {
        final r = haunted();
        final options = r.question!.options;
        r.answer(0, [options.indexWhere((o) => o.single == (keeps ? 0 : 1))]);
        expect(r.hand(keeps ? 0 : 3), contains(phantom));
        expect(casts(r, KroneAbility.phantom), hasLength(keeps ? 1 : 0));
      }
    });

    test('Will es niemand, ist es fort', () {
      final r = haunted();
      for (final p in [0, 3, 2, 1]) {
        expect(r.toMove, p);
        r.answer(p, [1]);
      }
      expect(r.question, isNull);
      expect(r.toMove, 0);
      for (var p = 0; p < 4; p++) {
        expect(r.hand(p), isNot(contains(phantom)));
      }
    });

    test('zählt als eins bis drei', () {
      final s = KroneSituation();
      Set<int> sizes(List<Card> cards) =>
          {for (final p in s.readings(cards)) p.size};
      expect(sizes([phantom]), {1, 2, 3});
      expect(sizes([phantom, seventhSense]), {2, 3, 4});
    });

    test('geht nach dem Ausspielen an den Spieler davor', () {
      final r = haunted();
      r.answer(0, [0]);
      r.lay(0, [phantom], size: 3);
      idle(r);
      expect(r.hand(3), contains(phantom));
      expect(casts(r, KroneAbility.phantom).last.player, 3);
      expect(r.spent, isNot(contains(phantom)));
    });

    test('geht weiter, wenn seine Zeit um ist', () {
      final r = seeded(
        (s) => haunted(seed: s)..answer(0, [0]),
        (r) => casts(r, KroneAbility.phantom).single.roll == 1,
      );
      r.lay(0, [c('♠3')]);
      idle(r);
      expect(r.hand(3), contains(phantom));
    });
  });

  test('Siebter Sinn: zweimal sieben höher, dann eine Sperre', () {
    final r = newRound([
      [seventhSense, ...cs('♠3 ♥5 ♦3 ♣3 ♦2')],
      cs('♠4 ♥7 ♥8 ♥9'),
      cs('♦7 ♦8 ♦9'),
      cs('♣7 ♣8 ♣9'),
    ]);
    r.lay(0, [seventhSense]);
    idle(r);
    expect(r.uses[seventhSense], 2);
    r.lay(0, [c('♠3')], rank: Rank.ten);
    expect(r.uses[seventhSense], 1);
    expect(r.events.whereType<KronePlayed>().last.rank, Rank.ten);
    idle(r);
    r.lay(0, [c('♦3')], rank: Rank.three);
    r.lay(1, [c('♠4')]);
    idle(r);
    r.lay(1, [c('♥7')]);
    r.lay(2, [c('♦8')]);
    r.pass(3);
    r.lay(0, [c('♥5')], rank: Rank.queen);
    expect(r.laidBy(0), isEmpty);
    expect(r.lockedFor(2), 1);
    expect(r.lockedFor(1), 0);
    // Höher als eine 2 geht es nicht.
    final sense = KroneSituation(sense: seventhSense);
    expect(
      sense.readings([c('♣A')]).map((p) => p.rank),
      unorderedEquals([Rank.ace, Rank.two]),
    );
    expect(sense.readings([c('♦2')]).map((p) => p.rank), [Rank.two]);
  });

  group('Namenloser', () {
    KroneRound masks({int seed = 1}) => newRound(
          [
            [nameless, ...cs('♠3 ♥3 ♦3')],
            cs('♠4 ♥4 ♦4'),
            cs('♠5 ♥5 ♦5'),
            cs('♠6 ♥6 ♦6'),
          ],
          seed: seed,
        );

    test('Jeder zieht verdeckt und darf einmal neu ziehen', () {
      final r = masks();
      final drawn = <KroneAbility>{};
      for (var p = 0; p < 4; p++) {
        expect(r.toMove, p);
        expect(r.question!.ability, KroneAbility.nameless);
        drawn.add(KroneAbility.values[r.question!.options.single.single]);
        r.answer(p, p == 2 ? [0] : []);
      }
      expect(drawn, hasLength(4));
      expect(kroneMasks, hasLength(29));
      expect(drawn.difference(kroneMasks.toSet()), isEmpty);
      final now = {
        for (var p = 0; p < 4; p++) r.situation(p).swapped[nameless],
      };
      expect(now, hasLength(4));
      expect(drawn.difference(now.cast()), hasLength(1));
    });

    /// Eine Runde, in der er bei Platz 0 [ability] ist.
    KroneRound as(KroneAbility ability) {
      final r = seeded(
        (seed) => masks(seed: seed),
        (r) => r.question!.options.single.single == ability.index,
      );
      for (var p = 0; p < 4; p++) {
        r.answer(p, []);
      }
      return r;
    }

    test('kann, was man gezogen hat, und danach würfeln die anderen', () {
      final r = as(KroneAbility.jailer);
      r.lay(0, [nameless]);
      expect(r.question!.ability, KroneAbility.jailer);
      r.choose([1]);
      expect(r.lockedFor(1), greaterThan(0));
      idle(r);
      final contest = r.events.whereType<KroneContest>().first;
      expect(contest.rolls.keys, [1, 2, 3]);
      final heir = [
        for (var p = 0; p < 4; p++)
          if (r.hand(p).contains(nameless)) p,
      ].single;
      expect(heir, isNot(0));
      expect(r.spent, isNot(contains(nameless)));
    });

    test('bleibt er liegen, wird erst danach gewürfelt', () {
      final r = as(KroneAbility.stringPuller);
      r.lay(0, [nameless]);
      idle(r);
      expect(r.laidBy(0), [nameless]);
      expect(r.situation(2).swapped[nameless], KroneAbility.stringPuller);
      expect(r.events.whereType<KroneContest>(), isEmpty);
    });

    test('Als Gelehrter kommt er zurück, ohne dass jemand würfelt', () {
      final scholar = c('♠K', pack: 6);
      final spy = c('♥D', pack: 4);
      final r = seeded(
        (seed) => newRound(
          [
            [nameless, spy, thief, ...cs('♠3 ♥3')],
            [scholar, ...cs('♠4 ♥4 ♦4')],
            cs('♠5 ♥5 ♦5 ♣5'),
            cs('♠6 ♥6 ♦6 ♣6'),
          ],
          seed: seed,
        ),
        (r) => r.question!.options.single.single == KroneAbility.shifter.index,
      );
      for (var p = 0; p < 4; p++) {
        r.answer(p, []);
      }
      r
        ..lay(0, [c('♠3')])
        ..lay(1, [scholar]);
      idle(r);
      r
        ..lay(1, [c('♠4')])
        ..pass(2)
        ..pass(3)
        ..lay(0, [nameless], as: scholar);
      idle(r);
      expect(r.laidBy(0), [nameless]);
      for (final lesson in [spy, thief]) {
        r.lay(0, [lesson]);
        expect(r.question!.ability, KroneAbility.scholar);
        r.answer(0, [r.question!.options.length - 1]);
        idle(r);
      }
      expect(r.hand(0), contains(nameless));
      expect(r.events.whereType<KroneContest>(), isEmpty);
      // Erst nach dem zweiten Mal geht er weiter.
      r.lay(0, [nameless]);
      idle(r);
      expect(r.hand(0), isNot(contains(nameless)));
      expect(r.events.whereType<KroneContest>(), hasLength(1));
    });

    test('Als Basilisk wirkt er wie dieser', () {
      final r = as(KroneAbility.basilisk);
      r.lay(0, [nameless]);
      expect([
        for (final p in [1, 2, 3]) r.lockedFor(p)
      ], [
        2,
        2,
        2
      ]);
      expect(r.events.whereType<KroneContest>(), hasLength(1));
      expect(r.hand(0), hasLength(3));
    });

    test('Als Verlies liegt er als Ort', () {
      final r = as(KroneAbility.dungeon);
      r.lay(0, [nameless]);
      idle(r);
      expect(r.laidBy(0), [nameless]);
      expect(r.hasPlace(0), isTrue);
    });

    test('Als Piratenschatz hilft er heimlich', () {
      final r = as(KroneAbility.pirateTreasure);
      expect(r.laidBy(0), isEmpty);
      expect(
        r.situation(0).readings([c('♠3')]).map((p) => (p.rank, p.size)),
        unorderedEquals([(Rank.four, 1), (Rank.four, 2)]),
      );
      expect(r.situation(1).shift, 0);
      r.lay(0, [nameless]);
      expect(status(r, 0, KroneMark.lowered), isNotNull);
    });
  });
}
