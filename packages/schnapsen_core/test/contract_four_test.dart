import 'dart:math';

import 'package:schnapsen_core/schnapsen_core.dart';
import 'package:test/test.dart';

import 'match_test.dart' show card, cards;

const _seats = ContractSeats.four;

/// Der Rufer sitzt auf Platz 0, sein Partner auf Platz 2.
ContractMatch _deal(String a, String b, String c, String d) {
  final hands = [cards(a), cards(b), cards(c), cards(d)];
  final deck = [
    for (final h in hands) ...h.take(3),
    for (final h in hands) ...h.skip(3),
  ];
  expect(deck.toSet(), hasLength(20));
  return ContractMatch(_seats, firstDealer: 3)..deal(deck);
}

/// Herz ist Trumpf.
ContractMatch _usual() => _deal(
      'hA hK hD pA kB',
      'hX hB pK kD kK',
      'pD pB pX kA cA',
      'kX cX cK cD cB',
    )..nameTrump(0, card('hA'));

/// [player] sagt [contract] an, alle anderen sagen weiter.
void _bid(ContractMatch m, int player, Contract contract) {
  while (m.board.step == ContractStep.bid) {
    final p = m.toMove!;
    p == player && !m.board.bids.containsKey(p)
        ? m.bid(p, contract.plain)
        : m.bid(p);
  }
  _noKontra(m);
}

/// Niemand spritzt.
void _noKontra(ContractMatch m) {
  while (m.board.step == ContractStep.kontra) {
    m.kontra(m.toMove!, said: false);
  }
}

void _play(ContractMatch m, String text) {
  for (final c in cards(text)) {
    m.play(m.toMove!, c);
  }
}

