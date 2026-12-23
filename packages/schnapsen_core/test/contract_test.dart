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
      expect(m.toMove, 0);
      expect(m.hand(0), hasLength(6));
    });

    test('nur höhere Spiele, und nur wer darf', () {
      final m = _usual()..nameTrump(0, card('hA'));
      expect(m.biddable(0), [
        Contract.bettler,
        Contract.schnapser,
        Contract.zehnergang,
        Contract.gang,
        Contract.bauernschnapser,
      ]);
      m.bid(0, Contract.schnapser);
      expect(m.biddable(1), [
        Contract.zehnergang,
        Contract.gang,
        Contract.kontraschnapser,
        Contract.kontrabauernschnapser,
      ]);
      expect(() => m.bid(1, Contract.bettler),
          throwsA(isA<IllegalMoveException>()));
      m
        ..bid(1)
        ..bid(2, Contract.kontraschnapser);
      // Ein Bauernschnapser ist gleich viel wert und geht nicht mehr.
      expect(m.biddable(0), isEmpty);
      m
        ..bid(0)
        ..bid(1);
      expect(m.board.contract, Contract.kontraschnapser);
      expect(m.board.declarer, 2);
      m.discard(2, cards('pD pB'));
      expect(m.toMove, 0, reason: 'Mit Trumpf spielt der Rufer an');
    });

    test('ohne Trumpf spielt der Alleinspieler an', () {
      final m = _usual()
        ..nameTrump(0, card('hA'))
        ..bid(0)
        ..bid(1)
        ..bid(2, Contract.gang)
        ..bid(0)
        ..bid(1);
      m.discard(2, cards('pD pB'));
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
      expect(m.biddable(0), contains(Contract.trumpfringerl));
      expect(m.biddable(0), isNot(contains(Contract.farbenringerl)));
      m.bid(0);
      expect(m.biddable(1), contains(Contract.farbenringerl));
      expect(m.biddable(1), isNot(contains(Contract.trumpfringerl)));
      m
        ..bid(1, Contract.farbenringerl)
        ..bid(2)
        ..bid(0);
      expect(() => m.discard(1, cards('pB cD')),
          throwsA(isA<IllegalMoveException>()));
      m.discard(1, cards('cD cB'));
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
            ? m.bid(p, contract)
            : m.bid(p);
      }
      return m..discard(player, cards(discards));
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
      m.discard(p, spare.take(2).toList());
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
      expect(bot.chooseMove(ContractView.of(m, 0)).contract,
          Contract.trumpfringerl);
    }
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
        for (final e in t.events.where((e) => e.player != 0)) {
          if (e is ContractTalonTaken) expect(e.cards, isNull);
          if (e is ContractDiscarded) expect(e.cards, isNull);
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
