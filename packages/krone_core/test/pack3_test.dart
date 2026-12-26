import 'package:krone_core/krone_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

Card d(String name) => c(name, pack: 3);
final sleeper = d('♥D');
final alchemist = d('♦D');
final hermit = d('♣D');
final poisoner = d('♠D');
final smith = d('♥K');
final frostKing = d('♦K');
final mimic = d('♣K');
final knight = d('♠K');
final mermaid = kroneDeck[110 + 52];
final ember = kroneDeck[110 + 53];
final glutton = kroneDeck[110 + 54];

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

  test('je zwei Bergwichte erhöhen, einer kann doppelt zählen', () {
    final lead = KroneSituation();
    final [one, two, three, four] = [d('♠B'), d('♥B'), d('♦B'), d('♣B')];
    expect(as(lead, [one]), [(Rank.jack, 1), (Rank.jack, 2)]);
    expect(as(lead, [one, two]), [(Rank.queen, 2), (Rank.jack, 3)]);
    expect(as(lead, [one, two, three]), [(Rank.queen, 3), (Rank.queen, 4)]);
    expect(
      as(lead, [one, two, three, four]),
      [(Rank.king, 4), (Rank.queen, 5)],
    );
    expect(as(lead, [one, c('♠B')]), [(Rank.jack, 2), (Rank.jack, 3)]);
  });

  test('Schlafmütze: sperrt den, der sie ausspielt', () {
    final r = newRound([
      [sleeper, ...cs('♠3 ♥3')],
      cs('♠5 ♥5'),
      cs('♦5 ♣5'),
      cs('♦6 ♣6'),
    ])
      ..lay(0, [sleeper]);
    final jailed = r.events.whereType<KroneJailed>().single;
    expect((jailed.player, jailed.target), (0, 0));
    expect(jailed.ability, KroneAbility.sleeper);
    expect(jailed.roll, inInclusiveRange(1, 4));
    expect(r.lockedFor(0), jailed.roll);
    expect(r.toMove, 1);
  });

  test(
      'Schlafmütze als letzte Karte: Der Platz ist erst nach der Sperre sicher',
      () {
    final r = newRound([
      [sleeper],
      cs('♠5 ♥5 ♠3 ♥3 ♠6 ♥6 ♠7 ♥7'),
      cs('♦5 ♣5 ♦3 ♣3 ♦6 ♣6 ♦7 ♣7'),
      cs('♠8 ♥8 ♦8 ♣8 ♠9 ♥9 ♦9 ♣9'),
    ])
      ..lay(0, [sleeper]);
    expect(r.finishOrder, isEmpty);
    final roll = r.events.whereType<KroneJailed>().single.roll;
    for (var i = 0; i < roll; i++) {
      expect(r.finishOrder, isEmpty);
      playTrick(r, r.toMove!, r.hand(r.toMove!).last);
    }
    expect(r.finishOrder, [0]);
  });

  test('Alchemistin: Die nächste Fähigkeit wirkt doppelt', () {
    final r = newRound([
      [alchemist, huntress, ...cs('♠3 ♥3')],
      cs('♠5 ♥5'),
      cs('♦5 ♣5'),
      cs('♦A ♣A ♦6'),
    ])
      ..lay(0, [alchemist]);
    expect(r.laidBy(0), isEmpty);
    _backTo(r, 0);
    expect(r.laidBy(0), [alchemist]);
    r
      ..lay(0, [huntress])
      ..choose([1]);
    expect(r.lockedFor(1), 2);
    expect(r.laidBy(0), isEmpty);
    expect(r.events.whereType<KroneGone>().single.card, alchemist);
  });

  group('Alchemistin verdoppelt', () {
    /// Platz 0 hat sie nach dem ersten Stich vor sich liegen.
    KroneRound start(List<Card> own, List<Card> next, [List<Card>? third]) {
      final r = newRound([
        [alchemist, ...own, ...cs('♠3 ♥3')],
        next,
        third ?? cs('♦5 ♣5'),
        cs('♦6 ♣6 ♦7'),
      ])
        ..lay(0, [alchemist]);
      _backTo(r, 0);
      expect(r.laidBy(0), [alchemist]);
      return r;
    }

    test('den Zöllner: die zwei höchsten Karten', () {
      final r = start([collector], cs('♠4 ♠B ♥9 ♠8'))..choose([1]);
      expect(r.hand(0), containsAll(cs('♠B ♥9')));
      expect(r.hand(1), unorderedEquals([collector, ...cs('♠4 ♠8')]));
      expect(r.events.whereType<KroneDemanded>().single.count, 2);
      expect(r.laidBy(0), isEmpty);
    });

    test('den Raubritter: zwei Karten fordern', () {
      final r = start([knight], cs('♠4 ♠B ♥9 ♠8'))..choose([1]);
      expect(r.question!.limit, 2);
      r.choose([
        for (final name in ['♠B', '♥9'])
          r.question!.cards.firstWhere((c) => '$c' == name),
      ]);
      expect(r.events.whereType<KroneClaimed>().map((e) => e.hit), [
        true,
        true,
      ]);
      expect(r.hand(0), containsAll(cs('♠B ♥9')));
      expect(r.hand(1), unorderedEquals([knight, ...cs('♠4 ♠8')]));
      expect(r.laidBy(0), isEmpty);
    });

    test('den Raubritter nur, wenn die Forderung etwas bringt', () {
      for (final wanted in [
        ['♠B'],
        ['♦5', '♦6'],
      ]) {
        final r = start([knight], cs('♠4 ♠B ♥9 ♠8'))..choose([1]);
        r.choose([
          for (final name in wanted)
            r.question!.cards.firstWhere((c) => '$c' == name),
        ]);
        expect(r.laidBy(0), [alchemist]);
      }
    });

    test('den Vielfraß: Jeder legt beide Karten ab', () {
      final r = start([glutton], cs('♠4 ♠B ♥9 ♠8'))..lay(0, [glutton]);
      // Platz 3 hat zwei gleich hohe Karten und sucht eine davon aus.
      expect(r.toMove, 3);
      r.answer(3, [0]);
      expect(r.hand(1), unorderedEquals(cs('♠4 ♠8')));
      expect(r.hand(2), isEmpty);
      expect(r.hand(3), hasLength(1));
      expect(
        r.events.whereType<KroneGone>().single.doubled,
        KroneAbility.glutton,
      );
    });

    test('den Räuberhauptmann: bis zu zwei von jedem', () {
      final robber = kroneDeck[55 + 52];
      final r = start([robber], cs('♠B ♥B ♦B ♠4'), cs('♦B ♣B ♣5'))
        ..lay(0, [robber]);
      expect(r.question!.cards, hasLength(5));
      expect(r.question!.limit, 2);
      expect(r.question!.allows([0, 1, 3, 4]), isTrue);
      expect(r.question!.allows([0, 1, 2, 3]), isFalse);
      expect(r.question!.allows([0, 1, 2]), isTrue);
    });

    test('den Wirbelsturm: sechs Karten von jedem', () {
      final whirlwind = kroneDeck[55 + 53];
      final r = start(
        [whirlwind, ...cs('♠7 ♥7 ♦7 ♠8 ♥8')],
        cs('♠B ♥B ♦B ♣B ♠9 ♠4'),
      )..lay(0, [whirlwind]);
      expect((r.toMove, r.question!.count), (0, 6));
      r.answer(0, [0, 1, 2, 3, 4, 5]);
      expect(r.question!.cards, hasLength(10));
    });

    test('den Puppenspieler: zwei Stiche lang', () {
      final puppeteer = kroneDeck[55 + 54];
      final r = start([puppeteer], cs('♠4 ♠B ♥9 ♠8'))
        ..lay(0, [puppeteer])
        ..choose([1]);
      expect(r.events.whereType<KronePuppet>().single.tricks, 2);
      _backTo(r, 0);
      expect(r.question, isNull);
      r.lay(0, cs('♠3'));
      expect((r.toMove, r.question!.on), (0, 1));
      r.choose([c('♠B')]);
      while (r.toBeat != null) {
        r.pass(r.toMove!);
      }
      // Den dritten Stich spielt Platz 1 wieder selbst an.
      expect((r.toMove, r.question), (1, null));
    });

    test('die Fähigkeit, die der Gestaltwandler annimmt', () {
      final r = newRound([
        [alchemist, shifter, ...cs('♠3 ♥3')],
        [judge, ...cs('♠4 ♥4')],
        cs('♦5 ♣5'),
        cs('♦6 ♣6 ♦7'),
      ])
        ..lay(0, [alchemist])
        ..lay(1, [judge])
        ..answer(1, [0]);
      while (r.toBeat != null) {
        r.pass(r.toMove!);
      }
      expect(r.laidBy(0), [alchemist]);
      r.lay(1, cs('♠4'));
      _backTo(r, 0);
      r
        ..lay(0, [shifter], as: judge)
        ..answer(0, [0]);
      final banned = r.events.whereType<KroneBanned>().last;
      expect(banned.rounds, 2 * banned.roll);
      expect(r.laidBy(0), isEmpty);
    });

    test('Würfel: Zur Wahl steht schon die doppelte Dauer', () {
      final r = start([smith], cs('♠4 ♠B ♥9 ♠8'))..lay(0, [smith]);
      final [a, b] = r.events.whereType<KroneThrown>().single.dice;
      int long(int die) => 2 * (die == 1 ? 5 : die);
      if (r.question != null) {
        expect(r.question!.options, [
          [a, long(b)],
          [b, long(a)],
        ]);
        r.answer(0, [0]);
      }
      expect(r.events.whereType<KroneShifted>().single.rounds, long(b));
      expect(
        r.events.whereType<KroneGone>().single.doubled,
        KroneAbility.smith,
      );
    });

    test('nichts, wenn es nichts bringt, und wartet dann weiter', () {
      // Der Wiedergänger wird gestochen und kommt nur selbst zurück.
      final r = start([revenant, jailer], cs('♠A ♠4 ♥4 ♥5 ♠5'))
        ..lay(0, [revenant])
        ..lay(1, cs('♠A'));
      while (r.question == null) {
        r.pass(r.toMove!);
      }
      expect(r.question!.cards, [revenant]);
      r.answer(0, [0]);
      expect(r.hand(0), contains(revenant));
      expect(r.laidBy(0), [alchemist]);
      // Danach wirkt der Kerkermeister doppelt.
      r.lay(1, cs('♠4'));
      _backTo(r, 0);
      r
        ..lay(0, [jailer])
        ..choose([1]);
      final jailed = r.events.whereType<KroneJailed>().single;
      expect(jailed.rounds, 2 * jailed.roll);
      expect(r.laidBy(0), isEmpty);
    });

    test('die Diebin erst, wenn sie zwei Karten nimmt', () {
      for (final count in [1, 2]) {
        final r = start([thief], cs('♠A ♠4 ♥4 ♥5 ♠5'))
          ..lay(0, [thief])
          ..lay(1, cs('♠A'));
        while (r.question == null) {
          r.pass(r.toMove!);
        }
        expect(r.question!.limit, 2);
        r.answer(0, [for (var i = 0; i < count; i++) i]);
        expect(r.laidBy(0), count == 1 ? [alchemist] : isEmpty);
      }
    });

    test('nicht den Totengräber', () {
      final digger = c('♦K', pack: 2);
      final r = start([digger], cs('♠4 ♠B ♥9 ♠8'));
      expect(r.question!.ability, KroneAbility.gravedigger);
      r.choose(cs('♠3'));
      expect(r.laidBy(0), [alchemist]);
    });
  });

  test('Einsiedlerin: zwei Stiche aussetzen, dann ist sie ein Joker', () {
    final r = newRound([
      [hermit, ...cs('♠A ♠3 ♥D ♥4 ♦4')],
      cs('♠5 ♥5 ♦5'),
      cs('♣5 ♠6 ♥6'),
      cs('♦6 ♣6 ♦7'),
    ]);
    playTrick(r, 0, c('♠A'));
    expect(r.question!.ability, KroneAbility.hermit);
    r.answer(0, [0]);
    for (var i = 0; i < 2; i++) {
      expect(r.situation(0).rankOf(hermit), Rank.queen);
      expect(r.toMove, 1);
      r.lay(1, [r.hand(1).first]);
      _backTo(r, 1);
      if (i == 0) expect(r.events.whereType<KroneRisen>(), isEmpty);
    }
    expect(
      r.events.whereType<KroneSatOut>().map((e) => (e.player, e.resting)),
      [(0, true), (0, true)],
    );
    expect(r.events.whereType<KroneRisen>().single.card, hermit);
    final s = r.situation(0);
    expect(s.rankOf(hermit), Rank.joker);
    // Neben ihr sind auch die Damen Joker.
    expect(as(s, [hermit, c('♥D')]), [(Rank.joker, 2)]);
    r.lay(1, cs('♦5'));
    _backTo(r, 0);
    r.lay(0, [hermit]);
    expect(r.events.whereType<KronePlayed>().last.rank, Rank.joker);
  });

  test('Giftmischerin: Der Spieler teilt die Würfel in Stärke und Dauer', () {
    KroneRound? r;
    for (var seed = 0; r?.question?.ask != KroneAsk.option; seed++) {
      r = newRound([
        [poisoner, ...cs('♠3 ♥3')],
        cs('♠A ♥5'),
        cs('♦5 ♣5'),
        cs('♦6 ♣6'),
      ], seed: seed)
        ..lay(0, [poisoner])
        ..choose([1]);
    }
    final [x, y] = r!.events.whereType<KroneThrown>().single.dice;
    expect(r.question!.options, [
      [x, y == 1 ? 5 : y],
      [y, x == 1 ? 5 : x],
    ]);
    r.answer(0, [1]);
    final shifted = r.events.whereType<KroneShifted>().single;
    expect((shifted.target, shifted.amount), (1, -y));
    expect(shifted.rounds, x == 1 ? 5 : x);
    // Er wirkt schon in diesem Stich.
    final status = r.statuses.single;
    expect((status.mark, status.amount), (KroneMark.lowered, y));
  });

  test('Waffenschmied: Die eigenen Karten sind ab der nächsten Runde höher',
      () {
    final r = newRound([
      [smith, ...cs('♠3 ♥3')],
      cs('♠A ♥5'),
      cs('♦5 ♣5'),
      cs('♦6 ♣6'),
    ])
      ..lay(0, [smith]);
    if (r.question != null) r.answer(0, [0]);
    expect(r.situation(0).shift, 0);
    final shifted = r.events.whereType<KroneShifted>().single;
    _backTo(r, 0);
    expect(r.situation(0).shift, shifted.amount);
    r.lay(0, cs('♠3'));
    expect(
      r.events.whereType<KronePlayed>().last.rank.index,
      shifted.amount,
    );
  });

  test('Frostkönig: Einer nach dem anderen ist gesperrt', () {
    final r = newRound([
      [frostKing, ...cs('♠3 ♥3 ♦3 ♣3 ♠4 ♥4 ♦4 ♣4')],
      cs('♠5 ♥5 ♦5 ♣5 ♠6 ♥6 ♦6 ♣6'),
      cs('♠7 ♥7 ♦7 ♣7 ♠8 ♥8 ♦8 ♣8'),
      cs('♠9 ♥9 ♦9 ♣9 ♠10 ♥10 ♦10 ♣10'),
    ])
      ..lay(0, [frostKing]);
    expect(() => r.answer(0, []), illegal);
    r.choose([2]);
    for (var i = 0; i < 9 && !r.isOver; i++) {
      playTrick(r, r.toMove!, r.hand(r.toMove!).first);
    }
    expect(
      [for (final e in r.events.whereType<KroneJailed>()) (e.target, e.rounds)],
      [(2, 2), (3, 2), (0, 1), (1, 2)],
    );
    // Der Gewählte war im selben Stich noch nicht dran.
    expect(lockedOut(r).take(5), [2, 2, 3, 3, 0]);
  });

  group('Nachahmerin', () {
    test('hat die Fähigkeit, die zuletzt genutzt wurde', () {
      final r = newRound([
        cs('♠3 ♥3'),
        [judge, ...cs('♠4 ♥4')],
        [mimic, ...cs('♠A ♥A')],
        cs('♦6 ♣6'),
      ])
        ..lay(0, cs('♠3'))
        ..lay(1, [judge])
        ..choose([a('♠4')]);
      expect(r.lastUsed.map(kroneAbilityOf), [KroneAbility.judge]);
      r.lay(2, cs('♠A'));
      _backTo(r, 2);
      r.play(
        2,
        KronePlay([mimic], rank: Rank.king, size: 1, mimicked: judge),
      );
      expect((r.toMove, r.question!.ability), (2, KroneAbility.judge));
      r.choose([a('♦6')]);
      expect(r.events.whereType<KroneBanned>(), hasLength(2));
      // Sie erneuert sich selbst.
      expect(r.spent, isNot(contains(mimic)));
    });

    test('ist ohne Vorbild ein König wie jeder andere', () {
      expect(as(KroneSituation(), [mimic]), [(Rank.king, 1)]);
      expect(
        as(KroneSituation(lastUsed: [juggler]), [mimic, c('♠5')]),
        [(Rank.five, 2)],
      );
    });
  });

  group('Raubritter', () {
    test('zählt mit den Königen als 2', () {
      final s = KroneSituation();
      expect(as(s, [knight]), [(Rank.king, 1), (Rank.two, 1)]);
      expect(as(s, [knight, c('♠K')]), [(Rank.king, 2), (Rank.two, 2)]);
      expect(as(s, [knight, c('♠2')]), [(Rank.two, 2)]);
      expect(as(s, [knight, c('♠A')]), isEmpty);
    });

    test('fordert eine Karte und geht dafür an den anderen', () {
      final r = newRound([
        [knight, ...cs('♠A ♠3 ♥3')],
        [jailer, ...cs('♠4 ♥4')],
        cs('♦5 ♣5'),
        cs('♦6 ♣6'),
      ]);
      playTrick(r, 0, c('♠A'));
      expect(r.question!.players, [1, 2, 3]);
      r.choose([1]);
      // Zur Wahl steht, was die anderen zusammen haben.
      expect(r.question!.cards, hasLength(7));
      r.choose([jailer]);
      expect(r.events.whereType<KroneClaimed>().single.hit, isTrue);
      expect(r.hand(0), containsAll([jailer]));
      expect(r.hand(1), contains(knight));
      // Einmal geht er noch als 2.
      expect(
        as(r.situation(1), [knight]),
        contains((Rank.two, 1)),
      );
    });

    test('nach einem Wechsel des Besitzers fordert niemand mehr mit ihm', () {
      final r = newRound([
        [collector, ...cs('♠A ♥A ♠3 ♥3')],
        [knight, ...cs('♠4 ♥4')],
        cs('♦5 ♣5'),
        cs('♦6 ♣6'),
      ]);
      playTrick(r, 0, c('♠A'));
      r.choose([1]);
      expect(r.hand(0), contains(knight));
      playTrick(r, 0, c('♥A'));
      expect(r.question, isNull);
      expect(as(r.situation(0), [knight]), contains((Rank.two, 1)));
    });

    test('verliert nach zweimal seine Fähigkeit', () {
      final r = newRound([
        [knight, ...cs('♠A ♥A ♠3 ♥3')],
        cs('♠4 ♥4'),
        cs('♦5 ♣5'),
        cs('♦6 ♣6'),
      ]);
      for (final card in cs('♠A ♥A')) {
        playTrick(r, 0, card);
        r
          ..choose([1])
          ..choose([a('♦5')]);
      }
      expect(r.events.whereType<KroneClaimed>().map((e) => e.hit), [
        false,
        false,
      ]);
      expect(r.hand(0), contains(knight));
      expect(r.spent, contains(knight));
    });
  });

  test('Nixe: sticht Joker, bekommt eine Höhe, und alle müssen stechen', () {
    final r = newRound([
      [jailer, ...cs('♠3 ♥3')],
      [mermaid, ...cs('♠4 ♥4')],
      cs('♠2 ♣5'),
      cs('♦6 ♣6'),
    ])
      ..lay(0, [jailer])
      ..answer(0, [])
      ..lay(1, [mermaid]);
    final options = r.question!.options;
    expect(options, hasLength(12));
    expect(() => r.answer(1, []), illegal);
    r.answer(1, [options.length - 1]);
    expect(r.toBeat!.rank, Rank.ace);
    expect(r.toMove, 2);
    expect(r.situation(2).mustBeat, isTrue);
    expect(() => r.pass(2), illegal);
    r.lay(2, cs('♠2'));
    expect(r.toMove, 2);
  });

  test('Glutgeist: Die anderen ohne Fähigkeiten oder selbst geschützt', () {
    KroneRound start() => newRound([
          [ember, frostKing, ...cs('♠3 ♥3')],
          [goblin, ...cs('♠A ♥A')],
          cs('♦5 ♣5'),
          cs('♦6 ♣6'),
        ], seed: 2)
          ..lay(0, [ember]);
    final r = start()..answer(0, [0]);
    expect(r.statuses.where((s) => s.mark == KroneMark.silenced), isNotEmpty);
    expect(r.situation(1).abilityOf(goblin), isNull);
    expect(r.situation(0).abilityOf(frostKing), KroneAbility.frostKing);
    final safe = start()..answer(0, [1]);
    final roll = safe.events.whereType<KroneEmber>().single.roll;
    expect((safe.statuses.single.player, safe.statuses.single.mark),
        (0, KroneMark.immune));
    expect(safe.statuses.single.rounds, roll);
  });

  test('Vielfraß: jeder zeigt zwei Karten und legt eine ab', () {
    final r = newRound([
      [glutton, ...cs('♠3 ♥3')],
      cs('♠A ♥A ♦A ♠4'),
      cs('♦5 ♣K'),
      cs('♦6'),
    ])
      ..lay(0, [glutton]);
    // Unter gleich hohen wählt, wem sie gehören.
    expect(r.toMove, 1);
    expect(r.question!.cards, unorderedEquals(cs('♠A ♥A ♦A')));
    r.choose(cs('♠A ♦A'));
    expect(r.question!.cards, unorderedEquals(cs('♠A ♦A ♣K ♦5 ♦6')));
    expect(() => r.choose(cs('♠A')), illegal);
    r.choose(cs('♠A ♣K ♦6'));
    expect(r.hand(1), unorderedEquals(cs('♥A ♦A ♠4')));
    expect(r.hand(2), cs('♦5'));
    expect(r.finishOrder, [3]);
  });

  test('jedes Ereignis übersteht die Reise durchs Netz', () {
    final events = <KroneEvent>[
      KronePlayed(1, [mimic], mimicked: judge),
      const KroneHeight(1, Rank.nine),
      const KroneSatOut(1, resting: true),
      const KroneJailed(1, 2, 0, ability: KroneAbility.frostKing, rounds: 2),
      KroneBanned(1, judge, 4, rounds: 8),
      const KroneEmber(1, 3, attack: true, rounds: 6),
      const KroneThrown(1, KroneAbility.smith, [1, 4]),
      const KroneShifted(1, 2, -3, 5),
      const KroneShielded(1, KroneAbility.jailer, 1),
      const KroneBlocked(1, KroneAbility.jailer),
      KroneLaid(1, alchemist),
      KroneGone(1, alchemist),
      KroneGone(1, alchemist, doubled: KroneAbility.thief),
      KroneStripped(1, [judge, jailer]),
      KroneDiscarded(1, KroneAbility.glutton, cs('♠5')),
      KroneHanded(1, 2, 2, cs('♠5 ♠6'), KroneAbility.patron),
      KroneClaimed(1, 2, jailer, hit: true),
      const KroneReseated(1, [1, 0, 3, 2]),
      KronePuppet(1, 2, cs('♠5')),
      KroneRetreat(1, hermit),
      KroneRisen(hermit),
    ];
    for (final e in events) {
      expect(KroneEvent.fromJson(e.toJson()).toJson(), e.toJson());
      if (e is KroneGift || e is KronePuppet) continue;
      expect(e.seenBy(1, 4).seenBy(3, 4).toJson(), e.toJson());
    }
  });
}
