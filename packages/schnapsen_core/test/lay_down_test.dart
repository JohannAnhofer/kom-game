import 'dart:convert';
import 'dart:math';

import 'package:schnapsen_core/schnapsen_core.dart';
import 'package:schnapsen_core/src/contract_proof.dart';
import 'package:test/test.dart';

import 'match_test.dart' show card, cards;

/// Der Rufer sitzt auf Platz 0. Die ersten drei Karten jeder Hand kommen vor
/// dem Talon.
ContractMatch _deal(List<String> texts, [String talon = '']) {
  final hands = [for (final t in texts) cards(t)];
  final deck = [
    for (final h in hands) ...h.take(3),
    if (talon.isNotEmpty) ...cards(talon),
    for (final h in hands) ...h.skip(3),
  ];
  expect(deck.toSet(), hasLength(20));
  return ContractMatch(
    ContractSeats.of(hands.length),
    firstDealer: hands.length - 1,
  )..deal(deck);
}

/// [player] spielt [contract] von der Hand, Herz ist gerufen, bis ausgespielt
/// wird. [kontra] sagt, ob gespritzt wird.
void _start(
  ContractMatch m,
  int player,
  Contract contract, {
  bool kontra = false,
}) {
  m.nameTrump(0, m.hand(0).firstWhere((c) => c.suit == Suit.hearts));
  while (m.board.step == ContractStep.bid) {
    final p = m.toMove!;
    m.bid(
      p,
      p == player && !m.board.bids.containsKey(p)
          ? (m.seats.pairs ? contract.plain : contract.fromHand)
          : null,
    );
  }
  while (m.board.step == ContractStep.kontra) {
    m.kontra(m.toMove!, said: kontra && m.board.factor == 1);
  }
}

void _play(ContractMatch m, String text) {
  for (final c in cards(text)) {
    m.play(m.toMove!, c);
  }
}

/// Spielt alle Möglichkeiten ohne Abkürzung durch.
bool _wins(ContractMatch m, List<String> line, ContractMatch Function() start) {
  ContractMatch replay(List<String> moves) {
    final match = start();
    for (final id in moves) {
      match.play(match.toMove!, schnapsenDeck[int.parse(id)]);
    }
    return match;
  }

  final now = replay(line);
  if (now.board.result case final result?) return result.declarerWon;
  final p = now.toMove!;
  final board = now.board;
  // Wer genug Augen hat, meldet sich.
  if (board.canClaim(p) && board.eyes(0) >= 66) return true;
  bool after(Card c) {
    final next = replay([...line, '${c.id}']);
    if (next.board.result == null &&
        contractMeld(board, c, now.hand(p)) > 0 &&
        board.canClaim(p) &&
        next.board.eyes(0) >= 66) {
      return true;
    }
    return _wins(next, [...line, '${c.id}'], start);
  }

  return board.withDeclarer(p)
      ? now.legalCards().any(after)
      : now.legalCards().every(after);
}

