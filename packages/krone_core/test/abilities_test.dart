import 'dart:convert';
import 'dart:math';

import 'package:krone_core/krone_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  final illegal = throwsA(isA<IllegalMoveException>());

  group('was Karten bedeuten', () {
    KroneSituation over(List<Card> cards) =>
        KroneSituation(toBeat: KronePlayed(1, cards));
    List<(Rank, int)> as(KroneSituation s, List<Card> cards) =>
        [for (final r in s.readings(cards)) (r.rank, r.size)];

    test('Kobolde zählen einfach oder doppelt', () {
      final lead = KroneSituation();
      expect(as(lead, [goblin]), [(Rank.jack, 1), (Rank.jack, 2)]);
      expect(as(lead, [goblin, a('♠B')]).map((r) => r.$2), [2, 3, 4]);
      expect(as(lead, [goblin, c('♠B')]).map((r) => r.$2), [2, 3]);
      expect(as(over(cs('♠9 ♥9')), [goblin]), [(Rank.jack, 2)]);
      expect(as(over(cs('♠9')), [goblin, a('♠B')]), isEmpty);
      expect(as(KroneSituation(spent: {goblin}), [goblin]), [(Rank.jack, 1)]);
    });

    test('die Gauklerin passt zu jeder Höhe, aber nicht allein', () {
      final lead = KroneSituation();
      expect(as(lead, [juggler]), [(Rank.queen, 1)]);
      expect(as(lead, [juggler, c('♠3')]), [(Rank.three, 2)]);
      expect(as(lead, [juggler, c('♠3'), c('♠4')]), isEmpty);
      expect(as(over(cs('♠A ♥A')), [juggler, c('♠2')]), [(Rank.two, 2)]);
      expect(as(over(cs('♠A ♥A')), [juggler, dragon]), [(Rank.joker, 2)]);
      expect(as(KroneSituation(spent: {juggler}), [juggler, c('♠3')]), isEmpty);
    });

    test('der Riese sticht allein jede Menge, aber nur niedrigere', () {
      expect(as(over(cs('♠D ♥D ♦D')), [giant]), [(Rank.king, 3)]);
      expect(as(over(cs('♠K ♥K')), [giant]), isEmpty);
      expect(as(over(cs('♠9 ♥9 ♦9')), [giant, c('♠K')]), isEmpty);
    });

    test('nur der Drache sticht Joker, aber auch er nicht die Wächterin', () {
      final joker = over([jailer]);
      expect(as(joker, [shifter]), isEmpty);
      expect(as(joker, [dragon]), [(Rank.joker, 1)]);
      expect(
          as(over([jailer, shifter]), [dragon, c('Joker')]), [(Rank.joker, 2)]);
      final guarded =
          KroneSituation(toBeat: KronePlayed(1, [guard], unbeatable: true));
      expect(as(guarded, [c('♠2')]), isEmpty);
      expect(as(guarded, [giant]), isEmpty);
      expect(as(guarded, [dragon]), isEmpty);
      expect(guarded.needsDragon, isFalse);
      expect(joker.needsDragon, isTrue);
      expect(
        as(KroneSituation(spent: {dragon}, toBeat: joker.toBeat), [dragon]),
        isEmpty,
      );
    });

    test('der Gestaltwandler ist, was schon gespielt wurde', () {
      final events = [
        KronePlayed(0, cs('♠5')),
        KronePlayed(1, cs('♥5')),
        KronePlayed(2, [c('♠D')]),
        KronePlayed(3, [guard]),
        KronePlayed(0, [dragon]),
      ];
      final copyable = kroneCopyable(events);
      expect(copyable, [c('♠5'), guard]);
      final s = KroneSituation(copyable: copyable);
      final readings = s.readings([shifter]);
      expect(
        [for (final r in readings) (r.rank, r.copied)],
        [
          (Rank.joker, null),
          (Rank.five, c('♠5')),
          (Rank.joker, guard),
          (Rank.queen, guard),
        ],
      );
      expect(as(s, [shifter, c('♦5')]), [(Rank.five, 2)]);
      expect(as(s, [shifter, c('♦6')]), isEmpty);
      final asJuggler = KroneSituation(copyable: [juggler]);
      expect(as(asJuggler, [shifter, c('♦6')]), [(Rank.six, 2)]);
    });

    test('verbotene Karten: Zahlen in allen Packs, Bilder nur einmal', () {
      final s = KroneSituation(bans: [a('♠5'), judge]);
      expect(s.isBanned(c('♠5')), isTrue);
      expect(s.isBanned(c('♥5')), isFalse);
      expect(s.isBanned(judge), isTrue);
      expect(s.isBanned(c('♥K')), isFalse);
      expect(s.plays(cs('♠5 ♥5')).map((p) => p.cards), [cs('♥5')]);
    });

    test('die Vorschläge lassen keine spielbare Karte aus', () {
      final random = Random(8);
      final deck = KroneRules(packs: const [1, 2, 3])
          .deck
          .where((c) => c.rank.index >= Rank.ten.index)
          .toList();
      for (var i = 0; i < 3000; i++) {
        final cards = shuffled(deck, random);
        final hand = cards.sublist(0, 7);
        final size = 1 + random.nextInt(3);
        final rank = Rank.values[7 + random.nextInt(7)];
        final s = KroneSituation(
          toBeat: random.nextInt(4) == 0
              ? null
              : KronePlayed(
                  1,
                  cards.sublist(10, 10 + size),
                  rank: rank,
                  unbeatable: random.nextInt(5) == 0,
                ),
          spent: hand.where((_) => random.nextInt(4) == 0).toSet(),
          bans: [if (random.nextBool()) cards[random.nextInt(9)]],
          copyable: kroneCopyable([KronePlayed(1, cards.sublist(20, 24))]),
          lastUsed: random.nextBool()
              ? const []
              : deck
                  .where((c) => random.nextInt(30) == 0)
                  .where((c) =>
                      kroneAbilityOf(c) != KroneAbility.doppelganger &&
                      kroneAbilityOf(c) != null)
                  .toList(),
          risen: hand
              .where((c) => kroneAbilityOf(c) == KroneAbility.vampire)
              .where((_) => random.nextBool())
              .toSet(),
          shift: random.nextInt(3) == 0 ? random.nextInt(9) - 4 : 0,
          dragonOnly: random.nextInt(6) == 0,
          silenced: random.nextInt(8) == 0,
        );
        final possible = <Card>{};
        for (var mask = 1; mask < 1 << hand.length; mask++) {
          final some = [
            for (final (b, c) in hand.indexed)
              if (mask & (1 << b) != 0) c,
          ];
          if (s.readings(some).isNotEmpty) possible.addAll(some);
        }
        final plays = s.plays(hand);
        expect(plays.every(s.allows), isTrue);
        expect(
          {for (final p in plays) ...p.cards},
          possible,
          reason: '$hand über ${s.toBeat?.cards} als ${s.toBeat?.rank}, '
              'verbraucht ${s.spent}, verboten ${s.bans}, '
              'Gestalt ${s.copyable}, nur Drache: ${s.dragonOnly}, '
              'zuletzt ${s.lastUsed}, Joker ${s.risen}, um ${s.shift} höher, '
              'ohne Fähigkeiten: ${s.silenced}',
        );
      }
    });
  });

  test('Jägerin: Übersprungene fehlen im Stich und in der Runde darauf', () {
    final r = newRound([
      [huntress, ...cs('♠3 ♥3 ♦3')],
      cs('♠A ♥A ♠4'),
      cs('♠K ♥K ♠5'),
      cs('♦K ♣K ♠6'),
    ])
      ..lay(0, [huntress]);
    expect(r.question!.players, [1, 2, 3]);
    expect(() => r.pass(0), illegal);
    expect(() => r.answer(0, [0, 1]), illegal);
    expect(() => r.answer(0, [3]), illegal);
    expect(() => r.answer(1, [0]), illegal);
    r.choose([2]);
    expect(r.toMove, 3);
    expect([for (var p = 0; p < 4; p++) r.lockedFor(p)], [0, 1, 1, 0]);
    r.pass(3);
    // In der Runde darauf sind sie gesperrt, danach wieder dabei.
    r.lay(0, cs('♠3'));
    expect(r.toMove, 3);
    expect(lockedOut(r), [1, 2]);
    r.pass(3);
    expect(r.toMove, 0);
    expect(r.lockedFor(1), 0);
    r.lay(0, cs('♥3'));
    expect(r.toMove, 1);
  });

  group('Jägerin außer der Reihe', () {
    void jump(KroneRound r, int player, List<Card> cards) =>
        r.play(player, r.outlook(player).readings(cards).first);
    List<List<int>> skipped(KroneRound r) =>
        [for (final e in r.events.whereType<KroneSkipped>()) e.skipped];

    test('überspringt alle, die vorher dran gewesen wären', () {
      final r = newRound([
        cs('♠3 ♥3 ♦3'),
        cs('♠A ♥A ♠4'),
        cs('♠K ♥K ♠5'),
        [huntress, ...cs('♦4 ♣4')],
        cs('♦A ♣A ♠6'),
      ])
        ..lay(0, cs('♠3'));
      expect(r.toMove, 1);
      expect([for (var p = 0; p < 5; p++) r.mayJumpIn(p)],
          [false, false, true, true, true]);
      // Nur mit der Jägerin.
      expect(r.outlook(3).plays(r.hand(3)).map((p) => p.cards), [
        [huntress],
      ]);
      expect(r.outlook(2).plays(r.hand(2)), isEmpty);
      expect(() => r.play(3, KronePlay.plain(cs('♦4'))), illegal);
      expect(() => r.pass(3), illegal);
      jump(r, 3, [huntress]);
      expect(skipped(r), [
        [1, 2],
      ]);
      // Wer nach ihr kommt, ist ganz normal dran.
      expect(r.question, isNull);
      expect(r.toMove, 4);
      r.pass(4);
      // Platz 1 und 2 waren nicht mehr dran und sind jetzt gesperrt.
      expect(r.toMove, 3);
      expect([for (var p = 0; p < 5; p++) r.lockedFor(p)], [0, 1, 1, 0, 0]);
      r.lay(3, cs('♦4'));
      expect(r.toMove, 4);
      r.pass(4);
      expect(r.toMove, 3);
      expect(lockedOut(r), [1, 2]);
    });

    test('überspringt nicht den Startspieler', () {
      final r = newRound([
        cs('♠3 ♥3 ♦3'),
        [huntress, ...cs('♠A ♠4')],
        [shifter, ...cs('♥A ♥4')],
        cs('♦4 ♣4 ♥5'),
      ]);
      expect((r.toMove, r.toBeat), (0, null));
      expect([for (var p = 0; p < 4; p++) r.mayJumpIn(p)], everyElement(false));
      expect(
        () => r.play(1, KronePlay.plain([huntress])),
        illegal,
      );
      // Auch nicht den, der den nächsten Stich beginnt.
      playTrick(r, 0, c('♠3'));
      expect((r.toMove, r.toBeat), (0, null));
      expect([for (var p = 0; p < 4; p++) r.mayJumpIn(p)], everyElement(false));
      r.lay(0, cs('♥3'));
      expect([for (var p = 0; p < 4; p++) r.mayJumpIn(p)],
          [false, false, true, true]);
    });

    test('geht auch zusammen mit anderen Karten', () {
      final r = newRound([
        cs('♠3 ♥3 ♦3'),
        cs('♠A ♥A ♠4'),
        [huntress, ...cs('♥D ♣D ♠5')],
        cs('♦4 ♣4 ♥5'),
        cs('♠7 ♥7 ♦7'),
      ])
        ..lay(0, cs('♠3 ♥3'));
      final plays = r.outlook(2).plays(r.hand(2));
      expect(plays.every((p) => p.cards.contains(huntress)), isTrue);
      expect({for (final p in plays) ...p.cards}, {huntress, ...cs('♥D ♣D')});
      jump(r, 2, [huntress, ...cs('♥D')]);
      expect(skipped(r), [
        [1],
      ]);
      expect(r.events.whereType<KronePlayed>().last.size, 2);
      expect(r.question, isNull);
    });

    test('nicht mehr, wenn man gelegt oder gepasst hat oder gesperrt ist', () {
      final r = newRound([
        [huntress, ...cs('♠3 ♥3')],
        [jailer, ...cs('♠4 ♥4')],
        [dragon, ...cs('♥5 ♦5')],
        cs('♠6 ♥6 ♦6'),
        cs('♠7 ♥7 ♦7'),
      ])
        ..lay(0, cs('♠3'))
        ..pass(1);
      expect(r.toMove, 2);
      expect([for (var p = 0; p < 5; p++) r.mayJumpIn(p)],
          [false, false, false, true, true]);
      r
        ..pass(2)
        ..pass(3)
        ..pass(4)
        ..lay(0, cs('♥3'))
        ..lay(1, [jailer])
        ..choose([3]);
      expect(r.toMove, 2);
      expect([for (var p = 0; p < 5; p++) r.mayJumpIn(p)],
          [false, false, false, false, true]);
    });

    test('muss stechen und braucht ihre Fähigkeit', () {
      final r = newRound([
        cs('♠K ♠3 ♥3'),
        cs('♠4 ♥4 ♠A'),
        [huntress, ...cs('♠5 ♥5')],
        cs('♠6 ♥6 ♦6'),
      ])
        ..lay(0, cs('♠K'));
      expect(r.mayJumpIn(2), isTrue);
      expect(r.outlook(2).plays(r.hand(2)), isEmpty);
      expect(
        KroneSituation(jumpsIn: true, spent: {huntress}).readings([huntress]),
        isEmpty,
      );
      expect(
        KroneSituation(jumpsIn: true, copyable: [huntress])
            .readings([shifter]).map((p) => p.copied),
        everyElement(huntress),
      );
    });

    test('Wer geschützt ist, kommt danach noch dran', () {
      final figurehead = kroneDeck.firstWhere(
        (c) => kroneAbilityOf(c) == KroneAbility.figurehead,
      );
      final r = newRound([
        cs('♠3 ♥3 ♥A ♠7'),
        [figurehead, ...cs('♠4 ♥4 ♠A')],
        cs('♠5 ♥5 ♦A'),
        [huntress, ...cs('♠6 ♥6')],
      ])
        ..lay(0, cs('♠3'))
        ..lay(1, [figurehead]);
      while (r.toBeat != null) {
        r.pass(r.toMove!);
      }
      r
        ..lay(1, cs('♠4'))
        ..pass(2)
        ..pass(3)
        ..lay(0, cs('♥A'));
      while (r.toBeat != null) {
        r.pass(r.toMove!);
      }
      r.lay(0, cs('♥3'));
      expect(r.toMove, 1);
      jump(r, 3, [huntress]);
      expect(r.question!.ability, KroneAbility.figurehead);
      r.answer(1, [0]);
      expect(skipped(r), [
        [2],
      ]);
      expect(r.question, isNull);
      // Platz 0 kann nicht stechen.
      expect(r.toMove, 1);
      expect(r.lockedFor(1), 0);
    });
  });

  test('Kerkermeister: zählt ab dem nächsten Mal, dass der andere dran wäre',
      () {
    for (var seed = 0; seed < 12; seed++) {
      final r = newRound([
        cs('♠3 ♥3 ♦3 ♣3 ♠4 ♥4 ♦4 ♣4 ♠5'),
        [jailer, ...cs('♥5')],
        cs('♠2 ♥2'),
        cs('♦2 ♣2'),
      ], seed: seed)
        ..lay(0, cs('♠3'))
        ..lay(1, [jailer]);
      expect(r.question!.players, [2, 3, 0]);
      // Platz 2 war noch nicht dran, Platz 0 schon.
      final target = seed.isEven ? 2 : 0;
      r.choose([target]);
      final roll = r.events.whereType<KroneJailed>().single.roll;
      expect(roll, inInclusiveRange(1, 6));
      final sat = lockedOut(r).length;
      expect(sat, target == 2 ? 1 : 0);
      expect(r.lockedFor(target), roll - sat);
    }
  });

  test('Kerkermeister: endet, wenn sein Spieler fertig ist', () {
    final r = newRound([
      [jailer, c('♠2')],
      cs('♠A ♥A ♠4'),
      cs('♠K ♥K ♠5'),
      cs('♦K ♣K ♠6'),
    ])
      ..lay(0, [jailer])
      ..choose([2]);
    // Gesperrt schon in diesem Stich, dann spielt Platz 0 seine letzte Karte.
    expect(lockedOut(r), [2]);
    r.lay(0, cs('♠2'));
    expect(r.finishOrder, [0]);
    expect(r.lockedFor(2), 0);
    expect(lockedOut(r), [2]);
    // Als letzte Karte bewirkt er gar nichts.
    final last = newRound([
      [jailer],
      cs('♠A ♥A'),
      cs('♠K ♥K'),
      cs('♦K ♣K'),
    ])
      ..lay(0, [jailer]);
    expect(last.question, isNull);
    expect(last.events.whereType<KroneJailed>(), isEmpty);
  });

  test('Kerkermeister: Sperren zählen nicht zusammen', () {
    final r = newRound([
      [jailer, huntress, ...cs('♠3 ♥3')],
      cs('♠A ♥A ♦A ♣A ♠4'),
      cs('♠5 ♥5 ♠6'),
      cs('♦5 ♣5 ♥6'),
    ])
      ..lay(0, [jailer])
      ..choose([1]);
    final left = r.lockedFor(1);
    r
      ..lay(0, [huntress])
      ..choose([1]);
    expect(r.lockedFor(1), max(left - 1, 1));
  });

  test('Richter: Die Karte ist für alle gesperrt, auch in anderen Packs', () {
    final r = newRound([
      [judge, ...cs('♠3 ♥3 ♠4')],
      [...cs('♠A ♥7'), c('♠A', pack: 4)],
      cs('♠5 ♥5'),
      cs('♦5 ♣5'),
    ])
      ..lay(0, [judge]);
    final question = r.question!;
    // Jede Karte steht nur einmal zur Wahl.
    expect(question.cards.where((c) => '$c' == '♠A'), hasLength(1));
    expect(question.cards, isNot(contains(judge)));
    r.choose([a('♠A')]);
    final banned = r.events.whereType<KroneBanned>().single;
    expect(banned.roll, inInclusiveRange(1, 8));
    expect(r.bansFor(0), {a('♠A'): banned.roll});
    // Platz 1 kann nicht mehr stechen, für ihn zählt der Stich schon mit.
    expect(r.events.whereType<KronePassed>().first.automatic, isTrue);
    expect(
        r.bansFor(1), banned.roll == 1 ? isEmpty : {a('♠A'): banned.roll - 1});
  });

  test('Diebin und Wiedergänger nehmen Karten aus dem Stich zurück', () {
    final r = newRound([
      [thief, ...cs('♠3 ♥3')],
      [revenant, ...cs('♠4 ♥4')],
      cs('♠A ♠5'),
      cs('♦5 ♣5'),
    ])
      ..lay(0, [thief])
      ..lay(1, [revenant])
      ..lay(2, cs('♠A'));
    // Zuerst die Diebin. Sie wurde gestochen, darf also auch sich nehmen.
    expect(r.toMove, 0);
    expect(r.question!.cards, unorderedEquals([thief, revenant, c('♠A')]));
    expect(() => r.answer(0, [0, 1]), illegal);
    r.choose([c('♠A')]);
    expect(r.hand(0), contains(c('♠A')));
    // Der gestochene Wiedergänger kann nur sich selbst nehmen.
    expect(r.toMove, 1);
    expect(r.question!.cards, [revenant]);
    r.choose([revenant]);
    expect(r.spent, {thief});
    expect(r.events.last, isA<KroneTrickWon>());
    expect(r.toMove, 2);
  });

  test('der ungestochene Wiedergänger nimmt Könige und eine fremde Karte', () {
    final r = newRound([
      cs('♠3 ♥3 ♠6'),
      [revenant, ...cs('♠K ♠4')],
      cs('♦5 ♣5'),
      cs('♠7 ♥8'),
    ])
      ..lay(0, cs('♠3 ♥3'))
      ..lay(1, [c('♠K'), revenant]);
    if (r.toMove == 2) r.pass(2);
    expect(r.toMove, 1);
    expect(() => r.answer(1, [0, 1]), illegal);
    r.choose([revenant, c('♠K'), c('♥3')]);
    expect(r.hand(1), unorderedEquals([revenant, ...cs('♠K ♥3 ♠4')]));
    expect(r.toMove, 1);
  });

  test('ohne Karten auf der Hand kann niemand mehr welche nehmen', () {
    final r = newRound([
      [thief],
      cs('♠A ♥A'),
      cs('♠K ♥K'),
      cs('♦K ♣K'),
    ])
      ..lay(0, [thief])
      ..pass(1)
      ..pass(2)
      ..pass(3);
    expect(r.finishOrder, [0]);
    expect(r.question, isNull);
    expect(r.toMove, 1);
  });

  test('Zöllner: nur der Erste der Zwischenrunde, für die höchste Karte', () {
    final r = newRound([
      [collector, ...cs('♠A ♠3')],
      [jailer, ...cs('♠4 ♥4')],
      [a('♠5'), c('♥5')],
      cs('♦5 ♣5'),
    ]);
    playTrick(r, 0, c('♠A'));
    expect(r.question!.ability, KroneAbility.collector);
    expect(r.question!.players, [1, 2, 3]);
    r.choose([1]);
    final demand = r.events.whereType<KroneDemanded>().single;
    expect(demand.cards, [jailer]);
    expect(demand.seenBy(2, 4).cards, isNull);
    expect(demand.seenBy(1, 4).cards, [jailer]);
    expect(r.hand(0), unorderedEquals([jailer, c('♠3')]));
    expect(r.hand(1), contains(collector));
    // Er ist verbraucht, die geforderte Karte nicht.
    expect(r.spent, {collector});
    expect(r.toMove, 0);
    playTrick(r, 0, c('♠3'));
    expect(r.question, isNull);
  });

  test('Zöllner: Bei gleich hohen Karten wählt, wer sie abgibt', () {
    final r = newRound([
      [collector, ...cs('♠A ♠3')],
      [jailer, c('Joker'), ...cs('♠4 ♥4')],
      cs('♠5 ♥5'),
      cs('♦5 ♣5'),
    ]);
    playTrick(r, 0, c('♠A'));
    r.choose([1]);
    expect(r.toMove, 1);
    final question = r.question!;
    expect(question.isGift, isTrue);
    expect((question.to, question.count), (0, 1));
    expect(question.cards, unorderedEquals([jailer, c('Joker')]));
    expect(() => r.answer(1, []), illegal);
    expect(() => r.answer(1, [0, 1]), illegal);
    expect(() => r.answer(0, [0]), illegal);
    final seen = KroneQuestion.fromJson(question.seenBy(1, 4).toJson());
    expect((seen.player, seen.to, seen.count), (0, 3, 1));
    expect(seen.ability, KroneAbility.collector);
    expect(seen.cards, question.cards);
    r.choose([c('Joker')]);
    expect(r.hand(0), contains(c('Joker')));
    expect(r.hand(1), containsAll([jailer, collector]));
    expect(r.spent, {collector});
    expect(r.toMove, 0);
  });

  test('Zöllner: Wer den Stich verloren hat, wird nicht gefragt', () {
    final r = newRound([
      cs('♠A ♠3'),
      [collector, ...cs('♠4 ♥4')],
      cs('♠5 ♥5'),
      cs('♦5 ♣5'),
    ]);
    playTrick(r, 0, c('♠A'));
    expect(r.question, isNull);
    expect(r.toMove, 0);
  });

  test('Drache: hebt nur auf, was in diesem Stich bewirkt wurde', () {
    final r = newRound([
      [jailer, judge, ...cs('♠3 ♥3')],
      cs('♠A ♥A ♠4'),
      [dragon, ...cs('♠5 ♥5')],
      cs('♦5 ♣5 ♠6'),
    ])
      ..lay(0, [judge])
      ..choose([a('♠A')])
      ..pass(1)
      ..pass(2);
    final banned = r.bansFor(1);
    expect(banned, isNotEmpty);
    r
      ..lay(0, [jailer])
      ..choose([2]);
    // Gesperrt, aber mit dem Drachen darf er trotzdem.
    expect(r.toMove, 2);
    expect(r.situation(2).dragonOnly, isTrue);
    r.lay(2, [dragon]);
    expect(r.events.whereType<KroneShattered>().single.player, 2);
    expect(r.lockedFor(2), 0);
    // Das Verbot ist aus dem vorigen Stich und läuft weiter.
    expect(r.bansFor(1), {a('♠A'): banned.values.single - 1});
    expect(r.toMove, 2);
  });

  test('Drache: hilft gegen eine Sperre aus einem früheren Stich nicht', () {
    KroneRound? long;
    for (var seed = 0; long == null || long.lockedFor(2) < 2; seed++) {
      long = newRound([
        [jailer, ...cs('♠3 ♥3')],
        cs('♠A ♥A ♠4'),
        [dragon, ...cs('♠5 ♥5')],
        cs('♦5 ♣5 ♠6'),
      ], seed: seed)
        ..lay(0, [jailer])
        ..choose([2])
        ..pass(2)
        ..lay(0, cs('♠3'))
        ..pass(1);
    }
    expect(long.situation(2).barred, isTrue);
    expect(long.situation(2).readings([dragon]), isEmpty);
    expect(long.toMove, isNot(2));
    expect(long.hand(2), contains(dragon));
  });

  group('Drache mit einer verbotenen Karte', () {
    final impostor = kroneDeck.firstWhere(
      (c) => kroneAbilityOf(c) == KroneAbility.impostor,
    );

    /// Platz 0 legt drei Könige und verbietet mit dem Richter [banned].
    KroneRound start(Card banned) => newRound([
          [judge, impostor, ...cs('♠K ♠3')],
          [dragon, shifter, ...cs('♥5 ♦5')],
          [shifter, ...cs('♠4 ♥4')],
          cs('♦4 ♣4 ♣5'),
        ])
          ..lay(0, [judge, impostor, ...cs('♠K')], size: 3)
          ..choose([banned]);

    test('Was in diesem Stich verboten wurde, darf er mitnehmen', () {
      final r = start(shifter);
      final now = r.situation(1);
      expect(now.isBanned(shifter), isTrue);
      expect(now.readings([shifter]), isEmpty);
      final reading = now.readings([dragon, shifter]).firstWhere(
        (p) => p.copied == impostor && p.size == 3,
      );
      expect(now.canPlay([dragon, shifter]), isTrue);
      expect(now.plays(r.hand(1)).any(reading.means), isTrue);
      // So kommt es auch bei den anderen Geräten an.
      final sent = KroneSituation.fromJson(
        jsonDecode(jsonEncode(now.toJson())) as Map<String, Object?>,
        r.events,
      );
      expect(sent.allows(reading), isTrue);
      expect(sent.readings([shifter]), isEmpty);

      r.play(1, reading);
      expect(r.events.whereType<KronePlayed>().last.size, 3);
      expect(r.spent, contains(shifter));
      expect(r.events.whereType<KroneShattered>().single.player, 1);
      for (var p = 0; p < 4; p++) {
        expect(r.bansFor(p), isEmpty);
      }
    });

    test('Ist er selbst verboten, geht er in diesem Stich trotzdem', () {
      final r = start(dragon);
      final now = r.situation(1);
      expect(now.isBanned(dragon), isTrue);
      final reading = now.readings([dragon, shifter]).firstWhere(
        (p) => p.copied == impostor && p.size == 3,
      );
      expect(now.plays(r.hand(1)).any(reading.means), isTrue);
      r.play(1, reading);
      expect(r.events.whereType<KroneShattered>().single.player, 1);
      for (var p = 0; p < 4; p++) {
        expect(r.bansFor(p), isEmpty);
      }
    });

    test('Das Verbot gilt in den folgenden Stichen, wenn er nicht kam', () {
      KroneRound? r;
      for (var seed = 0; r == null || r.bansFor(1).isEmpty; seed++) {
        r = newRound([
          [judge, ...cs('♠3 ♥3 ♦3')],
          [dragon, ...cs('♥5 ♦5')],
          cs('♠4 ♥4 ♠5'),
          cs('♦4 ♣4 ♣5'),
        ], seed: seed)
          ..lay(0, [judge])
          ..choose([dragon]);
        expect(r.situation(1).readings([dragon]), isNotEmpty);
        while (r.toBeat != null) {
          r.pass(r.toMove!);
        }
        r.lay(0, cs('♠3'));
      }
      expect(r.toMove, 1);
      expect(r.situation(1).readings([dragon]), isEmpty);
    });

    test('nicht nach einem Verbot aus einem früheren Stich', () {
      KroneRound? r;
      for (var seed = 0; r == null || r.bansFor(1).isEmpty; seed++) {
        r = newRound([
          [judge, ...cs('♠3 ♥3 ♦3')],
          [dragon, shifter, ...cs('♥5 ♦5')],
          cs('♠4 ♥4 ♠5'),
          cs('♦4 ♣4 ♣5'),
        ], seed: seed)
          ..lay(0, [judge])
          ..choose([shifter]);
        while (r.toBeat != null) {
          r.pass(r.toMove!);
        }
        r.lay(0, cs('♠3 ♥3'));
      }
      expect(r.toMove, 1);
      expect(r.situation(1).readings([dragon, shifter]), isEmpty);
      expect(r.situation(1).readings([dragon]), isEmpty);
    });
  });

  test('Drache: Die Zurücknahme der anderen fällt aus', () {
    final r = newRound([
      [thief, ...cs('♠3 ♥3')],
      [dragon, ...cs('♠4 ♥4')],
      cs('♠5 ♥5'),
      cs('♦5 ♣5'),
    ])
      ..lay(0, [thief])
      ..lay(1, [dragon]);
    expect(r.question, isNull);
    expect(r.toMove, 1);
  });

  test('Kobold und Gauklerin verbrauchen sich nur, wenn sie nötig waren', () {
    final r = newRound([
      [goblin, a('♠B'), juggler, ...cs('♠3 ♥3')],
      cs('♠A ♥A ♦A ♠4'),
      cs('♠5 ♥5'),
      cs('♦5 ♣5'),
    ])
      ..lay(0, [goblin, a('♠B')], size: 3);
    expect(r.toBeat!.size, 3);
    expect(r.spent, hasLength(1));
    r.lay(1, cs('♠A ♥A ♦A'));
    r.lay(1, cs('♠4'));
    expect(r.finishOrder, [1]);
    expect(r.spent, hasLength(1));
  });

  test('können alle nicht, vergeht eine Runde ohne Stich', () {
    // Drei sind schnell fertig oder gesperrt: Platz 0 sperrt den letzten und
    // sein eigener Rest ist verboten.
    var idle = 0;
    for (var seed = 0; seed < 400 && idle == 0; seed++) {
      final match = KroneMatch(
        players: 4,
        rules: KroneRules(packs: const [1], rounds: 3),
        random: Random(seed),
      );
      final bot = KroneEasyBot(random: Random(seed));
      while (match.phase != MatchPhase.matchOver) {
        match.startNextRound();
        playRound(match, bot);
        idle += match.round.events.whereType<KroneIdle>().length;
      }
    }
    expect(idle, greaterThan(0));
  });

  test('jedes Ereignis übersteht die Reise durchs Netz', () {
    final events = <KroneEvent>[
      KronePlayed(1, [shifter], rank: Rank.queen, size: 1, copied: guard),
      KronePlayed(1, [guard], unbeatable: true),
      const KroneSatOut(1),
      const KroneIdle(),
      const KroneDeclined(1),
      const KroneSkipped(1, [2, 3]),
      const KroneJailed(1, 3, 4),
      KroneBanned(1, judge, 8),
      const KroneShattered(1),
      KroneTaken(1, KroneAbility.thief, cs('♠5')),
      KroneDemanded(1, 2, 1, [jailer], collector),
    ];
    for (final e in events) {
      expect(KroneEvent.fromJson(e.toJson()).toJson(), e.toJson());
      if (e is KroneGift) continue;
      expect(e.seenBy(1, 4).seenBy(3, 4).toJson(), e.toJson());
    }
  });
}
