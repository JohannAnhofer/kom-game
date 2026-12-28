import 'package:krone_core/krone_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

Card s(String name) => c(name, pack: 7);
final lookout = s('♥B');
final boatswain = s('♦B');
final gunner = s('♣B');
final anchorWatch = s('♠B');
final shipRat = s('♥D');
final dinghy = s('♦D');
final navigator = s('♣D');
final captain = s('♠D');
final letterOfMarque = s('♥K');
final mutineer = s('♦K');
final seaDog = s('♣K');
final ricochet = s('♠K');
final giantPirate = kroneDeck[330 + 52];
final treasure = kroneDeck[330 + 53];
final blackSpot = kroneDeck[330 + 54];
final tiltyard = c('♥B', pack: 6);
final fairyGrove = c('♦B', pack: 6);
final barracks = c('♠B', pack: 6);
final figurehead = c('♣D', pack: 2);
final runeShield = c('♣K', pack: 5);
final banSeal = c('♠K', pack: 5);
final stringPuller = kroneDeck[165 + 54];
final fence = c('♠K', pack: 4);

/// Alle passen, bis der Stich vorbei ist oder jemand gefragt wird.
void finish(KroneRound r) {
  while (r.toBeat != null && r.question == null) {
    r.pass(r.toMove!);
  }
}

/// Lehnt alles ab und passt, bis neu angespielt wird.
void idle(KroneRound r) {
  while (r.toBeat != null || r.question != null) {
    r.question != null ? r.answer(r.toMove!, []) : r.pass(r.toMove!);
  }
}