void main() {
  test('Gang mit lauter höchsten Karten: gewonnen, mit Zuschlag', () {
    final m = _deal(
      ['hA hX pA pX kA cA', 'hK hD pK pD kK kD', 'hB pB kB kX cX cK'],
      'cD cB',
    );
    _start(m, 0, Contract.gang, kontra: true);
    m.layDown(0);
    final laid = m.events.last as ContractLaidDown;
    expect(laid.holds, isTrue);
    expect(laid.beatenBy, isNull);
    expect(laid.hands[0], hasLength(6));
    // 9 und 1 ohne Talon, gespritzt.
    expect(m.scores, [20, 0, 0]);
    expect(m.phase, SchnapsenPhase.roundOver);
    expect(m.toMove, isNull);
  });

  test('ein Gegner kann stechen: Die anderen bekommen die Punkte', () {
    final m = _deal(
      ['hA hK pA pX kA cA', 'hX hD pK pD kK kD', 'hB pB kB kX cX cK'],
      'cD cB',
    );
    _start(m, 0, Contract.gang);
    m.layDown(0);
    final laid = m.events.last as ContractLaidDown;
    expect(laid.holds, isFalse);
    expect(laid.beatenBy, (1, card('hX')));
    expect(m.scores, [0, 10, 10]);
  });

  test('es zählen die wirklichen Karten der anderen', () {
    // Der Zehner ist allein und fällt auf das Ass.
    final m = _deal(
      ['hA hK pA pX kA cA', 'hX pB pK pD kK kD', 'hB hD kB kX cX cK'],
      'cD cB',
    );
    _start(m, 0, Contract.gang);
    expect(ContractView.of(m, 0).isSafe, isFalse);
    m.layDown(0);
    expect(m.scores, [10, 0, 0]);
  });

  test('beim Zehnergang ist das Ass die niedrigste Karte', () {
    final hands = [
      'hA hX pA pX kX cX',
      'hK hD pK pD kK kD',
      'hB pB kB kA cA cK'
    ];
    final m = _deal(hands, 'cD cB');
    _start(m, 0, Contract.zehnergang);
    m.layDown(0);
    final laid = m.events.last as ContractLaidDown;
    expect(laid.holds, isFalse);
    expect(laid.beatenBy!.$2.rank, isNot(Rank.ace));
  });

  test('nicht bei normalem Spiel und Bettler, nicht für andere', () {
    for (final contract in [Contract.normal, Contract.bettler]) {
      final m = _deal(
        ['hA hX pA pX kA cA', 'hK hD pK pD kK kD', 'hB pB kB kX cX cK'],
        'cD cB',
      );
      _start(m, 0, contract);
      expect(m.board.canLayDown(0), isFalse);
      expect(() => m.layDown(0), throwsA(isA<IllegalMoveException>()));
    }
    final m = _deal(
      ['hA hX pA pX kA cA', 'hK hD pK pD kK kD', 'hB pB kB kX cX cK'],
      'cD cB',
    );
    _start(m, 0, Contract.gang);
    expect(() => m.layDown(1), throwsA(isA<IllegalMoveException>()));
    _play(m, 'hA');
    expect(() => m.layDown(1), throwsA(isA<IllegalMoveException>()));
    expect(m.board.canLayDown(0), isFalse, reason: 'nicht am Zug');
    _play(m, 'hK hB');
    m.layDown(0);
    expect(m.scores, [10, 0, 0]);
  });

  test('Schnapser mit Vierziger', () {
    final m = _deal(
      ['hA hK hD hX pA kB', 'hB pK pD kK kD cB', 'pB pX kA kX cA cX'],
      'cK cD',
    );
    _start(m, 0, Contract.schnapser);
    m.layDown(0);
    expect(m.scores, [7, 0, 0]);
  });

  test('Schnapser: alle Stiche, aber zu wenig Augen', () {
    final m = _deal(
      ['hA hX hK kA cK', 'hD pK pA pX cA', 'cD pB kD pD hB', 'cX kX kK kB cB'],
    );
    _start(m, 0, Contract.schnapser);
    m.layDown(0);
    expect(m.board.laidDown!.holds, isFalse);
    expect(m.board.laidDown!.beatenBy, isNull);
    expect(m.scores, [0, 6, 0, 6]);
  });

  test('gegen den Rufer: Auflegen mitten im Stich', () {
    final m = _deal(
      ['hB kB cB pB pD', 'hA hX hK hD pA', 'pX pK kD kK kX', 'kA cA cX cK cD'],
    );
    _start(m, 1, Contract.kontrabauernschnapser);
    expect(m.toMove, 0);
    expect(m.board.canLayDown(1), isFalse);
    _play(m, 'hB');
    m.layDown(1);
    expect(m.scores, [0, 24, 0, 24]);
    expect(m.phase, SchnapsenPhase.matchOver);
  });

  test('gleiches Ergebnis wie das Durchspielen aller Möglichkeiten', () {
    final random = Random(5);
    var held = 0;
    var failed = 0;
    for (var i = 0; i < 4000 && (held < 40 || failed < 40); i++) {
      final seats = ContractSeats.values[i % 2];
      final deck = shuffled(schnapsenDeck, random);
      final contract = [
        Contract.schnapser,
        Contract.gang,
        Contract.zehnergang,
        Contract.bauernschnapser,
        Contract.kontraschnapser,
        Contract.kontrabauernschnapser,
      ][random.nextInt(6)];
      final declarer = contract.bidder == ContractBidder.others ? 1 : 0;
      final opening = <Card>[];
      ContractMatch start() {
        final m = ContractMatch(seats, firstDealer: seats.players - 1)
          ..deal(deck)
          ..nameTrump(0);
        while (m.board.step == ContractStep.bid) {
          final p = m.toMove!;
          m.bid(
            p,
            p == declarer && !m.board.bids.containsKey(p)
                ? (seats.pairs ? contract.plain : contract.fromHand)
                : null,
          );
        }
        while (m.board.step == ContractStep.kontra) {
          m.kontra(m.toMove!, said: false);
        }
        for (final c in opening) {
          m.play(m.toMove!, c);
        }
        return m;
      }

      // Erst kurz vor dem Ende ist das Durchspielen schnell genug.
      var m = start();
      final before = seats.players * (seats.handSize - 2) - random.nextInt(2);
      while (m.toMove != null &&
          (opening.length < before || !m.board.canLayDown(m.toMove!))) {
        final legal = [...m.legalCards()]..sort((a, b) =>
            contract.strength(a.rank).compareTo(contract.strength(b.rank)));
        final c = m.toMove == declarer ? legal.last : legal.first;
        m.play(m.toMove!, c);
        opening.add(c);
      }
      if (m.toMove == null) continue;
      final wins = _wins(m, const [], start);
      if (wins ? held >= 40 : failed >= 40) continue;
      m = start()..layDown(declarer);
      expect(m.board.laidDown!.holds, wins, reason: '$seats $contract $deck');
      wins ? held++ : failed++;
    }
    expect((held, failed), (40, 40));
  });

  test('die KI legt nur auf, was bei jeder Verteilung hält', () {
    final random = Random(9);
    var safe = 0;
    for (var i = 0; i < 6000; i++) {
      final seats = ContractSeats.values[i % 2];
      final contract = [
        Contract.gang,
        Contract.zehnergang,
        Contract.bauernschnapser,
      ][random.nextInt(3)];
      // Eher starke Hände, sonst kommt es kaum vor.
      final own = (shuffled(schnapsenDeck, random)
            ..sort((a, b) =>
                contract.strength(b.rank) +
                (b.suit == Suit.hearts ? 2 : 0) +
                random.nextInt(3) -
                contract.strength(a.rank) -
                (a.suit == Suit.hearts ? 2 : 0)))
          .take(seats.handSize)
          .toList();
      final trump = own.where((c) => c.suit == Suit.hearts).firstOrNull;
      if (trump == null) continue;
      own
        ..remove(trump)
        ..insert(0, trump);
      ContractMatch deal() {
        final rest = shuffled(
          [
            for (final c in schnapsenDeck)
              if (!own.contains(c)) c
          ],
          random,
        );
        final others = 3 * (seats.players - 1) + seats.talonSize;
        final m = ContractMatch(seats, firstDealer: seats.players - 1)
          ..deal([
            ...own.take(3),
            ...rest.take(others),
            ...own.skip(3),
            ...rest.skip(others),
          ]);
        _start(m, 0, contract);
        return m;
      }

      var m = deal();
      if (!ContractView.of(m, 0).isSafe) continue;
      safe++;
      for (final bot in [ContractBot.medium(), ContractBot.hard()]) {
        expect(
          bot.chooseMove(ContractView.of(m, 0)).action,
          ContractAction.layDown,
        );
      }
      for (var n = 0; n < 20; n++) {
        m.layDown(0);
        expect(m.board.laidDown!.holds, isTrue, reason: '$own $contract');
        m = deal();
      }
    }
    expect(safe, greaterThan(50));
  });

  test('Nachrichten: jeder sieht dieselben offenen Karten auf seinen Plätzen',
      () {
    for (final good in [true, false]) {
      final m = _deal(
        [
          good ? 'hA hX pA pX kA cA' : 'hA hK pA pX kA cA',
          good ? 'hK hD pK pD kK kD' : 'hX hD pK pD kK kD',
          'hB pB kB kX cX cK',
        ],
        'cD cB',
      );
      _start(m, 0, Contract.gang);
      final at = (m.roundNumber, m.events.length);
      final message = ContractMoveMessage(at, const ContractMove.layDown());
      final sent = PlayerMessage.parse(
        (jsonDecode(jsonEncode(message.toJson())) as Map).cast(),
      ) as MoveMessage;
      ContractMoveMessage.parse(sent).applyTo(m, 0);
      final seats = [
        for (final name in ['a', 'b', 'c']) SeatInfo(name, SeatStatus.present),
      ];
      final table = ContractSnapshot.fromJson(
        (jsonDecode(jsonEncode(ContractSnapshot.of(m, seats, 1).toJson()))
                as Map)
            .cast(),
      );
      final laid = table.events.last as ContractLaidDown;
      expect(laid.player, 2);
      expect(laid.hands[2], m.hand(0));
      expect(laid.hands[0], m.hand(1));
      expect(laid.holds, good);
      expect(laid.beatenBy, good ? null : (0, card('hX')));
      final board = ContractBoard.after(m.seats, table.caller, table.events);
      expect(board.result!.declarerWon, good);
      expect(board.result!.points, 10);
    }
  });

  test('auch vom ersten Stich an schnell geprüft', () {
    final random = Random(3);
    var slowest = 0;
    for (var i = 0; i < 300; i++) {
      final seats = ContractSeats.values[i % 2];
      final m = ContractMatch(seats, firstDealer: seats.players - 1)
        ..deal(shuffled(schnapsenDeck, random))
        ..nameTrump(0);
      m.bid(0, [Contract.gang, Contract.schnapser][i ~/ 2 % 2].plain);
      while (m.board.step == ContractStep.bid) {
        m.bid(m.toMove!);
      }
      if (m.board.step == ContractStep.discard) {
        final hand = [...m.hand(0)]
          ..sort((a, b) => a.rank.index.compareTo(b.rank.index));
        m.discard(0, hand.take(2).toList());
      }
      while (m.board.step == ContractStep.kontra) {
        m.kontra(m.toMove!, said: false);
      }
      final hands = [for (var p = 0; p < seats.players; p++) m.hand(p)];
      final time = Stopwatch()..start();
      ContractProof(m.board, hands);
      slowest = max(slowest, time.elapsedMilliseconds);
    }
    expect(slowest, lessThan(1000), reason: 'in Millisekunden');
  });
}
