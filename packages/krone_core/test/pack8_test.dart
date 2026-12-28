import 'package:krone_core/krone_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

Card s(String name) => c(name, pack: 8);
final goldVein = s('♥B');
final caveIn = s('♦B');
final mineLift = s('♣B');
final mineRescue = s('♠B');
final ladderShaft = s('♥D');
final stubborn = s('♦D');
final hotSpring = s('♣D');
final echo = s('♠D');
final goldDwarf = s('♥K');
final leadDwarf = s('♦K');
final silverDwarf = s('♣K');
final ironDwarf = s('♠K');
final pitLord = kroneDeck[385 + 52];
final rockfall = kroneDeck[385 + 53];
final aftershock = kroneDeck[385 + 54];
final darkMage = c('♦D', pack: 3);
final reaper = kroneDeck[110 + 54];
final twinBlade = kroneDeck[220 + 54];
final strengthBelt = c('♣B', pack: 5);
final warlock = c('♥K', pack: 3);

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

  group('Goldader', () {
    test('Drei Runden um so viel höher, wie Spieler vor einem lagen', () {
      final r = newRound([
        cs('♠3 ♠4 ♠6'),
        cs('♥5 ♥6 ♥7'),
        cs('♣6 ♣7 ♣8'),
        [goldVein, ...cs('♥3 ♥4 ♥9 ♥10 ♥8')],
      ])
        ..lay(0, [c('♠3')])
        ..lay(1, [c('♥5')])
        ..lay(2, [c('♣6')])
        ..lay(3, [c('♥8')]);
      expect(r.question!.ability, KroneAbility.goldVein);
      expect(r.question!.options, [
        [3],
      ]);
      r.answer(3, [0]);
      expect(r.hand(3), isNot(contains(goldVein)));
      for (final name in ['♥3', '♥4', '♥9']) {
        expect(as(r, 3, [c('♥10')]), [(Rank.king, 1)]);
        r.lay(3, [c(name)]);
        while (r.toBeat != null) {
          r.pass(r.toMove!);
        }
      }
      expect(as(r, 3, [c('♥10')]), [(Rank.ten, 1)]);
    });

    test('Ohne Überstochene und ausgespielt bringt sie nichts', () {
      final r = newRound([
        [goldVein, ...low],
        low,
        low,
        low,
      ])
        ..lay(0, [c('♦3')]);
      finish(r);
      expect(r.question, isNull);
      r.lay(0, [goldVein]);
      expect(r.question, isNull);
      expect(r.situation(1).shift, 0);
    });
  });

  test('Stolleneinsturz: Nach dem Ablegen verliert jeder seine höchste', () {
    final r = newRound([
      [reaper, ...cs('♠3 ♠4')],
      [caveIn, ...cs('♦3 ♦4 ♦5')],
      cs('♥5 ♥6 ♥7 ♥8'),
      cs('♣5 ♣6 ♣7 ♣8'),
    ])
      ..lay(0, [reaper]);
    r.choose([caveIn, c('♥8'), c('♣8')]);
    // Den eigenen hat der Sensenmann schon mitgenommen.
    expect(r.question, isNull);

    final q = newRound([
      [reaper, ...cs('♠3 ♠4')],
      [caveIn, ...cs('♦3 ♦A ♦2')],
      cs('♥5 ♥6 ♥7 ♥8'),
      cs('♣5 ♣6 ♣7 ♣8'),
    ])
      ..lay(0, [reaper])
      ..choose([c('♦2'), c('♥8'), c('♣8')]);
    expect(q.question!.ability, KroneAbility.caveIn);
    expect(q.question!.player, 1);
    q.answer(1, [0]);
    expect(q.hand(0), [c('♠3')]);
    expect(q.hand(1), cs('♦3 ♦A'));
    expect(q.hand(2), cs('♥5 ♥6'));
    expect(q.hand(3), cs('♣5 ♣6'));
  });

  group('Förderkorb', () {
    test('holt die eigenen Karten zurück und hebt ihre Wirkung auf', () {
      final r = newRound([
        [mineLift, jailer, ...cs('♠3 ♠4 ♠5')],
        low,
        low,
        low,
      ])
        ..lay(0, [jailer])
        ..choose([2]);
      finish(r);
      expect(r.question!.ability, KroneAbility.mineLift);
      r.answer(0, [0]);
      expect(r.hand(0), containsAll([jailer, ...cs('♠3 ♠4 ♠5')]));
      expect(r.hand(0), isNot(contains(mineLift)));
      expect(r.spent, isNot(contains(jailer)));
      expect(r.lockedFor(2), 0);
      // Den Stich hat trotzdem niemand anderes gewonnen.
      expect(r.toMove, 0);
    });

    test('Den Stich hat dann, wer sonst am höchsten lag', () {
      final r = newRound([
        cs('♠3 ♠4 ♠5'),
        [mineLift, ...cs('♥9 ♥10')],
        cs('♣9 ♣10'),
        low,
      ])
        ..lay(0, [c('♠3')])
        ..lay(1, [c('♥9')]);
      finish(r);
      r.answer(1, [0]);
      expect(r.hand(1), cs('♥9 ♥10'));
      expect(r.toMove, 0);
    });

    test('Was den Besitzer gewechselt hat, wechselt zurück', () {
      final r = newRound([
        [mineLift, thief, ...cs('♠3 ♠4')],
        [c('♥A'), ...low],
        low,
        low,
      ])
        ..lay(0, [c('♠3')])
        ..lay(1, [c('♥A')]);
      finish(r);
      idle(r);
      expect(r.toMove, 1);
      r
        ..lay(1, [c('♦3')])
        ..pass(2)
        ..pass(3)
        ..lay(0, [thief]);
      finish(r);
      r.choose([c('♦3')]);
      expect(r.hand(0), contains(c('♦3')));
      r.answer(0, [0]);
      expect(r.hand(0), isNot(contains(c('♦3'))));
      expect(r.hand(0), contains(thief));
      expect(r.toMove, 1);
    });

    test('holt einen Piraten auch von einer Kapitänin zurück', () {
      final gunner = c('♣B', pack: 7);
      final captain = c('♠D', pack: 7);
      final r = newRound([
        [gunner, mineLift, ...low],
        [kroneDeck[330 + 53], ...low],
        [captain, ...low],
        low,
      ])
        ..lay(0, [gunner])
        ..answer(0, [0])
        ..lay(2, [captain])
        ..answer(2, [0]);
      expect(r.laidBy(2), contains(gunner));
      while (r.question?.ability != KroneAbility.mineLift) {
        r.question != null ? r.answer(r.toMove!, []) : r.pass(r.toMove!);
      }
      r.answer(0, [0]);
      expect(r.hand(0), contains(gunner));
      expect(r.laidBy(2), isNot(contains(gunner)));
    });

    test('Auch ein Ort liegt danach nicht mehr da', () {
      final r = newRound([
        [mineLift, hotSpring, ...low],
        low,
        low,
        low,
      ])
        ..lay(0, [hotSpring]);
      finish(r);
      expect(r.laidBy(0), [hotSpring]);
      r.answer(0, [0]);
      expect(r.laidBy(0), isEmpty);
      expect(r.hand(0), contains(hotSpring));
    });
  });

  test('Grubenrettung: eine Karte aus der Zeit der Sperre, erneuert', () {
    for (var seed = 1; seed < 6; seed++) {
      final r = newRound(seed: seed, [
        [jailer, guard, ...cs('♠3 ♠4 ♠5 ♠6 ♠7 ♠8')],
        low,
        [mineRescue, ...cs('♣5 ♣6 ♣7')],
        low,
      ])
        ..lay(0, [jailer])
        ..choose([2]);
      final rounds = last<KroneJailed>(r).rounds;
      finish(r);
      if (rounds < 2) {
        expect(r.question!.cards, [jailer]);
        continue;
      }
      r.lay(0, [guard]);
      finish(r);
      for (var n = 3; n <= rounds; n++) {
        expect(r.question, isNull);
        playTrick(r, 0, c('♠$n'));
      }
      expect(r.question!.ability, KroneAbility.mineRescue);
      r.choose([guard]);
      expect(r.hand(2), contains(guard));
      expect(r.spent, isNot(contains(guard)));
      expect(r.hand(2), isNot(contains(mineRescue)));
    }
  });

  group('Leiterschacht', () {
    test('Eine Karte darf um eins höher oder niedriger sein', () {
      final now = KroneSituation(ladder: 1);
      List<(Rank, int)> read(String names) => [
            for (final p in now.readings(cs(names))) (p.rank, p.size),
          ];
      expect(read('♠7 ♥7 ♥8'), [(Rank.seven, 3)]);
      expect(read('♠7 ♥8'), [(Rank.seven, 2), (Rank.eight, 2)]);
      expect(read('♠7 ♥9'), isEmpty);
      expect(read('♠6 ♠7 ♥8'), isEmpty);
      final built = KroneSituation(ladder: 2);
      expect(built.readings(cs('♠6 ♠7 ♥8')).single.rank, Rank.seven);
      // Bei der Auswahl kommt jede Nachbarkarte vor.
      final plays = now.plays(cs('♠7 ♥7 ♥8 ♣8'));
      expect(
        plays.map((p) => p.cards.toSet()),
        containsAll([
          cs('♠7 ♥7 ♥8').toSet(),
          cs('♠7 ♥7 ♣8').toSet(),
          cs('♠7 ♥8 ♣8').toSet(),
        ]),
      );
    });

    test('gilt, solange er der aktive Ort ist', () {
      final r = newRound([
        [ladderShaft, ...cs('♠7 ♥8 ♠3')],
        low,
        low,
        low,
      ])
        ..lay(0, [ladderShaft]);
      finish(r);
      expect(as(r, 0, cs('♠7 ♥8')), isNotEmpty);
      expect(as(r, 1, cs('♦3 ♦4')), isEmpty);
    });
  });

  test('Dickschädel: nur zu Beginn oder mit den letzten Karten', () {
    final r = newRound([
      [stubborn, ...cs('♠3 ♠4')],
      [c('♥K'), ...low],
      low,
      low,
    ]);
    expect(as(r, 0, [stubborn]), hasLength(1));
    r.lay(0, [c('♠3')]);
    finish(r);
    expect(as(r, 0, [stubborn]), isEmpty);
    r.lay(0, [c('♠4')]);
    finish(r);
    expect(as(r, 0, [stubborn]), hasLength(1));
    r.lay(0, [stubborn]);
    expect(r.hasFinished(0), isTrue);
  });

  test('Dickschädel: auch zusammen mit den ersten Karten', () {
    final r = newRound([
      [stubborn, ...cs('♠D ♠3 ♠4')],
      low,
      low,
      low,
    ]);
    expect(as(r, 0, [stubborn, c('♠D')]), hasLength(1));
    expect(
      r.situation(0).plays(r.hand(0)).any(
            (p) => p.cards.contains(stubborn) && p.cards.length == 2,
          ),
      isTrue,
    );
  });

  test('Heilquelle: Was einem schadet, dauert eine Runde kürzer', () {
    for (var seed = 1; seed < 8; seed++) {
      final r = newRound(seed: seed, [
        [c('♠3'), ...low],
        [hotSpring, ...cs('♥3 ♥4 ♥5')],
        [jailer, ...low],
        low,
      ])
        ..lay(0, [c('♠3')])
        ..lay(1, [hotSpring]);
      finish(r);
      r
        ..lay(1, [c('♥3')])
        ..lay(2, [jailer])
        ..choose([1]);
      final jailed = last<KroneJailed>(r);
      expect(jailed.target, 1);
      finish(r);
      expect(
        r.lockedFor(1),
        jailed.rounds > 1 ? jailed.rounds - 1 : 1,
      );
    }
  });

  group('Bergecho', () {
    test('Was er anderen antut, trifft ihn selbst', () {
      final r = newRound([
        [echo, ...cs('♠3 ♠4')],
        [jailer, ...low],
        low,
        low,
      ])
        ..lay(0, [echo])
        ..choose([1]);
      expect(last<KroneCast>(r).target, 1);
      r
        ..lay(1, [jailer])
        ..choose([3]);
      expect(last<KroneJailed>(r).target, 1);
      expect(last<KroneJailed>(r).player, 0);
      expect(
        r.events.whereType<KroneFeat>().last.ability,
        KroneAbility.echo,
      );
    });

    test('Was ihm nur nützt, bleibt wie es ist', () {
      final r = newRound([
        [echo, ...cs('♠3 ♠4')],
        [warlock, ...low],
        low,
        low,
      ])
        ..lay(0, [echo])
        ..choose([1])
        ..lay(1, [warlock]);
      expect(r.events.whereType<KroneFeat>(), isEmpty);
    });
  });

  group('Goldzwerg', () {
    test('Eine Fähigkeit gleich zweimal, auch gegen zwei', () {
      final r = newRound([
        [goldDwarf, jailer, ...cs('♠3 ♠4')],
        low,
        low,
        low,
      ])
        ..lay(0, [goldDwarf]);
      expect(r.laidBy(0), [goldDwarf]);
      finish(r);
      r
        ..lay(0, [jailer])
        ..choose([1]);
      expect(r.question!.ability, KroneAbility.goldDwarf);
      expect(r.question!.cause, KroneAbility.jailer);
      expect(r.question!.isSecret, isFalse);
      r
        ..answer(0, [0])
        ..choose([2]);
      expect(
        [for (final e in r.events.whereType<KroneJailed>()) e.target],
        [1, 2],
      );
      expect(r.laidBy(0), isEmpty);
    });

    test('Der Bleizwerg kann ihn beenden', () {
      final r = newRound([
        [goldDwarf, c('♠3'), ...low],
        [leadDwarf, ...low],
        low,
        low,
      ])
        ..lay(0, [goldDwarf]);
      // Gegen den Goldzwerg darf er ihn auch gleich ablegen.
      expect(r.question!.player, 1);
      expect(r.question!.isSecret, isTrue);
      r.answer(1, []);
      finish(r);
      r
        ..lay(0, [c('♠3')])
        ..lay(1, [leadDwarf])
        ..answer(1, [1]);
      expect(r.laidBy(0), isEmpty);
    });
  });

  group('Bleizwerg', () {
    test('Bis zum Ende um eins niedriger, nur Joker nicht', () {
      final r = newRound([
        [leadDwarf, ...low],
        [c('♥9'), c('Joker'), ...low],
        low,
        low,
      ])
        ..lay(0, [leadDwarf])
        ..choose([1]);
      finish(r);
      r.lay(0, [c('♦3')]);
      expect(as(r, 1, [c('♥9')]), [(Rank.eight, 1)]);
      expect(as(r, 1, [c('Joker')]), [(Rank.joker, 1)]);
      expect(
        [
          for (final s in r.statuses)
            if (s.mark == KroneMark.leaden) (s.player, s.amount),
        ],
        [(1, 1)],
      );
    });

    test('Ist fertig, wer ihn gespielt hat, ist es vorbei', () {
      final r = newRound([
        [leadDwarf, c('♠3')],
        [c('♥9'), ...low],
        low,
        low,
      ])
        ..lay(0, [leadDwarf])
        ..choose([1]);
      finish(r);
      expect(r.situation(1).sag, 1);
      r.lay(0, [c('♠3')]);
      expect(r.hasFinished(0), isTrue);
      expect(r.situation(1).sag, 0);
      expect(r.statuses, isEmpty);
    });

    test('Eine andere Statue aus der Hand verhindert ihn', () {
      final r = newRound([
        [leadDwarf, ...low],
        low,
        [ironDwarf, ...low],
        low,
      ])
        ..lay(0, [leadDwarf])
        ..choose([1]);
      expect(r.question!.player, 2);
      r.choose([ironDwarf]);
      expect(r.hand(2), low);
      expect(r.statuses, isEmpty);
      expect(last<KroneFeat>(r).other, KroneAbility.leadDwarf);
    });
  });

  test('Silberzwerg: jedem eine andere Höhe, von zweien eine Karte', () {
    final r = newRound([
      [silverDwarf, ...low],
      cs('♥9 ♠9 ♦9 ♥A'),
      cs('♣9 ♣2'),
      cs('♣4 ♠4'),
    ])
      ..lay(0, [silverDwarf]);
    int rank(Rank rank) =>
        r.question!.options.indexWhere((o) => o.single == rank.index);
    expect(r.question!.to, 1);
    r.answer(0, [rank(Rank.nine)]);
    // Von dreien sucht er zwei aus.
    expect(r.question!.player, 1);
    r
      ..choose([c('♥9'), c('♦9')])
      ..choose([c('♦9')]);
    expect(r.hand(0), contains(c('♦9')));
    expect(r.question!.to, 2);
    // Die Neun ist schon genannt.
    expect(rank(Rank.nine), -1);
    r
      ..answer(0, [0])
      ..answer(0, [])
      ..answer(0, [0])
      ..choose([c('♣4')]);
    expect(r.hand(3), [c('♠4')]);
    expect(r.hand(2), hasLength(2));
  });

  group('Eisenzwerg', () {
    test('verteilt so viele Runden Sperre, wie der Würfel zeigt', () {
      final r = newRound([
        [ironDwarf, ...low],
        [figurehead, ...low],
        low,
        low,
      ])
        ..lay(0, [ironDwarf]);
      final rounds = last<KroneCast>(r).rounds;
      expect(rounds, inInclusiveRange(2, 5));
      expect(r.question!.count, rounds);
      r.choose([1]);
      for (var n = 1; n < rounds; n++) {
        r.choose([2]);
      }
      final jailed = {
        for (final e in r.events.whereType<KroneJailed>()) e.target: e.rounds,
      };
      expect(jailed, {1: 1, 2: rounds - 1});
    });
  });

  group('Grubenherr', () {
    test('borgt sich, was vor den anderen liegt, und gibt es zurück', () {
      final r = newRound([
        [c('♠3'), pitLord, ...cs('♠4 ♠5 ♠6 ♠7 ♠8 ♠9 ♠10')],
        [strengthBelt, ...low],
        low,
        low,
      ])
        ..lay(0, [c('♠3')])
        ..lay(1, [strengthBelt]);
      finish(r);
      expect(r.laidBy(1), [strengthBelt]);
      r.lay(1, [c('♦3')]);
      while (r.toMove != 0) {
        r.pass(r.toMove!);
      }
      r.lay(0, [pitLord]);
      final rounds = last<KroneCast>(r).rounds;
      expect(r.laidBy(0), [strengthBelt]);
      expect(r.laidBy(1), isEmpty);
      finish(r);
      for (var n = 0; n < rounds; n++) {
        expect(r.laidBy(0), [strengthBelt], reason: 'Runde $n');
        playTrick(r, 0, r.hand(0).first);
      }
      expect(r.laidBy(0), isEmpty);
      expect(r.laidBy(1), [strengthBelt]);
    });

    test('nimmt die Schaluppe: Ein Ort geht zu den anderen', () {
      final dinghy = c('♦D', pack: 7);
      final tiltyard = c('♥B', pack: 6);
      final grove = c('♦B', pack: 6);
      final r = newRound([
        [dinghy, tiltyard, grove, ...low],
        [pitLord, ...cs('♠4 ♠5 ♠6 ♠7 ♠8 ♠9 ♠10')],
        low,
        low,
      ]);
      for (final card in [dinghy, tiltyard, grove]) {
        playTrick(r, 0, card);
      }
      r
        ..lay(0, [c('♦3')])
        ..lay(1, [pitLord]);
      final rounds = last<KroneCast>(r).rounds;
      expect(r.laidBy(1), [dinghy]);
      expect(r.question!.player, 0);
      expect(r.question!.ability, KroneAbility.dinghy);
      expect(r.question!.cause, isNull);
      r.choose([tiltyard]);
      expect(r.closed, {tiltyard});
      while (r.toBeat != null) {
        r.pass(r.toMove!);
      }
      for (var n = 0; n < rounds; n++) {
        while (r.question != null) {
          r.answer(r.toMove!, []);
        }
        expect(r.laidBy(1), [dinghy], reason: 'Runde $n');
        r.lay(1, [r.hand(1).first]);
        while (r.toBeat != null) {
          r.question != null ? r.answer(r.toMove!, []) : r.pass(r.toMove!);
        }
      }
      expect(r.laidBy(0), contains(dinghy));
    });

    test('nimmt Erhöhungen mit und lässt Sperren ruhen', () {
      final r = newRound([
        [c('♠3'), pitLord, ...cs('♠4 ♠5 ♠6 ♠7 ♠8 ♠9 ♠10')],
        [warlock, ...low],
        low,
        low,
      ])
        ..lay(0, [c('♠3')])
        ..lay(1, [warlock]);
      if (r.question != null) r.answer(1, [0]);
      final shifted = last<KroneShifted>(r);
      finish(r);
      r.lay(1, [c('♦3')]);
      while (r.toMove != 0) {
        r.pass(r.toMove!);
      }
      if (shifted.rounds < 2) return;
      r.lay(0, [pitLord]);
      finish(r);
      expect(r.situation(0).shift, shifted.amount);
      expect(r.situation(1).shift, 0);
    });
  });

  test('Steinschlag: Wer sticht, sperrt alle, die vorher gelegt haben', () {
    final r = newRound([
      [rockfall, ...cs('♠A ♠2 ♠3')],
      cs('♥5 ♥6 ♥7'),
      cs('♣6 ♣7 ♣8'),
      cs('♦A ♦9 ♦K'),
    ])
      ..lay(0, [rockfall]);
    finish(r);
    final rounds = last<KroneCast>(r).rounds;
    expect(rounds, inInclusiveRange(1, 4));
    r
      ..lay(0, [c('♠3')])
      ..pass(1)
      ..pass(2)
      ..lay(3, [c('♦A')]);
    finish(r);
    expect(r.events.whereType<KroneJailed>(), isEmpty);
    expect(r.toMove, 3);
    if (rounds < 2) return;
    r
      ..lay(3, [c('♦9')])
      ..lay(0, [c('♠A')]);
    expect(last<KroneJailed>(r).target, 3);
    finish(r);
    expect(r.lockedFor(3), 1);
  });

  group('Nachbeben', () {
    test('Am Ende des Stichs noch einmal stechen', () {
      final r = newRound([
        [aftershock, c('Joker'), ...cs('♠3 ♠4')],
        cs('♥5 ♥6 ♥7'),
        low,
        low,
      ])
        ..lay(0, [c('♠3')])
        ..lay(1, [c('♥5')]);
      while (r.toMove != 0) {
        r.pass(r.toMove!);
      }
      expect(r.situation(0).only, aftershock);
      expect(as(r, 0, [c('Joker')]), isEmpty);
      r.lay(0, [aftershock]);
      expect(last<KroneTrickWon>(r).player, 0);
      expect(r.toMove, 0);
    });

    test('Auch wer den Stich schon hat, darf noch einmal', () {
      final r = newRound([
        [aftershock, c('Joker'), ...cs('♠3 ♠4')],
        low,
        low,
        low,
      ])
        ..lay(0, [c('♠3')]);
      while (r.toMove != 0) {
        r.pass(r.toMove!);
      }
      expect(r.situation(0).only, aftershock);
      r.lay(0, [aftershock]);
      expect(last<KroneTrickWon>(r).player, 0);
      expect(r.toMove, 0);
      expect(r.hand(0), hasLength(2));
    });

    test('Verzichten geht auch', () {
      final r = newRound([
        [aftershock, ...cs('♠3 ♠4')],
        cs('♥5 ♥6 ♥7'),
        low,
        low,
      ])
        ..lay(0, [c('♠3')])
        ..lay(1, [c('♥5')]);
      while (r.toMove != 0) {
        r.pass(r.toMove!);
      }
      r.pass(0);
      expect(last<KroneTrickWon>(r).player, 1);
      expect(r.toMove, 1);
      expect(r.hand(0), contains(aftershock));
    });
  });

  test('Die Schwarzmagierin verdoppelt den Bleizwerg', () {
    final r = newRound([
      [darkMage, leadDwarf, ...low],
      [c('♥9'), ...low],
      low,
      low,
    ])
      ..lay(0, [darkMage]);
    finish(r);
    r
      ..lay(0, [leadDwarf])
      ..choose([1]);
    finish(r);
    r.lay(0, [c('♦3')]);
    expect(as(r, 1, [c('♥9')]), [(Rank.seven, 1)]);
  });
}

final figurehead = c('♣D', pack: 2);
