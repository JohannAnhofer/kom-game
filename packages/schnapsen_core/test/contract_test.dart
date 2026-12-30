import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:schnapsen_core/schnapsen_core.dart';
import 'package:test/test.dart';

import 'match_test.dart' show card, cards;

/// Der Rufer sitzt auf Platz 0, danach kommen 1 und 2.
ContractMatch _deal(String a, String b, String c, String talon) {
  final hands = [cards(a), cards(b), cards(c)];
  final deck = [
    for (final h in hands) ...h.take(3),
    ...cards(talon),
    for (final h in hands) ...h.skip(3),
  ];
  expect(deck.toSet(), hasLength(20));
  return ContractMatch(ContractSeats.three, firstDealer: 2)..deal(deck);
}

/// Herz ist Trumpf; der Rufer ist stark in Herz.
ContractMatch _usual() => _deal(
      'hA hK hD pA pX kB',
      'hX hB pK kD kK cB',
      'pD pB kX kA cA cX',
      'cK cD',
    );

/// Niemand spritzt.
void _noKontra(ContractMatch m) {
  while (m.board.step == ContractStep.kontra) {
    m.kontra(m.toMove!, said: false);
  }
}

void _playAll(ContractMatch m, [int Function(int)? pick]) {
  while (m.toMove != null) {
    final legal = m.legalCards();
    m.play(m.toMove!, legal[pick?.call(legal.length) ?? 0]);
  }
}

