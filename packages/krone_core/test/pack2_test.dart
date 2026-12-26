import 'dart:math';

import 'package:krone_core/krone_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

Card b(String name) => c(name, pack: 2);
final smuggler = b('♥D');
final fishmonger = b('♦D');
final maiden = b('♣D');
final breakwater = b('♥K');
final digger = b('♦K');
final messageBottle = b('♣K');
final klabauter = b('♠K');
final kraken = kroneDeck[55 + 52];
final maelstrom = kroneDeck[55 + 53];
final siren = kroneDeck[55 + 54];

void main() {
  final illegal = throwsA(isA<IllegalMoveException>());

  test('Frostwölfe erhöhen alle Buben, mit denen sie gelegt werden', () {
    List<(Rank, int)> as(List<Card> cards) =>
        [for (final r in KroneSituation().readings(cards)) (r.rank, r.size)];
    expect(as([b('♠B')]), [(Rank.queen, 1)]);
    expect(as([b('♠B'), b('♥B')]), [(Rank.king, 2)]);
    expect(as([b('♠B'), c('♠B')]), [(Rank.queen, 2)]);
    expect(as([b('♠B'), goblin]), [(Rank.queen, 2), (Rank.queen, 3)]);
    expect(as([b('♠B'), c('♠D')]), isEmpty);
  });

  test('Schmugglerin: Wer sie hat, gibt eine andere Karte, keine negative', () {
    final r = newRound([
      [collector, ...cs('♠A ♠3')],
      [smuggler, jailer, klabauter, c('♥D', pack: 3), ...cs('♠4 ♥4')],
      cs('♠5 ♥5'),
      cs('♦5 ♣5'),
    ])
      ..answer(1, []);
    playTrick(r, 0, c('♠A'));
    r.choose([1]);
    final question = r.question!;
    expect((question.player, question.cause), (1, KroneAbility.smuggler));
    expect(question.cards, unorderedEquals([smuggler, jailer, ...cs('♠4 ♥4')]));
    r.choose([c('♠4')]);
    expect(r.hand(0), unorderedEquals(cs('♠3 ♠4')));
    expect(r.hand(1), contains(collector));
    expect(r.spent, isNot(contains(smuggler)));
  });

  test('Fischhändlerin: eine höhere Karte zurück, ihre Fähigkeit ist erneuert',
      () {
    final r = newRound([
      [fishmonger, ...cs('♠4 ♥3')],
      [...cs('♠A ♥3 ♥4'), jailer],
      cs('♠5 ♥5'),
      cs('♦5 ♣5'),
    ])
      ..lay(0, [fishmonger])
      ..choose([1]);
    expect(r.question!.cards, unorderedEquals(cs('♠4 ♥3')));
    r.choose([c('♠4')]);
    expect(r.toMove, 1);
    expect(r.question!.cards, unorderedEquals([c('♠A'), jailer]));
    r.choose([jailer]);
    expect(r.hand(0), unorderedEquals([c('♥3'), jailer]));
    expect(r.hand(1), contains(c('♠4')));
  });

  test('Fischhändlerin: Ohne höhere Karte geht eine der höchsten weg', () {
    final r = newRound([
      [fishmonger, ...cs('♠2 ♥3')],
      cs('♠A ♥A ♥4'),
      cs('♠5 ♥5'),
      cs('♦5 ♣5'),
    ])
      ..lay(0, [fishmonger])
      ..choose([1])
      ..choose([c('♠2')]);
    expect(r.toMove, 1);
    expect(r.question!.cards, unorderedEquals(cs('♠A ♥A')));
    r.choose([c('♥A')]);
    expect(r.hand(0), unorderedEquals(cs('♥3 ♥A')));
  });

  group('Galionsfigur', () {
    KroneRound attacked() {
      final r = newRound([
        [c('♠3'), jailer, ...cs('♥3 ♦3')],
        [maiden, ...cs('♠4 ♥4 ♦4')],
        cs('♠5 ♥5'),
        cs('♦5 ♣5'),
      ])
        ..lay(0, cs('♠3'))
        ..lay(1, [maiden]);
      expect(r.laidBy(1), [maiden]);
      expect(r.toMove, 1);
      r.lay(1, cs('♠4'));
      while (r.toMove != 0) {
        r.pass(r.toMove!);
      }
      r
        ..lay(0, [jailer])
        ..choose([1]);
      expect(r.toMove, 1);
      expect(r.question!.cause, KroneAbility.jailer);
      expect(r.question!.to, 0);
      return r;
    }

    test('wehrt den ersten Angriff ab und schützt danach weiter', () {
      final r = attacked()..answer(1, [0]);
      final shield = r.events.whereType<KroneShielded>().single;
      expect(shield.rounds, shield.roll == 1 ? 5 : shield.roll);
      expect(r.events.whereType<KroneJailed>(), isEmpty);
      expect(r.lockedFor(1), 0);
      final status = r.statuses.single;
      expect((status.player, status.mark), (1, KroneMark.shielded));
      expect(status.rounds, shield.rounds);
      // Solange sie wirkt, liegt sie da.
      expect(r.laidBy(1), [maiden]);
    });

    test('muss nicht sofort genutzt werden', () {
      final r = attacked()..answer(1, []);
      expect(r.lockedFor(1), r.events.whereType<KroneJailed>().single.roll);
      expect(r.laidBy(1), [maiden]);
    });
  });

  group('Wellenbrecher', () {
    test('beendet, was eine Karte bewirkt', () {
      final r = newRound([
        [breakwater, ...cs('♠3 ♥3')],
        [judge, ...cs('♠4 ♥4')],
        cs('♠5 ♥5'),
        cs('♦5 ♣5'),
      ], seed: 3)
        ..lay(0, cs('♠3'))
        ..lay(1, [judge])
        ..choose([a('♠5')])
        ..lay(1, cs('♠4'));
      while (r.toMove != 0) {
        r.pass(r.toMove!);
      }
      expect(r.bansFor(2), isNotEmpty);
      r.lay(0, [breakwater]);
      expect(r.question!.cards, contains(judge));
      r.choose([judge]);
      expect(r.bansFor(2), isEmpty);
      expect(r.spent, contains(judge));
    });

    test('nimmt bis zu zwei Karten die Fähigkeit, der Drache gibt sie zurück',
        () {
      final r = newRound([
        [breakwater, ...cs('♠3 ♥3')],
        [jailer, guard, thief, ...cs('♠4')],
        [dragon, ...cs('♠5 ♥5')],
        cs('♦5 ♣5'),
      ])
        ..lay(0, [breakwater]);
      expect(() => r.choose([jailer, guard, thief]), illegal);
      r.choose([jailer, guard]);
      expect(r.spent, containsAll([jailer, guard]));
      expect(r.situation(1).abilityOf(jailer), isNull);
      r
        ..pass(1)
        ..lay(2, [dragon]);
      expect(r.spent, isNot(contains(jailer)));
    });
  });

  group('Lademeister', () {
    test('beim Ausspielen: zwei Karten oder beliebig viele einer Höhe', () {
      KroneRound start() => newRound([
            [digger, klabauter, ...cs('♠3 ♥3 ♦3 ♠4 ♠A')],
            cs('♠5 ♥5 ♠6'),
            cs('♦5 ♣5'),
            cs('♦6 ♣6'),
          ])
            ..answer(0, [])
            ..lay(0, [digger]);
      final r = start();
      expect(r.question!.cards, isNot(contains(klabauter)));
      expect(() => r.choose(cs('♠3 ♠4 ♠A')), illegal);
      r.choose(cs('♠3 ♥3 ♦3'));
      expect(r.hand(0), unorderedEquals([klabauter, ...cs('♠4 ♠A')]));
      final other = start()..choose(cs('♠3 ♠4'));
      expect(other.hand(0), hasLength(4));
    });

    test('nach einem Stich legt man ihn dazu', () {
      final r = newRound([
        [digger, ...cs('♠A ♠3 ♠4 ♠5')],
        cs('♥5 ♠6'),
        cs('♦5 ♣5'),
        cs('♦6 ♣6'),
      ]);
      playTrick(r, 0, c('♠A'));
      expect(r.question!.ability, KroneAbility.loadmaster);
      r.choose(cs('♠3 ♠4'));
      expect(r.hand(0), cs('♠5'));
      expect(
        r.events.whereType<KroneDiscarded>().single.cards,
        [digger, ...cs('♠3 ♠4')],
      );
      r.lay(0, cs('♠5'));
      expect(r.finishOrder, [0]);
    });
  });

  test('Flaschenpost: bis zu drei Karten verschenken, aber keine negativen',
      () {
    final frost = c('♦K', pack: 3);
    final r = newRound([
      [messageBottle, frost, ...cs('♠3 ♥3 ♦3 ♠4')],
      cs('♠5 ♥5'),
      cs('♦5 ♣5'),
      cs('♦6 ♣6'),
    ])
      ..lay(0, [messageBottle]);
    final question = r.question!;
    expect(question.cards, cs('♠3 ♥3 ♦3 ♠4'));
    expect(question.players, [0, 1, 2, 3]);
    expect(() => r.answer(0, [1, 1, 1, 1]), illegal);
    r.answer(0, [1, 1, 2, 0]);
    expect(r.hand(0), [c('♠4'), frost]);
    expect(r.hand(1), containsAll(cs('♠3 ♥3')));
    expect(r.hand(2), contains(c('♦3')));
    final [first, second] = r.events.whereType<KroneHanded>().toList();
    expect((first.to, first.count, second.to), (1, 2, 2));
    expect(first.seenBy(2, 4).cards, isNull);
  });

  group('Klabautermann', () {
    KroneRound start([int cards = 4]) => newRound([
          cs('♠3 ♥3 ♦3 ♠4'),
          [klabauter, ...cs('♠4 ♥7 ♠K ♥8').take(cards)],
          cs('♦5 ♣5'),
          cs('♦6 ♣6'),
        ]);

    test('liegt offen, macht alles niedriger und bleibt liegen', () {
      final r = start()..answer(1, []);
      expect(r.laidBy(1), [klabauter]);
      r.lay(0, cs('♠3'));
      expect(r.situation(1).shift, -1);
      expect(() => r.lay(1, [klabauter]), illegal);
      expect(() => r.lay(1, cs('♠4')), illegal);
      r.lay(1, cs('♥7'));
      expect(r.events.whereType<KronePlayed>().last.rank, Rank.six);
    });

    test('mit drei Karten lässt er sich ausspielen', () {
      final r = start(2)..answer(1, []);
      r
        ..lay(0, cs('♠3'))
        ..lay(1, [klabauter]);
      expect(r.events.whereType<KronePlayed>().last.rank, Rank.queen);
      expect(r.laidBy(1), isEmpty);
      expect(r.situation(1).shift, 0);
    });

    test('wer aussetzt, gibt ihn weiter, aber nicht gleich zurück', () {
      final r = start()
        ..answer(1, [0])
        ..lay(0, cs('♠3'));
      expect(r.events.whereType<KroneSatOut>().single.resting, isTrue);
      while (r.question == null) {
        r.pass(r.toMove!);
      }
      expect(r.toMove, 1);
      expect(r.question!.players, [2, 3, 0]);
      expect(() => r.answer(1, []), illegal);
      r.choose([2]);
      expect(r.laidBy(2), [klabauter]);
      expect(r.hand(2), contains(klabauter));
      // Jetzt wird Platz 2 gefragt und kann ihn nicht an 1 geben.
      expect(r.toMove, 2);
      r
        ..answer(2, [0])
        ..lay(0, cs('♠4'));
      while (r.question == null) {
        r.pass(r.toMove!);
      }
      expect(r.question!.players, [3, 0]);
    });
  });

  test('Krake: beide von einem oder eine von jedem', () {
    KroneRound start() => newRound([
          [kraken, ...cs('♠3 ♥3')],
          cs('♠A ♥A ♠4'),
          cs('♠K ♠5'),
          cs('♦6 ♣6'),
        ])
          ..lay(0, [kraken]);
    final r = start();
    expect(r.question!.cards, unorderedEquals(cs('♠A ♥A ♠K')));
    expect(() => r.choose(cs('♠A ♥A ♠K')), illegal);
    r.choose(cs('♠A ♥A'));
    expect(r.hand(0), containsAll(cs('♠A ♥A')));
    expect(r.hand(1), cs('♠4'));
    expect((start()..choose(cs('♠A ♠K'))).hand(2), cs('♠5'));
    expect((start()..answer(0, [])).hand(0), cs('♠3 ♥3'));
  });

  test('Mahlstrom: Karten neu verteilen und die Reihenfolge ändern', () {
    final r = newRound([
      [maelstrom, ...cs('♠3 ♥3 ♦3 ♠7')],
      [jailer, ...cs('♠A ♥A ♠K ♠4')],
      cs('♥K ♠5'),
      cs('♦6 ♣6'),
    ])
      ..lay(0, [maelstrom]);
    // Platz 2 hat nur eine Karte ab Bube, Platz 3 keine. Platz 1 muss eine
    // mit guter Fähigkeit dazulegen.
    expect(r.toMove, 1);
    expect(r.question!.need, {jailer});
    expect(() => r.choose(cs('♠A ♥A ♠K')), illegal);
    r.choose([jailer, ...cs('♠A ♥A')]);
    expect(r.toMove, 0);
    r.choose(cs('♠3 ♥3 ♦3'));
    final deal = r.question!;
    expect(deal.players, [0, 1, 2, 3]);
    expect(deal.cards, hasLength(7));
    // Der Kerkermeister zu mir, alles andere an Platz 3.
    r.answer(0, [for (final card in deal.cards) card == jailer ? 0 : 3]);
    expect(r.hand(0), unorderedEquals([jailer, c('♠7')]));
    expect(r.hand(1), unorderedEquals(cs('♠K ♠4')));
    expect(r.hand(3), hasLength(8));
    expect(r.question!.ask, KroneAsk.order);
    r.choose([3, 1, 2]);
    expect(r.seating, [0, 3, 1, 2]);
    r.lay(0, cs('♠7'));
    expect(r.toMove, 3);
    r.lay(3, cs('♥K'));
    // Danach sind 1 und 2 dran und können nicht stechen.
    expect(
      [for (final e in r.events.whereType<KronePassed>().skip(3)) e.player],
      [1, 2],
    );
    expect(r.events.whereType<KroneReseated>().single.seating, [0, 3, 1, 2]);
  });

  test('Sirene: sieht die Karten und spielt für den anderen', () {
    final r = newRound([
      [siren, ...cs('♠3 ♥3')],
      cs('♠A ♥A ♠4'),
      [dragon, digger, ...cs('♠5 ♥5 ♦5')],
      cs('♦6 ♣6'),
    ])
      ..lay(0, [siren])
      ..choose([2]);
    final puppet = r.events.whereType<KronePuppet>().single;
    expect(puppet.cards, r.hand(2));
    expect(puppet.seenBy(0, 4).cards, isNotNull);
    expect(puppet.seenBy(1, 4).cards, isNull);
    // Mit dem Drachen könnte Platz 2 stechen, aber Platz 0 entscheidet.
    final question = r.question!;
    expect((r.toMove, question.on, question.ask), (0, 2, KroneAsk.play));
    expect(question.sets, [
      [question.cards.indexOf(dragon)],
    ]);
    r.answer(0, []);
    expect(r.hand(2), contains(dragon));
    // Nach dem Stich nutzt sie auch den Lademeister für ihn.
    expect((r.toMove, r.question!.on), (0, 2));
    expect(r.question!.ability, KroneAbility.loadmaster);
    r.choose([dragon, c('♠5')]);
    expect(r.hand(2), unorderedEquals(cs('♥5 ♦5')));
    expect(r.toMove, 0);
    expect(r.question, isNull);
  });

  test('ein Zufallsspiel zeigt jede Fähigkeit aus Pack 2 und 3', () {
    final asked = <KroneAbility?>{};
    final seen = <KroneAbility?>{};
    final random = Random(3);
    for (var i = 0; i < 40; i++) {
      final match = KroneMatch(
        players: 4 + i % 3,
        rules: KroneRules(packs: const [2, 3], rounds: 3),
        random: random,
      );
      final bot = i.isEven ? KroneEasyBot(random: random) : KroneMediumBot();
      while (match.phase != KronePhase.matchOver) {
        match.startNextRound();
        playRound(match, bot, check: () {
          asked.add(match.round.question?.ability);
          seen.addAll(match.round.lastUsed.map(kroneAbilityOf));
        });
      }
    }
    final all = {
      for (final card in KroneRules(packs: const [2, 3]).deck)
        if (kroneAbilityOf(card) case final ability?) ability,
    };
    // Diese ändern nur etwas, das ohnehin geschieht.
    all.removeAll([KroneAbility.pilot, KroneAbility.smuggler]);
    expect(
      all.difference({...asked, ...seen}),
      {KroneAbility.doppelganger},
    );
  });
}
