import 'package:krone_core/krone_core.dart';
import 'package:test/test.dart';

import 'helpers.dart' hide cs;

// Hier behält Pack 10 seine Fähigkeiten, also nie `c` ohne `pack`.
Card t(String name) =>
    kroneDeck.firstWhere((c) => '$c' == name && kronePackOf(c) == 10);
final banner = t('♥B');
final tallier = t('♥D');
final rebel = t('♦D');
final seer = t('♣D');
final moonTemple = t('♠D');
final conqueror = t('♥K');
final tyrant = t('♦K');
final duelist = t('♣K');
final sunTemple = t('♠K');
final archmage = kroneDeck[495 + 52];
final minotaur = kroneDeck[495 + 53];
final hydra = kroneDeck[495 + 54];
final blackCat = c('♥D', pack: 9);
final spy = c('♣D', pack: 4);
final curseWeaver = c('♣D', pack: 3);
final siren = kroneDeck[55 + 54];
final masterBuilder = kroneDeck[275 + 53];

/// Karten ohne Fähigkeit: Zahlen, Asse und Zweier aus Pack 7.
Card n(String name) => c(name, pack: 7);
List<Card> cs(String names) => [for (final name in names.split(' ')) n(name)];

/// Lehnt alles ab und passt, bis neu angespielt wird.
void idle(KroneRound r) {
  while (r.toBeat != null || r.question != null) {
    r.question != null
        ? r.answer(r.toMove!, r.question!.optional ? [] : [0])
        : r.pass(r.toMove!);
  }
}

/// Passt, bis jemand gefragt wird, den [ability] etwas angeht.
void until(KroneRound r, KroneAbility ability) {
  while (r.question?.ability != ability) {
    r.question != null
        ? r.answer(r.toMove!, r.question!.optional ? [] : [0])
        : r.pass(r.toMove!);
  }
}

KroneStatus? status(KroneRound r, int player, KroneMark mark) =>
    r.statuses.where((s) => s.player == player && s.mark == mark).firstOrNull;