void main() {
  test('der Rufer sieht erst drei Karten und bestimmt den Trumpf', () {
    final m = _usual();
    expect(m.board.caller, 0);
    expect(m.hand(0), cards('hA hK hD'));
    expect(m.hand(1), hasLength(3));
    expect(
        () => m.nameTrump(0, card('pA')), throwsA(isA<IllegalMoveException>()));
    expect(
        () => m.nameTrump(1, card('hX')), throwsA(isA<IllegalMoveException>()));
    m.nameTrump(0, card('hK'));
    expect(m.board.calledSuit, Suit.hearts);
    expect(m.hand(0), hasLength(6));
  });

  test('aufschlagen: die vierte Karte entscheidet', () {
    final m = _usual()..nameTrump(0);
    expect(m.board.calledSuit, Suit.spades);
    expect((m.events.single as ContractTrumpNamed).turned, card('pA'));
  });

  test('die aufgeschlagene Karte liegt offen, bis ausgespielt wird', () {
    final m = _usual();
    expect(m.board.turnedUp, isNull);
    m.nameTrump(0);
    void open() {
      expect(m.board.turnedUp, card('pA'));
      // Auch wer erst jetzt dazukommt, sieht sie.
      for (var p = 0; p < 3; p++) {
        expect(
          ContractBoard.after(m.seats, 0, m.eventsFor(p)).turnedUp,
          card('pA'),
        );
      }
    }

    open();
    for (var p = 0; p < 3; p++) {
      m.bid(p);
      open();
    }
    m.discard(0, m.hand(0).where((c) => c != card('pA')).take(2).toList());
    open();
    for (final p in [1, 2]) {
      m.kontra(p, said: false);
      open();
    }
    m.play(0, m.legalCards().first);
    expect(m.board.turnedUp, isNull);
  });

  test('ein gerufener Trumpf zeigt keine Karte', () {
    final m = _usual()..nameTrump(0, card('hA'));
    expect(m.board.turnedUp, isNull);
  });

  group('Ansagen', () {
    test('ohne Ansage spielt der Rufer allein ein normales Spiel', () {
      final m = _usual()..nameTrump(0, card('hA'));
      m
        ..bid(0)
        ..bid(1)
        ..bid(2);
      expect(m.board.step, ContractStep.discard);
      expect(m.board.declarer, 0);
      expect(m.hand(0), hasLength(8));
      m.discard(0, cards('kB cD'));
      _noKontra(m);
      expect(m.toMove, 0);
      expect(m.hand(0), hasLength(6));
    });

    test('nur höhere Spiele, und nur wer darf', () {
      final m = _usual()..nameTrump(0, card('hA'));
      List<Contract> withTalon(int p) => [
            for (final c in m.biddable(p))
              if (!c.fromHand) c.contract,
          ];
      expect(withTalon(0), [
        Contract.bettler,
        Contract.schnapser,
        Contract.zehnergang,
        Contract.gang,
        Contract.bauernschnapser,
      ]);
      m.bid(0, Contract.schnapser.plain);
      expect(withTalon(1), [
        Contract.zehnergang,
        Contract.gang,
        Contract.kontraschnapser,
        Contract.kontrabauernschnapser,
      ]);
      expect(() => m.bid(1, Contract.bettler.plain),
          throwsA(isA<IllegalMoveException>()));
      m
        ..bid(1)
        ..bid(2, Contract.kontraschnapser.plain);
      // Ein Bauernschnapser ist gleich viel wert und geht nur von der Hand.
      expect(m.biddable(0), [Contract.bauernschnapser.fromHand]);
      // Platz 1 hat schon weiter gesagt und kommt nicht mehr dran.
      m.bid(0);
      expect(m.board.contract, Contract.kontraschnapser);
      expect(m.board.declarer, 2);
      m.discard(2, cards('pD pB'));
      _noKontra(m);
      expect(m.toMove, 0, reason: 'Mit Trumpf spielt der Rufer an');
    });

    test('ohne Trumpf spielt der Alleinspieler an', () {
      final m = _usual()
        ..nameTrump(0, card('hA'))
        ..bid(0)
        ..bid(1)
        ..bid(2, Contract.gang.plain);
      m.discard(2, cards('pD pB'));
      _noKontra(m);
      expect(m.toMove, 2);
      expect(m.board.trump, isNull);
    });

    test('Ringerl nur mit allen fünf Karten einer Farbe', () {
      final m = _deal(
        'hA hK hX hD hB kA',
        'pA pK pX pD pB cA',
        'kK kX kD kB cX cK',
        'cD cB',
      )..nameTrump(0, card('hA'));
      expect(m.biddable(0), contains(Contract.trumpfringerl.plain));
      expect(m.biddable(0), isNot(contains(Contract.farbenringerl.plain)));
      m.bid(0);
      expect(m.biddable(1), contains(Contract.farbenringerl.plain));
      expect(m.biddable(1), isNot(contains(Contract.trumpfringerl.plain)));
      m
        ..bid(1, Contract.farbenringerl.plain)
        ..bid(2);
      expect(() => m.discard(1, cards('pB cD')),
          throwsA(isA<IllegalMoveException>()));
      m.discard(1, cards('cD cB'));
      _noKontra(m);
      for (var i = 0; i < 5; i++) {
        m.play(1, m.hand(1).firstWhere((c) => c.suit == Suit.spades));
        m
          ..play(2, m.legalCards().first)
          ..play(0, m.legalCards().first);
      }
      _playAll(m);
      expect(m.board.result!.declarerWon, isTrue);
      expect(m.scores, [0, 18, 0]);
    });
  });

  group('nach „weiter“ ist man draußen', () {
    test('der Rufer kann nicht mehr überbieten', () {
      final m = _usual()
        ..nameTrump(0, card('hA'))
        ..bid(0)
        ..bid(1, Contract.bettler.plain);
      expect(m.toMove, 2);
      m.bid(2);
      expect(m.board.step, ContractStep.discard);
      expect(m.board.declarer, 1);
      // Wer angesagt hat, darf nach dem Talon weiter erhöhen.
      expect(m.biddable(1), contains(Contract.gang.plain));
    });

    test('auch nach dem normalen Spiel ohne Talon', () {
      final m = _usual()
        ..nameTrump(0, card('hA'))
        ..bid(0, Contract.normal.fromHand)
        ..bid(1, Contract.bettler.plain)
        ..bid(2);
      expect(m.board.declarer, 1);
      expect(m.board.step, ContractStep.discard);
    });

    test('wer überboten wurde, darf noch höher ansagen', () {
      final m = _usual()
        ..nameTrump(0, card('hA'))
        ..bid(0, Contract.bettler.plain)
        ..bid(1)
        ..bid(2, Contract.zehnergang.plain);
      expect(m.toMove, 0);
      m.bid(0, Contract.gang.plain);
      expect(m.toMove, 2, reason: 'Platz 1 ist draußen');
      m.bid(2);
      expect(m.board.declarer, 0);
      expect(m.board.contract, Contract.gang);
    });
  });

  group('von der Hand', () {
    test('sticht dasselbe Spiel mit Talon, und der Talon bleibt liegen', () {
      final m = _usual()..nameTrump(0, card('hA'));
      m.bid(0, Contract.gang.plain);
      expect(m.biddable(1), contains(Contract.gang.fromHand));
      expect(m.biddable(1), isNot(contains(Contract.gang.plain)));
      m
        ..bid(1, Contract.gang.fromHand)
        ..bid(2)
        ..bid(0);
      expect(m.board.declarer, 1);
      expect(m.hand(1), hasLength(6));
      expect(m.events.whereType<ContractTalonTaken>(), isEmpty);
      _noKontra(m);
      expect(m.toMove, 1);
      m.play(1, card('cB'));
      _playAll(m);
      expect(m.board.result!.declarerWon, isFalse);
      expect(m.scores, [10, 0, 10]);
    });

    test('auch das normale Spiel, aber nur der Rufer', () {
      final m = _usual()..nameTrump(0, card('hA'));
      expect(m.biddable(0), contains(Contract.normal.fromHand));
      expect(m.biddable(0), isNot(contains(Contract.normal.plain)));
      m.bid(0, Contract.normal.fromHand);
      expect(m.biddable(1).map((c) => c.contract),
          isNot(contains(Contract.normal)));
      m
        ..bid(1)
        ..bid(2);
      _noKontra(m);
      m
        ..play(0, card('hA'))
        ..play(1, card('hX'))
        ..play(2, m.legalCards().first)
        ..play(0, card('hD'))
        ..play(1, card('hB'))
        ..play(2, m.legalCards().first)
        ..claim(0);
      expect(m.board.result!.points, 4, reason: 'Ohne Stich 3 und eins dazu');
      expect(m.scores, [4, 0, 0]);
    });
  });

  group('Spritzen', () {
    ContractMatch bettler() => _usual()
      ..nameTrump(0, card('hA'))
      ..bid(0, Contract.bettler.plain)
      ..bid(1)
      ..bid(2)
      ..discard(0, cards('pX kB'));

    test('jeder Gegner darf, dann der Alleinspieler zurück', () {
      final m = bettler();
      expect(m.toMove, 1);
      expect(() => m.play(0, card('hA')), throwsA(isA<IllegalMoveException>()));
      m.kontra(1, said: false);
      expect(m.toMove, 2);
      m.kontra(2, said: true);
      expect(m.board.factor, 2);
      expect(m.toMove, 0);
      m.kontra(0, said: true);
      expect(m.board.factor, 4);
      expect(m.board.step, ContractStep.play);
      m
        ..play(0, card('hA'))
        ..play(1, card('hX'))
        ..play(2, m.legalCards().first);
      expect(m.scores, [0, 16, 16]);
    });

    test('ohne Spritzen gibt es kein Zurückspritzen', () {
      final m = bettler()
        ..kontra(1, said: false)
        ..kontra(2, said: false);
      expect(m.board.step, ContractStep.play);
      expect(m.board.factor, 1);
      expect(m.toMove, 0);
    });
  });

  group('66 melden', () {
    ContractMatch normal() {
      final m = _usual()
        ..nameTrump(0, card('hA'))
        ..bid(0)
        ..bid(1)
        ..bid(2)
        ..discard(0, cards('kB cD'));
      _noKontra(m);
      return m
        ..play(0, card('hA'))
        ..play(1, card('hX'))
        ..play(2, m.legalCards().first);
    }

    test('die Runde läuft weiter, bis sich jemand meldet', () {
      final m = normal();
      m.play(0, card('hD'));
      expect(m.board.eyes(0), greaterThanOrEqualTo(63));
      m
        ..play(1, card('hB'))
        ..play(2, m.legalCards().first);
      expect(m.board.eyes(0), greaterThanOrEqualTo(66));
      expect(m.phase, SchnapsenPhase.playing);
      m.claim(0);
      expect(m.board.claimFailed, isFalse);
      expect(m.scores, [3, 0, 0]);
    });

    test('wer sich verzählt, schenkt beiden Gegnern Punkte', () {
      final m = normal()..claim(0);
      expect(m.board.claimFailed, isTrue);
      expect(m.scores, [0, 3, 3]);
    });

    test('nicht ohne Stich und nicht in Spielen ohne Augen', () {
      final m = _usual()
        ..nameTrump(0, card('hA'))
        ..bid(0, Contract.bauernschnapser.plain)
        ..bid(1)
        ..bid(2)
        ..discard(0, cards('kB cD'));
      _noKontra(m);
      expect(() => m.claim(0), throwsA(isA<IllegalMoveException>()));
      m
        ..play(0, card('hA'))
        ..play(1, card('hX'))
        ..play(2, m.legalCards().first);
      expect(m.board.canClaim(0), isFalse);
    });
  });

  test('beim Zehnergang ist das Ass die niedrigste Karte', () {
    expect(Contract.zehnergang.beats(card('pB'), card('pA'), null), isTrue);
    expect(Contract.zehnergang.beats(card('pX'), card('pK'), null), isTrue);
    expect(Contract.gang.beats(card('pA'), card('pX'), null), isTrue);
  });

  test('Stichzwang: übertrumpfen, wenn es geht', () {
    List<Card> legal(String hand, String trick) =>
        Contract.normal.legal(cards(hand), cards(trick), Suit.hearts);
    expect(legal('hB hX cA', 'pK hD'), cards('hX'));
    expect(legal('hB hD cA', 'pK hX'), cards('hB hD'));
    // Ist schon getrumpft, genügt es zu bedienen.
    expect(legal('pB pA hA', 'pK hD'), cards('pB pA'));
    expect(legal('pB pA pD', 'pK'), cards('pA'));
  });

  group('Wertung', () {
    ContractMatch bidAndDiscard(
      ContractMatch m,
      int player,
      Contract contract,
      String discards,
    ) {
      m.nameTrump(0, m.hand(0).first);
      while (m.board.step == ContractStep.bid) {
        final p = m.toMove!;
        p == player && !m.board.bids.containsKey(p)
            ? m.bid(p, contract.plain)
            : m.bid(p);
      }
      m.discard(player, cards(discards));
      _noKontra(m);
      return m;
    }

    test('ein Bettler verliert mit dem ersten Stich, beide bekommen 4', () {
      final m = bidAndDiscard(_usual(), 0, Contract.bettler, 'pX kB');
      m
        ..play(0, card('hA'))
        ..play(1, card('hX'))
        ..play(2, m.legalCards().first);
      expect(m.board.result!.declarerWon, isFalse);
      expect(m.scores, [0, 4, 4]);
    });

    test('ein Schnapser ist mit 66 Augen sofort gewonnen', () {
      final m = bidAndDiscard(_usual(), 0, Contract.schnapser, 'kB cD');
      m
        ..play(0, card('hA'))
        ..play(1, card('hX'))
        ..play(2, m.legalCards().first);
      expect(m.board.eyes(0), greaterThanOrEqualTo(23));
      m.play(0, card('hD'));
      expect(m.board.eyes(0), greaterThanOrEqualTo(63));
      _playAll(m);
      expect(m.board.result!.declarerWon, isTrue);
      expect(m.board.tricksOf(1), 0);
      expect(m.scores, [6, 0, 0]);
    });

    test('ein Schnapser ohne 66 Augen in vier Stichen ist verloren', () {
      final m = bidAndDiscard(
        _deal(
          'hA hK hB kB kD cB',
          'pA pX pK pD pB cD',
          'cA cX cK kA kX kK',
          'hD hX',
        ),
        0,
        Contract.schnapser,
        'kB cB',
      );
      for (final c in cards('hA hX hB')) {
        m.play(0, c);
        while (m.toMove != 0 && m.toMove != null) {
          m.play(m.toMove!, m.legalCards().last);
        }
      }
      expect(m.board.result, isNull);
      expect(m.board.eyes(0), lessThan(66));
    });

    /// Spielt [text] der Reihe nach.
    void play(ContractMatch m, String text) {
      for (final c in cards(text)) {
        m.play(m.toMove!, c);
      }
    }

    test('ein Vierziger zählt beim Schnapser nur bis zum zweiten Stich', () {
      ContractMatch start() {
        final m = bidAndDiscard(
          _deal(
            'hA hK hD hX pA kA',
            'hB pB pD kB kD cB',
            'pX pK kX kK cA cX',
            'cK cD',
          ),
          0,
          Contract.schnapser,
          'cK cD',
        );
        play(m, 'hD hB kK hK pB pK');
        expect(m.board.eyes(0), 19 + 40);
        expect(m.board.result, isNull);
        play(m, 'hA kB cX');
        // Mit dem Vierziger wären es 82, aber er zählt nicht mehr.
        expect(m.board.eyes(0), 42);
        expect(m.board.result, isNull);
        return m;
      }

      final wrong = start()..claim(0);
      expect(wrong.board.claimFailed, isTrue);
      expect(wrong.scores, [0, 6, 6]);

      final short = start();
      play(short, 'hX kD kX');
      expect(short.board.eyes(0), 65);
      expect(short.scores, [0, 6, 6]);

      // Vier Stiche können auch ohne den Vierziger reichen.
      final enough = start();
      play(enough, 'hX kD cA');
      expect(enough.board.eyes(0), 66);
      expect(enough.scores, [6, 0, 0]);
    });

    test('zwei Stiche und ein Vierziger gewinnen ohne Melden', () {
      final m = bidAndDiscard(_usual(), 0, Contract.schnapser, 'kB cD');
      play(m, 'hA hX pD hD hB');
      expect(m.board.result, isNull);
      play(m, 'pB');
      expect(m.board.eyes(0), 24 + 7 + 40);
      expect(m.board.tricksOf(0), 2);
      expect(m.scores, [6, 0, 0]);
    });

    test('nach drei Stichen reicht ein Zwanziger, ein weiterer Stich nicht',
        () {
      ContractMatch start(String third) {
        final m = bidAndDiscard(
          _deal(
            'hA hX pA pK pD kA',
            'hK hB pB kB kD cK',
            'hD pX kX kK cA cX',
            'cB cD',
          ),
          0,
          Contract.schnapser,
          'cB cD',
        );
        play(m, 'hA hB hD hX hK $third pA pB pX');
        expect(m.board.result, isNull);
        return m;
      }

      final said = start('cX');
      expect(said.board.eyes(0), 63);
      play(said, 'pD');
      expect(said.board.eyes(0), 83);
      expect(said.board.tricksOf(0), 3);
      expect(said.scores, [6, 0, 0]);

      final claimed = start('cX')..claim(0, card('pK'));
      expect(claimed.board.result!.declarerWon, isTrue);
      expect(claimed.scores, [6, 0, 0]);
    });

    test('ein Vierziger geht nur bis zum zweiten Stich', () {
      final m = bidAndDiscard(
        _deal(
          'hA hX pA hK hD kA',
          'hB pB pD kB kD cB',
          'pX pK kX kK cA cX',
          'cK cD',
        ),
        0,
        Contract.schnapser,
        'cK cD',
      );
      play(m, 'hA hB pK');
      expect(contractMeld(m.board, card('hD'), [card('hK')]), 40);
      play(m, 'hX pB kK');
      // Der dritte Stich steht bevor: Der Vierziger zählt sofort.
      expect(contractMeld(m.board, card('hD'), [card('hK')]), 40);
      play(m, 'pA pD pX');
      expect(contractMeld(m.board, card('hD'), [card('hK')]), 0);
    });

    test('auch der Kontraschnapser rechnet so', () {
      final m = _deal(
        'hB pB pD kB kD cB',
        'hA hK hD hX pA kA',
        'pX pK kX kK cA cX',
        'cK cD',
      )..nameTrump(0, card('hB'));
      m
        ..bid(0)
        ..bid(1, Contract.kontraschnapser.plain)
        ..bid(2)
        ..discard(1, cards('cK cD'));
      _noKontra(m);
      // Der Rufer spielt an, der Vierziger kommt nach dem ersten Stich.
      play(m, 'pB pA pK hD kK');
      expect(m.board.eyes(1), 0);
      expect(m.board.eyes(0), 17 + 40);
      play(m, 'hB');
      expect(m.board.eyes(0), 17 + 9 + 40);
      expect(m.board.result!.declarerWon, isTrue);
      expect(m.scores, [0, 12, 0]);
    });
  });

  test('zufällige Partien gehen immer auf', () {
    final random = Random(13);
    final seen = <Contract>{};
    for (var i = 0; i < 1500; i++) {
      final m =
          ContractMatch(ContractSeats.three, random: random, firstDealer: i % 3)
            ..startNextRound();
      final caller = m.toMove!;
      expect(caller, (m.dealer + 1) % 3);
      final first = m.hand(caller);
      m.nameTrump(caller, random.nextInt(4) == 0 ? null : first[i % 3]);
      while (m.board.step == ContractStep.bid) {
        final p = m.toMove!;
        final options = m.biddable(p);
        m.bid(
          p,
          options.isEmpty || random.nextInt(3) > 0
              ? null
              : options[random.nextInt(options.length)],
        );
      }
      final p = m.toMove!;
      final spare = contractDiscardable(m.board, m.hand(p))..shuffle(random);
      if (m.board.step == ContractStep.discard) {
        m.discard(p, spare.take(2).toList());
      }
      while (m.board.step == ContractStep.kontra) {
        m.kontra(m.toMove!, said: random.nextInt(3) == 0);
      }
      expect([for (var s = 0; s < 3; s++) m.hand(s).length], [6, 6, 6]);
      _playAll(m, random.nextInt);
      final result = m.board.result!;
      seen.add(m.board.contract);
      expect(result.points, greaterThan(0));
      for (var s = 0; s < 3; s++) {
        expect(
          m.scores[s],
          (s == m.board.declarer) == result.declarerWon ? result.points : 0,
        );
        expect(ContractView.of(m, s).hand.toSet(), m.hand(s).toSet());
      }
    }
    expect(seen.length, greaterThan(7));
  });

  test('die KI macht nur erlaubte Züge, auch mit wenig Wissen', () {
    final random = Random(17);
    final bots = [
      ContractBot.easy(random: random),
      ContractBot.medium(random: random),
      ContractBot.hard(random: random),
    ];
    for (var i = 0; i < 25; i++) {
      final m =
          ContractMatch(ContractSeats.three, random: random, firstDealer: i % 3)
            ..startNextRound();
      while (m.toMove != null) {
        final p = m.toMove!;
        bots[(p + i) % 3].chooseMove(ContractView.of(m, p)).applyTo(m, p);
      }
    }
  });

  test('die KI sagt sichere Spiele an', () {
    final m = _deal(
      'hA hK hX hD hB kA',
      'pA pK pX pD pB cA',
      'kK kX kD kB cX cK',
      'cD cB',
    )..nameTrump(0, card('hA'));
    for (final bot in [
      ContractBot.medium(random: Random(1)),
      ContractBot.hard(random: Random(1)),
    ]) {
      expect(bot.chooseMove(ContractView.of(m, 0)).call!.contract,
          Contract.trumpfringerl);
    }
  });

  group('nach dem Talon erhöhen', () {
    ContractMatch bettler() => _usual()
      ..nameTrump(0, card('hA'))
      ..bid(0, Contract.bettler.plain)
      ..bid(1)
      ..bid(2);

    test('nur der Alleinspieler, nur höher und nicht mehr ohne Talon', () {
      final m = bettler();
      expect(m.board.step, ContractStep.discard);
      expect(m.hand(0), hasLength(8));
      expect(m.biddable(0), [
        Contract.schnapser.plain,
        Contract.zehnergang.plain,
        Contract.gang.plain,
        Contract.bauernschnapser.plain,
      ]);
      for (final call in [
        Contract.bettler.plain,
        Contract.gang.fromHand,
        Contract.kontraschnapser.plain,
      ]) {
        expect(() => m.bid(0, call), throwsA(isA<IllegalMoveException>()));
      }
      expect(
        () => m.bid(1, Contract.gang.plain),
        throwsA(isA<IllegalMoveException>()),
      );
      expect(() => m.bid(0), throwsA(isA<IllegalMoveException>()));
    });

    test('danach wird abgelegt und gespritzt, es zählt das höhere Spiel', () {
      final m = bettler()..bid(0, Contract.gang.plain);
      expect(m.board.contract, Contract.gang);
      expect(m.board.declarer, 0);
      expect(m.toMove, 0);
      expect(m.board.step, ContractStep.discard);
      m.discard(0, cards('cK cD'));
      expect(m.board.step, ContractStep.kontra);
      expect(m.toMove, 1);
      _noKontra(m);
      expect(m.board.trump, isNull);
      expect(m.toMove, 0);
      _playAll(m);
      final won = m.board.result!.declarerWon;
      expect(m.scores, won ? [9, 0, 0] : [0, 9, 9]);
    });

    test('nicht vom normalen Spiel aus', () {
      final m = _usual()
        ..nameTrump(0, card('hA'))
        ..bid(0)
        ..bid(1)
        ..bid(2);
      expect(m.board.step, ContractStep.discard);
      expect(m.biddable(0), isEmpty);
      expect(
        () => m.bid(0, Contract.schnapser.plain),
        throwsA(isA<IllegalMoveException>()),
      );
    });

    test('für ein Ringerl zählen auch die Karten aus dem Talon', () {
      final m = _deal(
        'hA hK hD hX pX kB',
        'pA hB pK kD kK cB',
        'pD pB kX kA cA cX',
        'cK cD',
      );
      expect(m.hand(0), isNot(contains(card('hB'))));
      final n = _deal(
        'hA hK hD hX pX kB',
        'pA cD pK kD kK cB',
        'pD pB kX kA cA cX',
        'hB cK',
      );
      for (final (match, allowed) in [(m, false), (n, true)]) {
        match
          ..nameTrump(0, card('hA'))
          ..bid(0, Contract.bettler.plain)
          ..bid(1)
          ..bid(2);
        expect(
          match.biddable(0).contains(Contract.trumpfringerl.plain),
          allowed,
        );
      }
      n.bid(0, Contract.trumpfringerl.plain);
      expect(
        () => n.discard(0, cards('hB pX')),
        throwsA(isA<IllegalMoveException>()),
      );
      n.discard(0, cards('kB cK'));
    });

    test('die KI erhöht mit einem sicheren höheren Spiel', () {
      final m = _deal(
        'hA hK hD hX pA kB',
        'pX cD pK kD kK cB',
        'pD pB kX kA cA cX',
        'hB cK',
      )
        ..nameTrump(0, card('hA'))
        ..bid(0, Contract.bettler.plain)
        ..bid(1)
        ..bid(2);
      for (final bot in [
        ContractBot.easy(random: Random(1)),
        ContractBot.medium(random: Random(1)),
        ContractBot.hard(random: Random(1)),
      ]) {
        final move = bot.chooseMove(ContractView.of(m, 0));
        expect(move.call, isNotNull);
        expect(move.call!.contract.points, greaterThanOrEqualTo(12));
      }
    });

    test('kommt bei den anderen an, ohne den Talon zu verraten', () {
      final m = bettler()..bid(0, Contract.gang.plain);
      final seats = [
        for (var i = 0; i < 3; i++) SeatInfo('$i', SeatStatus.present),
      ];
      final seen = ContractSnapshot.fromJson(
        (jsonDecode(jsonEncode(ContractSnapshot.of(m, seats, 1).toJson()))
                as Map)
            .cast(),
      );
      final board = ContractBoard.after(seen.format, seen.caller, seen.events);
      expect(board.contract, Contract.gang);
      expect(board.declarer, 2);
      expect(board.toMove, 2);
      expect(board.step, ContractStep.discard);
    });
  });

  test('die KI spritzt ein sicheres Spiel nie, zurück aber schon', () {
    final m = _deal(
      'hA hK hX hD hB kA',
      'pA pK pX pD pB cA',
      'kK kX kD kB cX cK',
      'cD cB',
    )
      ..nameTrump(0, card('hA'))
      ..bid(0, Contract.trumpfringerl.fromHand)
      ..bid(1)
      ..bid(2);
    final bot = ContractBot.medium(random: Random(1));
    expect(bot.chooseMove(ContractView.of(m, 1)).said, isFalse);
    m.kontra(1, said: true);
    expect(m.toMove, 0);
    expect(bot.chooseMove(ContractView.of(m, 0)).said, isTrue);
  });

  test('am Tisch zu dritt sieht niemand fremde Karten', () async {
    final host = TableHost(
      size: 3,
      game: SchnapsenGame(
        createBot: SchnapsenMediumBot.new,
        other: (size) => ContractGame(
          ContractSeats.of(size),
          createBot: ContractBot.medium,
        ),
      ),
      pace: () => 0,
      random: Random(4),
    );
    addTearDown(host.close);
    final tables = <String, ContractSnapshot>{};
    final links = <TableLink>[];
    for (final name in ['Anna', 'Ben']) {
      final (hostEnd, playerEnd) = localLinks();
      links.add(playerEnd);
      host.connect(hostEnd);
      playerEnd.messages.listen((json) {
        final message = HostMessage.parse(
          jsonDecode(jsonEncode(json)) as Map<String, Object?>,
        );
        if (message is! SnapshotMessage) return;
        expect(message.game, ContractGame.threeId);
        final t = tables[name] = ContractSnapshot.fromJson(message.body);
        // Erst nach der Runde wird aufgedeckt.
        final hidden =
            t.phase == SchnapsenPhase.playing ? isNull : hasLength(2);
        expect(t.talon, hidden);
        for (final e in t.events.where((e) => e.player != 0)) {
          if (e is ContractTalonTaken) expect(e.cards, hidden);
          if (e is ContractDiscarded) expect(e.cards, hidden);
        }
        final view = ContractView(
          seats: ContractSeats.three,
          seat: 0,
          caller: t.caller,
          dealt: t.dealt,
          events: t.events,
        );
        if (view.board.step == ContractStep.nameTrump) {
          expect(t.dealt, hasLength(3));
        }
        if (view.board.toMove != 0) return;
        final move = ContractBot.medium(random: Random(2)).chooseMove(view);
        playerEnd.send(
          ContractMoveMessage((t.roundNumber, t.events.length), move).toJson(),
        );
      });
      playerEnd.send(HelloMessage(name: name, token: name).toJson());
    }
    while (host.peopleCount < 2) {
      await Future<void>.delayed(Duration.zero);
    }
    // Von zwei auf drei Plätze und damit auf das andere Spiel wechseln.
    host
      ..resize(2)
      ..resize(3)
      ..start();
    final time = Stopwatch()..start();
    while (tables['Anna']?.phase != SchnapsenPhase.matchOver) {
      if (time.elapsed > const Duration(seconds: 30)) fail('Zeit abgelaufen');
      host.nextRound();
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    expect(tables['Anna']!.scores.reduce(max), greaterThanOrEqualTo(24));
    links.first.send(const MoveMessage((1, 1), 'quatsch', [99]).toJson());
    await Future<void>.delayed(const Duration(milliseconds: 5));
  });
}