void main() {
  test('jeder hat fünf Karten, ohne Talon geht es gleich los', () {
    final m = _usual();
    expect([for (var p = 0; p < 4; p++) m.hand(p).length], [5, 5, 5, 5]);
    for (var p = 0; p < 4; p++) {
      expect(m.toMove, p);
      m.bid(p);
    }
    expect(m.board.declarer, 0);
    _noKontra(m);
    expect(m.board.step, ContractStep.play);
    expect(m.toMove, 0);
    expect(m.events.whereType<ContractTalonTaken>(), isEmpty);
  });

  test('auch der Partner des Rufers sagt Schnapser an, nie ein Gegner', () {
    final m = _usual();
    m.bid(0);
    expect(m.biddable(1), contains(Contract.kontraschnapser.plain));
    expect(m.biddable(1), isNot(contains(Contract.schnapser.plain)));
    m.bid(1);
    expect(m.biddable(2), contains(Contract.schnapser.plain));
    expect(m.biddable(2), isNot(contains(Contract.kontraschnapser.plain)));
    m.bid(2, Contract.schnapser.plain);
    _bid(m, -1, Contract.normal);
    expect(m.board.declarer, 2);
    expect(m.toMove, 0, reason: 'Mit Trumpf spielt der Rufer an');
  });

  group('Schnapser', () {
    test('ein Stich und ein Vierziger', () {
      final m = _usual();
      _bid(m, 0, Contract.schnapser);
      _play(m, 'hA hX pX cX');
      expect(m.board.result, isNull);
      final bot = ContractBot.medium(random: Random(1));
      final move = bot.chooseMove(ContractView.of(m, 0));
      expect(move.action, ContractAction.claim);
      expect(move.cards.single.suit, Suit.hearts);
      _play(m, 'hD');
      expect(m.board.eyes(0), 41 + 40);
      expect(m.board.tricksOf(0), 1);
      expect(m.scores, [6, 0, 6, 0]);
    });

    test('nach dem zweiten Stich zählt der Vierziger nicht mehr', () {
      for (final (last, eyes, scores) in [
        ('hA kD kK cA', 67, [6, 0, 6, 0]),
        ('hA kD pD cX', 65, [0, 6, 0, 6]),
      ]) {
        final m = _deal(
          'hA hK hD hX pA',
          'hB kB kD pB cB',
          'pK pD kK cD cK',
          'pX kX kA cX cA',
        )..nameTrump(0, card('hA'));
        _bid(m, 0, Contract.schnapser);
        _play(m, 'hD hB cD pX');
        expect(m.board.eyes(0), 18 + 40);
        _play(m, 'hK kB cK kX');
        expect(m.board.eyes(0), 38);
        expect(m.board.result, isNull);
        final view = ContractView.of(m, 0);
        expect(view.canProve66(), isFalse);
        _play(m, last);
        expect(m.board.eyes(0), eyes);
        expect(m.scores, scores);
      }
    });

    test('ein zu später Vierziger lässt sich nicht mehr ansagen', () {
      final m = _deal(
        'hA hX pA hK hD',
        'hB kB kD pB cB',
        'pK pD kK cD cK',
        'pX kX kA cX cA',
      )..nameTrump(0, card('hA'));
      _bid(m, 0, Contract.schnapser);
      _play(m, 'hA hB cD pX');
      // Nach einem Stich geht er noch.
      expect(contractMeld(m.board, card('hD'), [card('hK')]), 40);
      _play(m, 'hX kB cK kX');
      expect(m.board.eyes(0), 26 + 26);
      expect(contractMeld(m.board, card('hD'), [card('hK')]), 0);
      expect(
        () => m.claim(0, card('hD')),
        throwsA(isA<IllegalMoveException>()),
      );
      expect(ContractView.of(m, 0).canProve66(card('hD')), isFalse);
      _play(m, 'hK');
      expect((m.events.last as ContractPlayed).meld, 0);
      expect(m.board.meldsOf(0), isEmpty);
      expect(m.board.result, isNull);
      // Die Stiche allein reichen noch.
      _play(m, 'kD kK cA');
      expect(m.board.eyes(0), 52 + 22);
      expect(m.scores, [6, 0, 6, 0]);
    });

    test('zwei Stiche und ein Zwanziger', () {
      final m = _deal(
        'hA hX pA pK pD',
        'hB hK pB kB cB',
        'hD kD cD kK cK',
        'pX kX kA cX cA',
      )..nameTrump(0, card('hA'));
      _bid(m, 0, Contract.schnapser);
      _play(m, 'hA hB hD kA hX hK cK cA');
      expect(m.board.eyes(0), 56);
      _play(m, 'pD');
      expect(m.board.eyes(0), 76);
      expect(m.board.tricksOf(0), 2);
      expect(m.scores, [6, 0, 6, 0]);
    });
  });

  test('im normalen Spiel zählen die Stiche beider Partner', () {
    final m = _usual();
    _bid(m, -1, Contract.normal);
    // Der Vierziger zählt mit dem ersten Stich, auch wenn ihn der Partner
    // macht.
    _play(m, 'hK hX pB cB');
    expect(m.board.eyes(0), 0);
    expect(m.board.waitingMeld(0), 40);
    expect(m.board.eyes(1), 4 + 10 + 2 + 2);
    _play(m, 'kD kA kX kB');
    expect(m.board.eyes(0), 40 + 3 + 11 + 10 + 2);
    // Die Gegner haben mit ihrem Zwanziger 38 Augen.
    expect(m.board.eyes(1), 38);
    expect(m.toMove, 2);
    m.claim(2);
    expect(m.board.result!.points, 1);
    expect(m.scores, [1, 0, 1, 0]);
  });

  test('beim Bettler setzt der Partner aus', () {
    final m = _usual();
    _bid(m, 3, Contract.bettler);
    expect(m.board.sitsOut(1), isTrue);
    expect(m.toMove, 3);
    _play(m, 'cB kB cA');
    expect(m.board.tricksOf(0), 0);
    expect(m.board.tricks, [0, 0, 1, 0]);
    expect(m.toMove, 2);
    _play(m, 'pB');
    expect(m.toMove, 3);
    expect(m.hand(1), hasLength(5));
  });

  test('beim Gang verliert auch ein Stich des Partners', () {
    final m = _deal(
      'cA cX kA kX pB',
      'hB hD hK kB kD',
      'hA hX pA pX cB',
      'cD cK pD pK kK',
    )..nameTrump(0, card('cA'));
    _bid(m, 0, Contract.gang);
    _play(m, 'cA kB cB cD cX kD hX cK kA hB pX kK pB hD pA pD');
    expect(m.board.result!.declarerWon, isFalse);
    expect(m.scores, [0, 9, 0, 9]);
  });

  test('beide Partner dürfen zurückspritzen, beim Bettler nur einer', () {
    final m = _usual();
    m
      ..bid(0)
      ..bid(1, Contract.gang.plain)
      ..bid(2)
      ..bid(3);
    expect(m.toMove, 2, reason: 'Der nächste Gegner nach dem Spieler');
    m.kontra(2, said: true);
    expect(m.toMove, 1);
    m.kontra(1, said: false);
    expect(m.toMove, 3);
    m.kontra(3, said: true);
    expect(m.board.factor, 4);
    expect(m.toMove, 1);

    final n = _usual()
      ..bid(0)
      ..bid(1)
      ..bid(2)
      ..bid(3, Contract.bettler.plain)
      ..kontra(0, said: true)
      ..kontra(3, said: false);
    expect(n.board.step, ContractStep.play);
    expect(n.board.factor, 2);
  });

  test('ein Ringerl ist ohne Ausspielen gewonnen', () {
    final m = _deal(
      'hA hK kA kX cB',
      'pA pK pX pD pB',
      'hB hD hX kB kD',
      'cD cK cX cA kK',
    )..nameTrump(0, card('hA'));
    m.bid(0);
    expect(m.biddable(1), contains(Contract.farbenringerl.plain));
    m
      ..bid(1, Contract.farbenringerl.plain)
      ..bid(2)
      ..bid(3);
    expect(m.toMove, isNull);
    expect(m.board.step, ContractStep.done);
    expect(m.scores, [0, 18, 0, 18]);
  });

  test('ein Spielstand mit ungleichen Partnern ist ungültig', () {
    ContractMatch resume(List<int> scores) => ContractMatch.resume(
          completedRounds: 2,
          lastDealer: 3,
          scores: scores,
        );
    expect(resume([4, 9, 4, 9]).seats, _seats);
    expect(() => resume([4, 9, 5, 9]), throwsArgumentError);
    expect(() => resume([4, 9, 4, 9, 4]), throwsArgumentError);
  });

  test('zufällige Partien gehen immer auf', () {
    final random = Random(21);
    final seen = <Contract>{};
    for (var i = 0; i < 1500; i++) {
      final m = ContractMatch(_seats, random: random, firstDealer: i % 4)
        ..startNextRound();
      m.nameTrump(
        m.toMove!,
        random.nextInt(4) == 0 ? null : m.hand(m.toMove!)[i % 3],
      );
      while (m.board.step == ContractStep.bid) {
        final options = m.biddable(m.toMove!);
        m.bid(
          m.toMove!,
          options.isEmpty || random.nextInt(4) > 0
              ? null
              : options[random.nextInt(options.length)],
        );
      }
      while (m.board.step == ContractStep.kontra) {
        m.kontra(m.toMove!, said: random.nextInt(3) == 0);
      }
      while (m.toMove != null) {
        expect(m.board.sitsOut(m.toMove!), isFalse);
        if (m.board.canClaim(m.toMove!) && random.nextInt(6) == 0) {
          m.claim(m.toMove!);
          break;
        }
        final legal = m.legalCards();
        m.play(m.toMove!, legal[random.nextInt(legal.length)]);
      }
      seen.add(m.board.contract);
      final result = m.board.result!;
      for (var p = 0; p < 4; p++) {
        final won = m.board.withDeclarer(p) == result.declarerWon;
        expect(m.scores[p], won ? result.points : 0);
        expect(ContractView.of(m, p).hand.toSet(), m.hand(p).toSet());
        final snapshot = ContractSnapshot.fromJson(
          ContractSnapshot.of(
                  m,
                  const [
                    SeatInfo('A', SeatStatus.bot),
                    SeatInfo('B', SeatStatus.bot),
                    SeatInfo('C', SeatStatus.bot),
                    SeatInfo('D', SeatStatus.bot),
                  ],
                  p)
              .toJson(),
        );
        expect(snapshot.scores, hasLength(4));
        expect((snapshot.caller + p) % 4, m.board.caller);
      }
    }
    expect(seen.length, greaterThan(6));
  });

  test('ganze Partien der KI, alle Stufen gemischt', () {
    final random = Random(5);
    final bots = [
      ContractBot.easy(random: random),
      ContractBot.medium(random: random),
      ContractBot.hard(random: random),
    ];
    for (var i = 0; i < 3; i++) {
      final m = ContractMatch(_seats, random: random);
      while (m.phase != SchnapsenPhase.matchOver) {
        m.startNextRound();
        while (m.toMove != null) {
          final p = m.toMove!;
          bots[(p + i) % 3].chooseMove(ContractView.of(m, p)).applyTo(m, p);
        }
      }
      expect(m.scores[0], m.scores[2]);
      expect(m.scores.reduce(max), greaterThanOrEqualTo(contractTarget));
    }
  });
}