void main() {
  test('jede Bildkarte hat eine Fähigkeit, sonst keine', () {
    final gifted = kroneDeck.where((c) => kroneAbilityOf(c) != null).toList();
    expect(gifted, hasLength(15 * kronePacksWithAbilities));
    expect(gifted.map(kronePackOf).toSet(), {
      for (var pack = 1; pack <= 10; pack++) pack,
    });
    expect(gifted.map(kroneAbilityOf).toSet(), KroneAbility.values.toSet());
    expect(gifted.every((c) => c.rank.index >= Rank.jack.index), isTrue);
  });

  test('Fahnenträger: Je zwei Buben seiner Farbe erhöhen und zählen mehr', () {
    List<(Rank, int)> as(List<Card> cards, {Set<Card> spent = const {}}) => [
          for (final r in KroneSituation(spent: spent).readings(cards))
            (r.rank, r.size),
        ];
    final heart = a('♥B');
    final club = a('♣B');
    final gone = {heart, club};
    expect(as([banner]), [(Rank.jack, 1)]);
    expect(as([banner, club], spent: gone), [(Rank.jack, 2)]);
    expect(
      as([banner, heart], spent: gone),
      unorderedEquals([(Rank.queen, 2), (Rank.queen, 3)]),
    );
    // Vier seiner Farbe: zwei höher und bis zu zwei mehr.
    final four = [
      banner,
      heart,
      c('♥B', pack: 2),
      c('♥B', pack: 3),
    ];
    expect(
      as(four, spent: four.skip(1).toSet()),
      unorderedEquals([(Rank.king, 4), (Rank.king, 5), (Rank.king, 6)]),
    );
    // Zu zweit stechen sie auch drei Buben.
    final now = KroneSituation(
      toBeat: KronePlayed(1, [a('♠B')], size: 3),
      spent: {heart, club},
    );
    final hand = [banner, heart, club];
    expect(now.plays(hand).map((p) => p.cards.toSet()), [
      {banner, heart},
      hand.toSet(),
    ]);
  });

  test('Sammlerin: zählt Stiche und wirkt so viele Runden', () {
    final r = newRound([
      [tallier, ...cs('♠3 ♥2 ♦2 ♣9')],
      cs('♠4 ♥4 ♦4 ♣4'),
      cs('♠5 ♥5 ♦5 ♣5'),
      cs('♠6 ♥6 ♦6 ♣6'),
    ]);
    r.lay(0, [n('♥2')]);
    idle(r);
    r.lay(0, [n('♦2')]);
    idle(r);
    // Mit dem Stich, den die Startkarte nicht hat: zwei.
    expect(r.uses[tallier], 2);
    r.lay(0, [tallier]);
    expect(r.question!.options, [
      [2, 0, 2],
      [0, 2, 2],
      [1, 1, 2],
    ]);
    r.answer(0, [2]);
    expect(status(r, 0, KroneMark.raised)!.amount, 1);
    expect(status(r, 0, KroneMark.more)!.amount, 1);
    expect(status(r, 0, KroneMark.more)!.rounds, 2);
  });

  group('Rebellin', () {
    test('hilft nicht, wenn man gesperrt ist', () {
      final r = newRound(seed: 2, [
        [jailer, ...cs('♠3 ♥3 ♦3')],
        [rebel, ...cs('♠4 ♥4')],
        cs('♠5 ♥5 ♦5'),
        cs('♠6 ♥6 ♦6'),
      ]);
      r.lay(0, [jailer]);
      r.choose([1]);
      idle(r);
      final locked = r.lockedFor(1);
      expect(locked, greaterThan(0));
      r.lay(0, [n('♠3')]);
      expect(r.toMove, isNot(1));
      expect(r.situation(1).readings([rebel]), isEmpty);
    });

    test('Niemand kann sie verbieten', () {
      final now = KroneSituation(bans: [rebel], silenced: true);
      expect(now.isBanned(rebel), isFalse);
      expect(now.abilityOf(rebel), KroneAbility.rebel);
      expect(
        KroneSituation(sealed: {Rank.queen}).readings([rebel]),
        isNotEmpty,
      );
    });

    test('macht rückgängig, dass die eigenen Karten weniger zählen', () {
      final r = newRound([
        [blackCat, ...cs('♠3 ♥3')],
        [rebel, ...cs('♠4 ♥4 ♠2')],
        cs('♠5 ♥5'),
        cs('♠6 ♥6'),
      ]);
      r.lay(0, [blackCat]);
      r.choose([1]);
      idle(r);
      r.lay(0, [n('♠3')]);
      expect(status(r, 1, KroneMark.fewer), isNotNull);
      r.lay(1, [rebel]);
      expect(status(r, 1, KroneMark.fewer), isNull);
    });
  });

  group('Seherin', () {
    KroneRound seen(Card named, List<Card> other) {
      final r = newRound([
        [seer, ...cs('♠3 ♥3 ♦3')],
        [named, ...other],
        cs('♠5 ♥5 ♦5'),
        cs('♠6 ♥6 ♦6'),
      ]);
      r.lay(0, [seer]);
      expect(r.question!.cards, isNot(contains(n('♠3'))));
      r.choose([named]);
      idle(r);
      return r;
    }

    test('bekommt die Karte, sobald sie gespielt wurde, wieder frisch', () {
      final r = seen(jailer, cs('♠4 ♥4'));
      r.lay(0, [n('♠3')]);
      r.lay(1, [jailer]);
      // Der andere darf sie noch nutzen.
      r.choose([2]);
      expect(r.events.whereType<KroneJailed>().single.target, 2);
      idle(r);
      expect(r.hand(0), contains(jailer));
      expect(r.spent, isNot(contains(jailer)));
      expect(
        r.events.whereType<KroneTaken>().single.ability,
        KroneAbility.seer,
      );
    });

    test('Was liegen bleibt, bekommt sie erst danach', () {
      final r = seen(hydra, cs('♠4 ♥4'));
      r.lay(0, [n('♠3')]);
      r.lay(1, [hydra]);
      idle(r);
      expect(r.laidBy(1), [hydra]);
      expect(r.hand(0), isNot(contains(hydra)));
    });

    test('verfällt, wenn man sie schon früher bekommt', () {
      final r = newRound([
        [seer, collector, ...cs('♠3 ♥3 ♦3')],
        cs('♠2 ♠4 ♥4'),
        cs('♠5 ♥5 ♦5'),
        cs('♠6 ♥6 ♦6'),
      ]);
      r.lay(0, [seer]);
      r.choose([
        r.question!.cards.firstWhere((c) => kroneSameCard(c, n('♠2'))),
      ]);
      until(r, KroneAbility.collector);
      r.choose([1]);
      expect(r.hand(0), contains(n('♠2')));
      idle(r);
      r.lay(0, [n('♠2')]);
      idle(r);
      expect(r.hand(0), isNot(contains(n('♠2'))));
    });
  });

  group('Tempel', () {
    test('Mondtempel: verlängert um eine Runde und kostet eine Karte', () {
      final flag = kroneDeck[220 + 52];
      late KroneRound r;
      for (var seed = 1;; seed++) {
        r = newRound(seed: seed, [
          [moonTemple, flag, tallier, juggler, ...cs('♠3 ♥3 ♦3 ♠2')],
          cs('♠4 ♥4 ♦4 ♣4 ♥9'),
          cs('♠5 ♥5 ♦5 ♣5 ♦9'),
          cs('♠6 ♥6 ♦6 ♣6 ♣9'),
        ]);
        r.lay(0, [moonTemple]);
        idle(r);
        expect(r.laidBy(0), [moonTemple]);
        r.lay(0, [flag]);
        if (r.events.whereType<KroneCast>().last.rounds == 3) break;
      }
      idle0(r);
      expect(r.question!.ability, KroneAbility.moonTemple);
      expect(r.question!.cards, [flag]);
      expect(status(r, 0, KroneMark.more)!.rounds, 3);
      r.choose([flag]);
      expect(r.question!.isGift, isTrue);
      expect(r.question!.cards, unorderedEquals([tallier, juggler, n('♠2')]));
      r.choose([juggler]);
      expect(r.hand(0), isNot(contains(juggler)));
      expect(status(r, 0, KroneMark.more)!.rounds, 4);
      expect(r.question, isNull);
      r.lay(0, [n('♠2')]);
      idle0(r);
      // Jede Zeit nur einmal.
      expect(r.question, isNull);
    });

    test('Sonnentempel: fordert in der Zwischenrunde eine Höhe', () {
      final r = newRound([
        [sunTemple, ...cs('♠3 ♥3 ♦3')],
        cs('♠4 ♥4 ♦A'),
        cs('♠5 ♥5 ♦5'),
        cs('♠6 ♥6 ♦6'),
      ]);
      r.lay(0, [sunTemple]);
      while (r.question == null) {
        r.pass(r.toMove!);
      }
      expect(r.question!.ability, KroneAbility.sunTemple);
      r.choose([1]);
      expect(r.question!.options, hasLength(8));
      r.answer(0, [Rank.four.index]);
      expect(r.question!.player, 1);
      r.choose([n('♥4')]);
      expect(r.hand(0), contains(n('♥4')));
      // Solange der Mondtempel fehlt, nur von einem.
      expect(r.question, isNull);
      expect(r.toMove, 0);
    });

    test('Sind beide aktiv, auch beim Stechen', () {
      final r = newRound([
        [moonTemple, masterBuilder, ...cs('♠3 ♥3 ♦3')],
        [sunTemple, ...cs('♠4 ♥4 ♠2')],
        cs('♠5 ♥5 ♦5'),
        cs('♠6 ♥6 ♦6'),
      ]);
      r.lay(0, [moonTemple]);
      r.lay(1, [sunTemple]);
      while (r.question == null) {
        r.pass(r.toMove!);
      }
      // Beide wurden ausgespielt: bei jedem Mitspieler.
      expect(r.question!.players, [2, 3, 0]);
      r.choose([2]);
      r.answer(1, []);
      idle(r);
      r.lay(1, [n('♠4')]);
      r.lay(2, [n('♠5')]);
      r.lay(3, [n('♠6')]);
      expect(r.question, isNull);
      idle(r);
      r.lay(3, [n('♥6')]);
      r.pass(0);
      r.lay(1, [n('♠2')]);
      expect(r.question!.ability, KroneAbility.sunTemple);
      expect(r.question!.to, 3);
      r.answer(1, [Rank.six.index]);
      expect(r.hand(1), contains(n('♦6')));
    });
  });

  test('Eroberer: Die alte Wirkung endet, die neue nutzt der Stecher', () {
    final r = newRound([
      [...cs('♠3 ♥3 ♦3')],
      [conqueror, ...cs('♠2 ♥4 ♦4')],
      [blackCat, ...cs('♠5 ♥5')],
      cs('♠6 ♥6 ♦6'),
    ]);
    r.lay(0, [n('♠3')]);
    r.lay(1, [conqueror]);
    idle(r);
    r.lay(1, [n('♥4')]);
    r.lay(2, [n('♠5')]);
    idle(r);
    r.lay(2, [blackCat]);
    r.choose([3]);
    expect(status(r, 3, KroneMark.fewer), isNotNull);
    r.lay(1, [n('♠2')]);
    expect(r.question!.ability, KroneAbility.conqueror);
    r.choose([blackCat]);
    expect(status(r, 3, KroneMark.fewer), isNull);
    expect(r.question!.ability, KroneAbility.blackCat);
    expect(r.question!.player, 1);
    r.choose([2]);
    expect(status(r, 2, KroneMark.fewer), isNotNull);
    expect(r.laidBy(1), isEmpty);
  });

  test('Tyrann: viermal zeigen lassen, ablegen oder verteilen', () {
    final r = newRound([
      [tyrant, n('♠3')],
      [juggler, blackCat, ...cs('♠4')],
      [spy, ...cs('♠5')],
      cs('♠6 ♥6'),
    ]);
    r.lay(0, [tyrant]);
    // Platz 3 hat keine Karte mit Fähigkeit.
    expect(r.question!.players, [1, 2]);
    r.choose([1]);
    expect(r.question!.player, 1);
    r.choose([blackCat]);
    expect(r.question!.players, [0, 1, 2, 3]);
    expect(r.question!.cards, [blackCat]);
    r.choose([3]);
    expect(r.hand(3), contains(blackCat));
    r.choose([1]);
    r.answer(0, []);
    expect(r.hand(1), [n('♠4')]);
    expect(r.events.whereType<KroneDiscarded>().last.cards, [juggler]);
    expect(r.events.whereType<KroneDeclined>(), isEmpty);
    r.choose([2]);
    r.choose([2]);
    expect(r.hand(2), contains(spy));
    r.choose([3]);
    r.choose([0]);
    expect(r.hand(0), contains(blackCat));
    expect(r.question, isNull);
  });

  group('Duellant', () {
    test('noch einmal am Ende des Stichs', () {
      final r = newRound([
        [duelist, ...cs('♠3 ♥3 ♠2')],
        cs('♠4 ♥4 ♦4'),
        cs('♠5 ♥5 ♦5'),
        cs('♠6 ♥6 ♦6'),
      ]);
      r.lay(0, [duelist]);
      idle(r);
      r.lay(0, [n('♠3')]);
      r.lay(1, [n('♠4')]);
      r.lay(2, [n('♠5')]);
      r.pass(3);
      expect(r.question!.ability, KroneAbility.duelist);
      r.answer(0, [0]);
      expect(r.toMove, 0);
      r.lay(0, [n('♠2')]);
      expect(r.events.whereType<KroneTrickWon>().last.player, 0);
      expect(r.laidBy(0), isEmpty);
    });

    test('kommt am Ende des Stichs direkt aus der Hand', () {
      final r = newRound([
        [duelist, ...cs('♠3 ♥3 ♠2')],
        cs('♠4 ♥4 ♦4'),
        cs('♠5 ♥5 ♦5'),
        cs('♠6 ♥6 ♦6'),
      ]);
      r.lay(0, [n('♠3')]);
      r.lay(1, [n('♠4')]);
      r.pass(2);
      r.pass(3);
      final q = r.question!;
      expect(q.ability, KroneAbility.duelist);
      expect(q.cards, [duelist]);
      r.answer(0, [0]);
      expect(r.hand(0), isNot(contains(duelist)));
      expect(r.laidBy(0), isEmpty);
      expect(r.toMove, 0);
      r.lay(0, [n('♠2')]);
      expect(r.events.whereType<KroneTrickWon>().last.player, 0);
    });

    test('Wer damit nicht stechen könnte, wird nicht gefragt', () {
      final r = newRound([
        [duelist, ...cs('♠3 ♥3')],
        cs('♠4 ♥4 ♦A'),
        cs('♠5 ♥5 ♦5'),
        cs('♠6 ♥6 ♦6'),
      ]);
      r.lay(0, [n('♠3')]);
      r.lay(1, [n('♦A')]);
      idle(r);
      expect(r.hand(0), contains(duelist));
      expect(r.events.whereType<KroneTrickWon>().last.player, 1);
    });

    test('Kann man danach nicht mehr stechen, ist der Stich zu Ende', () {
      final mimic = kroneDeck
          .firstWhere((c) => kroneAbilityOf(c) == KroneAbility.doppelganger);
      final r = newRound([
        [duelist, mimic, ...cs('♠3 ♥3 ♠5')],
        [siren, ...cs('♠4 ♥4')],
        cs('♥5 ♦5 ♣5'),
        [dragon, ...cs('♦3 ♦6')],
      ]);
      r.lay(0, [n('♠3')]);
      r.pass(1);
      r.pass(2);
      r.lay(3, [dragon]);
      idle(r);
      r.lay(3, [n('♦3')]);
      r.lay(0, [n('♠5')]);
      r.lay(1, [siren]);
      r.answer(1, []);
      // Bis jetzt wäre der Doppelgänger ein Drache, danach ein Duellant.
      expect(r.question!.ability, KroneAbility.duelist);
      r.answer(0, [0]);
      expect(r.events.whereType<KroneTrickWon>().last.player, 1);
      expect(r.toMove, 1);
    });

    test('Wer nicht gelegt hat, wird nicht gefragt', () {
      final r = newRound([
        [duelist, ...cs('♠3 ♥3 ♠2')],
        cs('♠4 ♥4 ♦4 ♠A'),
        cs('♠5 ♥5 ♦5'),
        cs('♠6 ♥6 ♦6'),
      ]);
      r.lay(0, [duelist]);
      r.lay(1, [n('♠A')]);
      idle(r);
      r.lay(1, [n('♠4')]);
      r.pass(2);
      r.pass(3);
      r.pass(0);
      expect(r.question, isNull);
      expect(r.laidBy(0), [duelist]);
    });
  });

  group('Erzmagier', () {
    KroneRound magic({int rounds = 2}) {
      for (var seed = 1;; seed++) {
        final r = newRound(
          [
            [blackCat, archmage, ...cs('♠3 ♥3 ♦3 ♣3')],
            cs('♠4 ♥4 ♦4'),
            cs('♠5 ♥5 ♦5'),
            cs('♠6 ♥6 ♦6'),
          ],
          seed: seed,
        );
        r.lay(0, [blackCat]);
        r.choose([1]);
        idle(r);
        r.lay(0, [archmage]);
        if (r.events.whereType<KroneCast>().last.roll == rounds) return r;
      }
    }

    test('ahmt jede Runde etwas nach, jede Fähigkeit nur einmal', () {
      final r = magic();
      while (r.question == null) {
        r.pass(r.toMove!);
      }
      expect(r.question!.ability, KroneAbility.archmage);
      expect(r.question!.cards.map(kroneAbilityOf), [KroneAbility.blackCat]);
      r.answer(0, [0]);
      expect(r.question!.ability, KroneAbility.blackCat);
      r.choose([2]);
      expect(status(r, 2, KroneMark.fewer)!.amount, 2);
      expect(r.laidBy(0), [archmage]);
      expect(r.uses[archmage], 2);
      r.lay(0, [n('♠3')]);
      idle(r);
      // Sonst wurde nichts ausgespielt.
      expect(r.question, isNull);
      expect(r.laidBy(0), [archmage]);
      r.lay(0, [n('♥3')]);
      idle(r);
      expect(r.laidBy(0), isEmpty);
    });
  });

  group('Minotaurus', () {
    test('sperrt vor dem Stich, nur nicht den, der anspielt', () {
      final r = newRound([
        [minotaur, ...cs('♠3 ♥3 ♦3 ♣3')],
        cs('♠4 ♥4 ♦4'),
        cs('♠5 ♥5 ♦5'),
        cs('♠6 ♥6 ♦6'),
      ]);
      r.lay(0, [minotaur]);
      while (r.question == null) {
        r.pass(r.toMove!);
      }
      expect(r.uses[minotaur], 6);
      expect(r.question!.players, [1, 2, 3]);
      r.choose([1]);
      r.choose([2]);
      // Einer muss noch mitspielen.
      expect(r.question, isNull);
      r.lay(0, [n('♠3')]);
      expect(r.toMove, 3);
      expect(lockedOut(r), [1, 2]);
      r.lay(3, [n('♠6')]);
      expect(r.question!.players, unorderedEquals([1, 2]));
      r.choose([1]);
      r.choose([2]);
      expect(r.toMove, 3);
      r.lay(3, [n('♥6')]);
      expect(r.uses[minotaur], 2);
    });

    test('Der Drache hilft dagegen nicht, er lag schon vorher da', () {
      final r = newRound([
        [minotaur, ...cs('♠3 ♥3 ♦3 ♣3')],
        [dragon, ...cs('♠4 ♥4')],
        cs('♠5 ♥5 ♦5'),
        cs('♠6 ♥6 ♦6'),
      ]);
      r.lay(0, [minotaur]);
      while (r.question == null) {
        r.pass(r.toMove!);
      }
      r.choose([1]);
      r.answer(0, []);
      r.lay(0, [n('♠3')]);
      expect(r.situation(1).barred, isTrue);
      expect(r.toMove, 2);
    });
  });

  group('Hydra', () {
    test('Zwei Fähigkeiten muss jeder opfern', () {
      final r = newRound([
        [hydra, ...cs('♠3 ♥3 ♦3')],
        [spy, curseWeaver, ...cs('♠4')],
        cs('♠5 ♥5 ♦5'),
        cs('♠6 ♥6 ♦6'),
      ]);
      r.lay(0, [hydra]);
      expect(status(r, 1, KroneMark.cowed)!.amount, 2);
      expect(status(r, 0, KroneMark.cowed), isNull);
      idle(r);
      r.lay(0, [n('♠3')]);
      expect(r.situation(1).silenced, isTrue);
      r.lay(1, [spy, curseWeaver]..length = 1);
      expect(r.question, isNull);
      expect(status(r, 1, KroneMark.cowed)!.amount, 1);
      idle(r);
      r.lay(1, [curseWeaver]);
      expect(status(r, 1, KroneMark.cowed), isNull);
      expect(status(r, 2, KroneMark.cowed)!.amount, 2);
      expect(r.laidBy(0), [hydra]);
    });
  });
}

/// Passt, bis neu angespielt oder jemand gefragt wird.
void idle0(KroneRound r) {
  while (r.toBeat != null && r.question == null) {
    r.pass(r.toMove!);
  }
}