void main() {
  final low = cs('♦3 ♦4 ♦5 ♦6');
  List<(Rank, int)> as(KroneRound r, int player, List<Card> cards) => [
        for (final p in r.situation(player).readings(cards)) (p.rank, p.size),
      ];
  T last<T extends KroneEvent>(KroneRound r) => r.events.whereType<T>().last;

  group('Piratenschatz', () {
    test('liegt offen da: Karten sind höher und zählen als eine mehr', () {
      final r = newRound([
        [treasure, c('♠5'), ...low],
        low,
        low,
        low,
      ]);
      expect(r.laidBy(0), [treasure]);
      expect(r.uses[treasure], 2);
      expect(as(r, 0, [c('♠5')]), [(Rank.six, 1), (Rank.six, 2)]);
      // Ihn selbst stärkt er nicht.
      expect(as(r, 0, [treasure]), [(Rank.joker, 1)]);
    });

    test('geht nach zwei Runden weiter und bleibt dort wieder zwei', () {
      final r = newRound([
        [treasure, ...cs('♠5 ♠6 ♠7 ♠8 ♠9')],
        low,
        low,
        low,
      ]);
      playTrick(r, 0, c('♠5'));
      expect(r.laidBy(0), [treasure]);
      expect(r.uses[treasure], 1);
      playTrick(r, 0, c('♠6'));
      expect(r.laidBy(1), [treasure]);
      expect(last<KroneHanded>(r).ability, KroneAbility.pirateTreasure);
      playTrick(r, 0, c('♠7'));
      expect(r.laidBy(1), [treasure]);
      playTrick(r, 0, c('♠8'));
      expect(r.laidBy(2), [treasure]);
    });

    test('Wer nur noch ihn hat, ist fertig, wenn er weitergeht', () {
      final r = newRound([
        [...cs('♠5 ♠6 ♠7 ♠8')],
        [treasure, c('♦3')],
        low,
        low,
      ])
        ..lay(0, [c('♠5')])
        ..pass(1);
      finish(r);
      r.lay(0, [c('♠6')]);
      finish(r);
      expect(r.hand(2), contains(treasure));
      expect(r.hand(1), [c('♦3')]);
    });

    test('Ausgespielt verflucht er: um zwei niedriger', () {
      final r = newRound([
        [treasure, c('♠9'), ...low],
        low,
        low,
        low,
      ])
        ..lay(0, [treasure]);
      final cast = last<KroneCast>(r);
      expect(cast.ability, KroneAbility.pirateTreasure);
      expect(cast.rounds, cast.roll);
      finish(r);
      expect(as(r, 0, [c('♠9')]), [(Rank.seven, 1)]);
    });
  });

  group('Piraten', () {
    test('stehlen ihn aus der Hand und bleiben liegen', () {
      final r = newRound([
        [gunner, c('♠5'), ...low],
        [treasure, ...low],
        low,
        low,
      ])
        ..lay(0, [gunner]);
      expect(r.question!.ability, KroneAbility.gunner);
      expect(r.question!.to, 1);
      r.answer(0, [0]);
      expect(r.laidBy(0), unorderedEquals([gunner, treasure]));
      expect(r.hand(1), low);
      finish(r);
      expect(as(r, 0, [c('♠5')]), [(Rank.seven, 1), (Rank.seven, 2)]);
    });

    test('holen ihn auch aus dem Stapel, und er wirkt wieder', () {
      final r = newRound([
        [treasure, ...cs('♠5 ♠6')],
        [boatswain, ...cs('♥5 ♥6 ♥7')],
        low,
        low,
      ])
        ..lay(0, [treasure]);
      finish(r);
      expect(r.toMove, 0);
      r
        ..lay(0, [c('♠5')])
        ..lay(1, [boatswain])
        ..answer(1, [0]);
      expect(r.hand(1), contains(treasure));
      finish(r);
      expect(r.toMove, 1);
      expect(
        as(r, 1, [c('♥5')]),
        [(Rank.six, 1), (Rank.six, 2), (Rank.six, 3)],
      );
    });

    test('Mehrere zugleich gelten alle als Diebe', () {
      final r = newRound([
        [gunner, boatswain, c('♠5'), ...low],
        [treasure, ...low],
        low,
        low,
      ])
        ..lay(0, [gunner, boatswain])
        ..answer(0, [0]);
      expect(r.question, isNull);
      expect(r.laidBy(0), unorderedEquals([gunner, boatswain, treasure]));
    });

    test('Wer ihn schon hat, hat nichts davon', () {
      final r = newRound([
        [gunner, treasure, ...low],
        low,
        low,
        low,
      ])
        ..lay(0, [gunner]);
      expect(r.question, isNull);
      expect(r.laidBy(0), [treasure]);
    });

    test('Ausguck: Niemand kann ihn mehr stehlen', () {
      final r = newRound([
        [lookout, c('♠3'), ...low],
        [treasure, gunner, ...low],
        [captain, ...low],
        low,
      ])
        ..lay(0, [lookout])
        ..answer(0, [0]);
      finish(r);
      r
        ..lay(0, [c('♠3')])
        ..lay(1, [gunner]);
      expect(r.question, isNull);
      r.lay(2, [captain]);
      expect(r.question, isNull);
      expect(r.laidBy(0), unorderedEquals([lookout, treasure]));
    });

    test('Ankerwache: Er bleibt eine Runde länger', () {
      final r = newRound([
        [anchorWatch, ...cs('♠5 ♠6 ♠7 ♠8 ♠9')],
        [treasure, ...low],
        low,
        low,
      ])
        ..lay(0, [anchorWatch])
        ..answer(0, [0]);
      finish(r);
      expect(r.uses[treasure], 3);
      for (final name in ['♠5', '♠6']) {
        playTrick(r, 0, c(name));
        expect(r.hand(0), contains(treasure));
      }
      playTrick(r, 0, c('♠7'));
      expect(r.hand(1), contains(treasure));
    });

    test('Kapitänin: stiehlt ihn, und ein Pirat kommt mit', () {
      final r = newRound([
        [gunner, c('♠5'), anchorWatch, ...low],
        [treasure, ...low],
        [captain, ...low],
        low,
      ])
        ..lay(0, [gunner])
        ..answer(0, [0])
        ..lay(2, [captain])
        ..answer(2, [0]);
      expect(r.question, isNull);
      expect(r.laidBy(0), isEmpty);
      expect(r.laidBy(2), unorderedEquals([gunner, treasure]));
      expect(last<KroneFeat>(r).target, 0);
      // Auf der Hand bleibt ein Pirat, wo er ist.
      expect(r.hand(0), contains(anchorWatch));
    });

    test('Kapitänin: aus dem Stapel, und von mehreren Piraten einen', () {
      final r = newRound([
        [gunner, boatswain, ...low],
        [treasure, captain, ...low],
        low,
        low,
      ])
        ..lay(0, [gunner, boatswain])
        ..answer(0, [0]);
      expect(r.laidBy(0), unorderedEquals([gunner, boatswain, treasure]));
      finish(r);
      r.lay(0, [treasure]);
      finish(r);
      r
        ..lay(0, [c('♦3')])
        ..lay(1, [captain]);
      expect(r.question!.to, isNull);
      r.answer(1, [0]);
      expect(r.question!.cards, unorderedEquals([gunner, boatswain]));
      expect(r.question!.owners, [0, 0]);
      expect(r.question!.optional, isFalse);
      r.choose([boatswain]);
      expect(r.laidBy(0), [gunner]);
      expect(r.laidBy(1), unorderedEquals([boatswain, treasure]));
    });

    test('Die Galionsfigur schützt davor', () {
      final r = newRound([
        [figurehead, c('♠5'), ...low],
        [gunner, ...low],
        low,
        [treasure, ...low],
      ])
        ..lay(0, [figurehead]);
      finish(r);
      r
        ..lay(0, [c('♠5')])
        ..lay(1, [gunner])
        ..answer(1, [0]);
      // Der Schatz ist beim dritten, die Figur beim ersten: Sie hilft nicht.
      expect(r.hand(1), contains(treasure));
    });
  });

  group('Schiffsratte', () {
    test('geht nur allein und kommt einmal zurück, vor der Diebin', () {
      final r = newRound([
        [shipRat, c('♥D'), ...low],
        [thief, ...low],
        low,
        low,
      ]);
      expect(as(r, 0, [shipRat, c('♥D')]), isEmpty);
      expect(r.situation(0).plays(r.hand(0)), isNotEmpty);
      r.lay(0, [shipRat]);
      finish(r);
      expect(r.hand(0), contains(shipRat));
      expect(r.spent, contains(shipRat));
      expect(as(r, 0, [shipRat, c('♥D')]), isEmpty);
      r.lay(0, [shipRat]);
      finish(r);
      expect(r.hand(0), isNot(contains(shipRat)));
    });

    test('kommt auch als letzte Karte zurück', () {
      final r = newRound([
        [shipRat],
        [c('♥K'), ...low],
        low,
        low,
      ])
        ..lay(0, [shipRat]);
      expect(r.hand(0), isEmpty);
      expect(r.hasFinished(0), isFalse);
      finish(r);
      expect(r.hand(0), [shipRat]);
      expect(r.toMove, 0);
      r.lay(0, [shipRat]);
      expect(r.hasFinished(0), isTrue);
    });

    test('Wird sonst jemand fertig, ist die Runde trotzdem nicht vorbei', () {
      final r = newRound([
        [shipRat],
        cs('♥K'),
        cs('♥A'),
        cs('♥2'),
      ])
        ..lay(0, [shipRat])
        ..lay(1, [c('♥K')])
        ..lay(2, [c('♥A')])
        ..lay(3, [c('♥2')]);
      expect(r.isOver, isTrue);
      expect(r.finishOrder, [1, 2, 3, 0]);
    });

    test('Zerstört der Drache ihre Fähigkeit, ist man fertig', () {
      final r = newRound([
        [shipRat],
        [dragon, ...low],
        low,
        low,
      ])
        ..lay(0, [shipRat])
        ..lay(1, [dragon]);
      expect(r.hasFinished(0), isTrue);
    });
  });

  test('Schaluppe: zwei Orte zugleich, beim dritten sucht man aus', () {
    final r = newRound([
      [dinghy, tiltyard, fairyGrove, c('♥K', pack: 6), ...low],
      low,
      low,
      low,
    ])
      ..lay(0, [dinghy]);
    finish(r);
    r.lay(0, [tiltyard]);
    finish(r);
    r.lay(0, [fairyGrove]);
    finish(r);
    expect(r.closed, isEmpty);
    expect(r.situation(0).tilt, 1);
    expect(r.situation(0).aid, 1);
    r.lay(0, [c('♥K', pack: 6)]);
    while (r.toBeat != null) {
      r.question != null ? r.answer(r.toMove!, []) : r.pass(r.toMove!);
    }
    expect(r.question!.ability, KroneAbility.postStation);
    r.answer(0, [0]);
    expect(r.question!.ability, KroneAbility.dinghy);
    r.choose([tiltyard]);
    expect(r.laidBy(0), isNot(contains(tiltyard)));
    expect(r.closed, isEmpty);
    expect(r.situation(0).aid, 1);
  });

  group('Navigatorin', () {
    KroneRound jailed(int seed) => newRound(seed: seed, [
          [jailer, navigator, ...low, ...cs('♠3 ♠4 ♠5 ♠6 ♠7 ♠8')],
          low,
          low,
          low,
        ])
          ..lay(0, [jailer])
          ..choose([2]);

    test('verlängert oder verkürzt eine Sperre um zwei Runden', () {
      final r = jailed(1);
      final rounds = last<KroneJailed>(r).rounds;
      finish(r);
      expect(r.question!.ability, KroneAbility.navigator);
      r.choose([jailer]);
      expect(r.question!.options, [
        [2],
        [-2],
      ]);
      r.answer(0, [0]);
      // Der Stich mit dem Kerkermeister zählt schon als erste Runde.
      expect(r.lockedFor(2), rounds - 1 + 2);
      expect(r.hand(0), isNot(contains(navigator)));
      expect(last<KroneCast>(r).rounds, 2);
    });

    test('Kürzer als gar nicht geht nicht', () {
      for (var seed = 1; seed < 6; seed++) {
        final r = jailed(seed);
        final rounds = last<KroneJailed>(r).rounds;
        finish(r);
        r
          ..choose([jailer])
          ..answer(0, [1]);
        expect(r.lockedFor(2), rounds > 3 ? rounds - 3 : 0);
      }
    });

    test('hält auch den Piratenschatz länger fest', () {
      final r = newRound([
        [navigator, treasure, ...cs('♠3 ♠4 ♠5 ♠6 ♠7 ♠8')],
        low,
        low,
        low,
      ])
        ..lay(0, [c('♠3')]);
      finish(r);
      r
        ..choose([treasure])
        ..answer(0, [0]);
      expect(r.uses[treasure], 3);
    });

    test('Läuft nichts, gibt es auch keine Frage', () {
      final r = newRound([
        [navigator, ...low],
        low,
        low,
        low,
      ])
        ..lay(0, [c('♦3')]);
      finish(r);
      expect(r.question, isNull);
      expect(r.toBeat, isNull);
    });
  });

  group('Kaperbrief', () {
    test('Dagegen helfen weder Runenschild noch Galionsfigur', () {
      final r = newRound([
        [letterOfMarque, jailer, ...cs('♠3 ♠4')],
        [figurehead, ...low],
        [runeShield, ...low],
        low,
      ])
        ..lay(0, [letterOfMarque])
        ..answer(2, []);
      expect(r.laidBy(0), [letterOfMarque]);
      finish(r);
      r.lay(0, [c('♠3')]);
      r.lay(1, [figurehead]);
      while (r.toBeat != null) {
        r.question != null ? r.answer(r.toMove!, []) : r.pass(r.toMove!);
      }
      expect(r.toMove, 1);
      r
        ..lay(1, [c('♦3')])
        ..pass(2)
        ..pass(3)
        ..lay(0, [jailer])
        ..choose([1]);
      expect(r.question, isNull);
      expect(r.lockedFor(1), greaterThan(0));
      // Er ist damit verbraucht.
      expect(r.laidBy(0), isEmpty);
    });
  });

  group('Meuterer', () {
    test('lenkt die genannte Karte, sobald sie jemand ausspielt', () {
      final r = newRound([
        [mutineer, ...cs('♠3 ♠4')],
        [jailer, ...low],
        low,
        low,
      ])
        ..lay(0, [mutineer])
        ..choose([jailer]);
      finish(r);
      r
        ..lay(0, [c('♠3')])
        ..lay(1, [jailer]);
      expect(r.question!.player, 0);
      expect(r.question!.on, 1);
      expect(last<KroneFeat>(r).ability, KroneAbility.mutineer);
      r.choose([3]);
      expect(last<KroneJailed>(r).target, 3);
      expect(r.laidBy(0), isEmpty);
    });

    test('Beim Bannsiegel bleibt er verschont', () {
      final r = newRound([
        [mutineer, ...cs('♠3 ♠4')],
        [banSeal, ...low],
        low,
        low,
      ])
        ..lay(0, [mutineer])
        ..choose([banSeal]);
      finish(r);
      r
        ..lay(0, [c('♠3')])
        ..lay(1, [banSeal])
        ..answer(0, [r.question!.options.indexWhere((o) => o.single == 1)]);
      expect(r.situation(0).sealed, isEmpty);
      expect(r.situation(2).sealed, isNotEmpty);
    });

    test('Ohne Karten ist es vorbei', () {
      final r = newRound([
        [mutineer, c('♠3')],
        [jailer, ...low],
        low,
        low,
      ])
        ..lay(0, [mutineer])
        ..choose([jailer]);
      finish(r);
      r.lay(0, [c('♠3')]);
      expect(r.laidBy(0), isEmpty);
    });

    test('Den Hehler lenkt er am Ende des Stichs', () {
      final r = newRound([
        [mutineer, ...cs('♠3 ♠4')],
        [fence, ...low],
        low,
        low,
      ])
        ..lay(0, [mutineer])
        ..choose([fence]);
      finish(r);
      r
        ..lay(0, [c('♠3')])
        ..lay(1, [fence]);
      finish(r);
      expect(r.question!.ability, KroneAbility.fence);
      expect(r.question!.player, 0);
    });
  });

  group('Seebär', () {
    /// Der Kerkermeister hat Platz 0 gesperrt, vor dem der Seebär liegt.
    KroneRound jailed() {
      final r = newRound([
        [seaDog, ...cs('♠9 ♠8 ♠7')],
        [jailer, guard, ...cs('♥3 ♥4 ♥5')],
        low,
        low,
      ])
        ..lay(0, [seaDog])
        ..lay(1, [jailer])
        ..choose([0]);
      finish(r);
      return r;
    }

    test('Zu Beginn des eigenen Zuges hilft er gegen eine Sperre', () {
      final r = jailed();
      expect(r.laidBy(0), [seaDog]);
      expect(r.lockedFor(0), greaterThan(0));
      expect(r.question, isNull);
      r
        ..lay(1, [c('♥3')])
        ..pass(2)
        ..pass(3);
      expect(r.question!.ability, KroneAbility.seaDog);
      expect(r.question!.options, [
        [1],
      ]);
      r.answer(0, [0]);
      expect(r.toMove, 0);
      expect(r.laidBy(0), isEmpty);
      r.lay(0, [c('♠9')]);
      expect(last<KronePlayed>(r).player, 0);
    });

    test('Behält man ihn, fragt er erst im nächsten Stich wieder', () {
      final r = jailed()
        ..lay(1, [c('♥3')])
        ..pass(2)
        ..pass(3)
        ..answer(0, []);
      expect(lockedOut(r), [0]);
      expect(r.laidBy(0), [seaDog]);
      expect(r.question, isNull);
      r
        ..lay(1, [c('♥4')])
        ..pass(2)
        ..pass(3);
      expect(r.question!.ability, KroneAbility.seaDog);
    });

    test('hilft nicht gegen die Wächterin', () {
      final r = newRound([
        [c('♠3'), ...low],
        [guard, ...low],
        [seaDog, ...cs('♠A ♠8 ♠7')],
        cs('♥2 ♥3 ♥4 ♥K'),
      ])
        ..lay(0, [c('♠3')])
        ..pass(1)
        ..lay(2, [seaDog])
        ..lay(3, [c('♥2')]);
      finish(r);
      r
        ..lay(3, [c('♥3')])
        ..pass(0)
        ..lay(1, [guard]);
      // Er könnte nichts legen, also fragt auch niemand.
      expect(last<KroneTrickWon>(r).player, 1);
      expect(r.laidBy(2), [seaDog]);
      r.lay(1, [c('♦3')]);
      expect(r.question!.ability, KroneAbility.seaDog);
      r
        ..answer(2, [0])
        ..lay(2, [c('♠7')]);
      expect(last<KronePlayed>(r).player, 2);
    });

    test('hilft, wenn die Jägerin einen überspringt', () {
      final r = newRound([
        [seaDog, ...cs('♠A ♠8 ♠3')],
        [c('♥2'), ...low],
        [huntress, ...cs('♥3 ♥4 ♥5')],
        low,
      ])
        ..lay(0, [seaDog])
        ..lay(1, [c('♥2')]);
      finish(r);
      r
        ..lay(1, [c('♦3')])
        ..lay(2, [huntress])
        ..choose([0]);
      expect(r.question!.ability, KroneAbility.seaDog);
      expect(r.question!.player, 0);
      r
        ..answer(0, [0])
        ..lay(0, [c('♠A')]);
      expect(last<KronePlayed>(r).player, 0);
    });

    test('Schutzkarten der anderen gelten weiter', () {
      final r = newRound([
        // Der Schatz ist im dritten Stich beim nächsten.
        [seaDog, gunner, treasure, ...cs('♠3 ♠8')],
        [figurehead, ...low],
        cs('♥3 ♥4 ♥5'),
        low,
      ])
        ..lay(0, [seaDog]);
      finish(r);
      r
        ..answer(0, [])
        ..lay(0, [c('♠3')])
        ..lay(1, [figurehead]);
      while (r.toBeat != null) {
        r.question != null ? r.answer(r.toMove!, []) : r.pass(r.toMove!);
      }
      expect(r.laidBy(1), contains(figurehead));
      r.lay(1, [c('♦3')]);
      while (r.toMove != 0) {
        r.pass(r.toMove!);
      }
      expect(r.question!.ability, KroneAbility.seaDog);
      r
        ..answer(0, [0])
        ..lay(0, [gunner])
        ..answer(0, [0]);
      expect(r.question!.ability, KroneAbility.figurehead);
      expect(r.question!.player, 1);
      r.answer(1, [0]);
      expect(r.hand(1), contains(treasure));
    });

    test('Auch ohne Störung wird gefragt, vor dem Anspielen', () {
      final r = newRound([
        [seaDog, ...cs('♠9 ♠8 ♠7')],
        low,
        low,
        low,
      ])
        ..lay(0, [seaDog]);
      finish(r);
      expect(r.question!.options, [
        [0],
      ]);
      r.answer(0, []);
      expect(r.toMove, 0);
      expect(r.question, isNull);
    });
  });

  test('Seebär: Es zählt, was auf den Karten steht', () {
    final beat = KronePlayed(1, [c('♠7')], rank: Rank.king);
    final now = KroneSituation(toBeat: beat);
    final free = KroneSituation(toBeat: beat, bare: Rank.seven);
    expect(now.readings([c('♥8')]), isEmpty);
    expect(free.readings([c('♥8')]), hasLength(1));
    expect(free.readings([c('♥7')]), isEmpty);
    // Eine Wächterin bleibt unüberstechbar.
    final guarded = KroneSituation(
      toBeat: KronePlayed(1, [c('♠7')], rank: Rank.seven, unbeatable: true),
      bare: Rank.seven,
    );
    expect(guarded.readings([c('♥8')]), isEmpty);
  });

  group('Querschläger', () {
    test('wendet eine Fähigkeit gegen den, der sie nutzt', () {
      final r = newRound([
        [ricochet, ...cs('♠3 ♠4')],
        [jailer, ...low],
        low,
        low,
      ])
        ..lay(0, [ricochet])
        ..lay(1, [jailer])
        ..choose([2]);
      expect(r.question!.ability, KroneAbility.ricochet);
      expect(r.question!.to, 1);
      expect(r.question!.cause, KroneAbility.jailer);
      r.answer(0, [0]);
      expect(r.laidBy(0), isEmpty);
      expect(last<KroneJailed>(r).player, 0);
      expect(last<KroneJailed>(r).target, 1);
    });

    test('Jeden fragt er nur einmal', () {
      final r = newRound([
        [ricochet, ...cs('♠3 ♠4 ♠5')],
        [jailer, c('♠D', pack: 3), ...low],
        low,
        low,
      ])
        ..lay(0, [ricochet])
        ..lay(1, [c('♠D', pack: 3), jailer].sublist(1))
        ..choose([2])
        ..answer(0, []);
      expect(last<KroneJailed>(r).target, 2);
      finish(r);
      r
        ..lay(1, [c('♠D', pack: 3)])
        ..choose([0]);
      expect(r.question?.ability, isNot(KroneAbility.ricochet));
    });

    test('Der Zöllner bringt dann seine höchste Karte ein', () {
      final r = newRound([
        [ricochet, ...cs('♠3 ♠4')],
        [collector, c('♥2'), ...cs('♦3 ♦4')],
        [c('♣2'), ...low],
        low,
      ])
        ..lay(0, [ricochet]);
      r.lay(1, [c('♥2')]);
      finish(r);
      expect(r.question!.ability, KroneAbility.collector);
      r
        ..choose([2])
        ..answer(0, [0]);
      // Seine höchste außer dem Zöllner ist jetzt die Vier.
      expect(r.hand(0), contains(c('♦4')));
      expect(r.hand(1), contains(collector));
      expect(r.spent, contains(collector));
      expect(r.hand(2), contains(c('♣2')));
    });
  });

  group('Riesenpirat', () {
    test('sticht wie der Riese beliebig viele, höher muss er sein', () {
      final beat = KronePlayed(1, cs('♠7 ♥7 ♦7'));
      final now = KroneSituation(toBeat: beat);
      expect(
        [
          for (final p in now.readings([giantPirate])) (p.rank, p.size)
        ],
        [(Rank.joker, 3)],
      );
    });

    test('kann nichts mehr, sobald der Riese so genutzt wurde', () {
      final r = newRound([
        [...cs('♠7 ♥7 ♠3'), ...low],
        [giant, ...low],
        [giantPirate, ...low],
        low,
      ])
        ..lay(0, cs('♠7 ♥7'));
      expect(as(r, 2, [giantPirate]), [(Rank.joker, 2)]);
      r.lay(1, [giant]);
      expect(r.spent, containsAll([giant, giantPirate]));
      // Gegen das Königspaar kommt damit niemand mehr an.
      expect(r.toBeat, isNull);
    });
  });

  test('Schwarzer Fleck: Der nächste Stichgewinn kostet das Ausspielen', () {
    final r = newRound([
      [blackSpot, ...cs('♠3 ♠4 ♠5')],
      cs('♥7 ♥8 ♥9'),
      low,
      low,
    ])
      ..lay(0, [blackSpot])
      ..choose([1]);
    expect(r.laidBy(1), [blackSpot]);
    finish(r);
    r
      ..lay(0, [c('♠3')])
      ..lay(1, [c('♥7')]);
    finish(r);
    expect(r.laidBy(1), isEmpty);
    expect(r.lockedFor(1), 1);
    // Der ihn gelegt hat, spielt an.
    expect(r.toMove, 0);
    r.lay(0, [c('♠4')]);
    finish(r);
    expect(r.lockedFor(1), 0);
  });
}
