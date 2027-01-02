import 'dart:convert';
import 'dart:math';

import 'package:tarock_core/tarock_core.dart';
import 'package:test/test.dart';

const _rufer = TarockContract.rufer;
const _trischaken = TarockContract.trischaken;
const _sechser = TarockContract.sechserdreier;
const _solorufer = TarockContract.solorufer;
const _dreier = TarockContract.dreier;
const _solodreier = TarockContract.solodreier;

TarockCard _t(int n) => tarockCard(Suit.none, n);
List<TarockCard> _suit(Suit s, List<int> n) =>
    [for (final i in n) tarockCard(s, i)];
List<TarockCard> _tarocks(List<int> n) => [for (final i in n) _t(i)];

/// Geber ist Platz 0, Vorhand Platz 1. Die Vorhand hat alle hohen Tarock und
/// den Pikkönig, Platz 2 die Könige von Herz und Kreuz und den Pagat, im Talon
/// liegen [talon].
TarockMatch _dealt({List<TarockCard>? talon}) {
  talon ??= _tarocks([8, 9, 10, 11, 12, 13]);
  final one = [
    ..._tarocks([22, 21, 20, 19, 18, 17, 16, 15, 14]),
    tarockCard(Suit.spades, 8),
    tarockCard(Suit.spades, 1),
    tarockCard(Suit.hearts, 1),
  ];
  final two = [
    _t(1),
    _t(2),
    tarockCard(Suit.hearts, 8),
    tarockCard(Suit.clubs, 8),
    ..._suit(Suit.hearts, [2, 3, 4, 5]),
    ..._suit(Suit.clubs, [1, 2, 3, 4]),
  ]..removeWhere(talon.contains);
  final rest = [
    for (final c in tarockDeck)
      if (!one.contains(c) && !two.contains(c) && !talon.contains(c)) c,
  ];
  while (two.length < tarockTricks) {
    two.add(rest.removeAt(0));
  }
  final hands = [one, two, rest.sublist(0, 12), rest.sublist(12)];
  return TarockMatch(random: Random(1))
    ..deal([
      for (final h in hands) ...h.take(6),
      ...talon,
      for (final h in hands) ...h.skip(6),
    ]);
}

/// Lässt der Reihe nach bieten, `null` heißt „Weiter“.
void _bids(TarockMatch match, List<TarockContract?> bids) {
  for (final b in bids) {
    match.bid(match.toMove!, b);
  }
}

void _playOut(TarockMatch match) {
  while (match.toMove != null) {
    final p = match.toMove!;
    TarockMediumBot(random: Random(1))
        .chooseMove(TarockView.of(match, p))
        .applyTo(match, p);
  }
}

void main() {
  final illegal = throwsA(isA<IllegalMoveException>());

  group('Lizitation', () {
    test('der Spieler nach der Vorhand beginnt', () {
      final match = _dealt();
      expect(match.board.forehand, 1);
      expect(match.toMove, 2);
      expect(match.board.options, [null, _solorufer, _dreier, _solodreier]);
      expect(() => match.bid(2, _rufer), illegal);
      expect(() => match.bid(1, null), illegal);
    });

    test('passen alle, wählt die Vorhand aus allen Spielen', () {
      final match = _dealt();
      _bids(match, [null, null, null]);
      expect(match.toMove, 1);
      expect(match.board.isForehandsChoice, isTrue);
      expect(match.board.options, TarockContract.values);
      match.bid(1, _trischaken);
      expect(match.board.step, TarockStep.play);
      expect(match.toMove, 1);
    });

    test('wer weiter vorne sitzt, darf gleich viel bieten', () {
      final match = _dealt();
      _bids(match, [_solorufer]);
      // Platz 3 sitzt hinter Platz 2 und muss höher gehen.
      expect(match.board.options, [null, _dreier, _solodreier]);
      _bids(match, [_dreier, null]);
      expect(match.toMove, 1);
      expect(match.board.options, [null, _dreier, _solodreier]);
      _bids(match, [_dreier]);
      expect(match.toMove, 2);
      _bids(match, [null]);
      expect(match.toMove, 3);
      expect(match.board.options, [null, _solodreier]);
      _bids(match, [null]);
      expect(match.board.declarer, 1);
      expect(match.board.contract, _dreier);
      expect(match.board.step, TarockStep.takeTalon);
    });

    test('ist nichts Höheres möglich, geht es gleich weiter', () {
      final match = _dealt();
      _bids(match, [_solodreier]);
      // Nur die Vorhand dürfte noch gleichziehen.
      expect(match.toMove, 1);
      _bids(match, [null]);
      expect(match.board.step, TarockStep.play);
      expect(match.board.declarer, 2);
      expect(match.toMove, 1, reason: 'Die Vorhand spielt aus');
    });
  });

  group('Rufer', () {
    test('ganze Runde, der Partner bleibt bis zum König geheim', () {
      final match = _dealt();
      _bids(match, [null, null, null, _rufer]);
      expect(match.board.step, TarockStep.callKing);
      expect(() => match.callKing(1, Suit.none), illegal);
      match.callKing(1, Suit.hearts);
      expect(match.board.talon, hasLength(6));
      expect(() => match.giveUp(1), illegal);
      expect(() => match.takeHalf(1, 2), illegal);
      match.takeHalf(1, 1);
      expect(match.hand(1), hasLength(15));
      expect(match.hand(1), containsAll(_tarocks([11, 12, 13])));
      // Nur zwei Farbkarten, dazu muss ein Tarock.
      final away = [
        tarockCard(Suit.spades, 1),
        tarockCard(Suit.hearts, 1),
        _t(11),
      ];
      match.discard(1, away);
      expect(match.board.discarded, [_t(11)]);
      for (final p in [0, 2, 3, 4]) {
        final seen = match.eventsFor(p).whereType<TarockDiscarded>().single;
        expect(seen.cards, [_t(11)], reason: 'Platz $p sieht nur Tarock');
      }
      expect(match.eventsFor(1).whereType<TarockDiscarded>().single.cards,
          unorderedEquals(away));
      expect(match.board.partner, isNull);
      expect(match.board.partnerKnown, isFalse);
      for (var seat = 0; seat < 5; seat++) {
        final text = jsonEncode(
            TarockSnapshot.of(match, _seats, seat).toJson()['events']);
        expect(text, isNot(contains('partner')));
      }
      _playOut(match);
      final result = match.board.result!;
      expect(result.partner, 2);
      expect(result.calledKing, tarockCard(Suit.hearts, 8));
      expect(result.won, isTrue);
      expect(result.discards, unorderedEquals(away));
      expect(match.scores.reduce((a, b) => a + b), 0);
      expect(match.scores[1], match.scores[2]);
      expect(match.scores[1], greaterThan(0));
    });

    test('liegt der König im Talon, darf man aufgeben', () {
      final match = _dealt(talon: [
        tarockCard(Suit.hearts, 8),
        ..._tarocks([8, 9, 10, 11, 12]),
      ]);
      _bids(match, [null, null, null, _rufer]);
      match.callKing(1, Suit.hearts);
      expect(match.board.kingInTalon, isTrue);
      expect(match.board.partnerKnown, isTrue);
      match.giveUp(1);
      expect(match.phase, MatchPhase.roundOver);
      expect(match.board.result!.gaveUp, isTrue);
      expect(match.scores, [1, -3, 1, 1]);
    });

    test('oder allein weiterspielen', () {
      final match = _dealt(talon: [
        tarockCard(Suit.hearts, 8),
        ..._tarocks([8, 9, 10, 11, 12]),
      ]);
      _bids(match, [null, null, null, _rufer]);
      match.callKing(1, Suit.hearts);
      match.takeHalf(1, 0);
      expect(match.hand(1), contains(tarockCard(Suit.hearts, 8)));
      _playOut(match);
      expect(match.board.result!.partner, isNull);
      expect(match.scores[1], -3 * match.scores[0]);
    });
  });

  test('Sechserdreier: der ganze Talon, verdeckt', () {
    final match = _dealt();
    _bids(match, [null, null, null, _sechser]);
    expect(match.board.step, TarockStep.discard);
    expect(match.hand(1), hasLength(18));
    expect(match.board.talon, isEmpty);
    _playOut(match);
    final result = match.board.result!;
    expect(result.discards, hasLength(6));
    expect(result.talon, isEmpty);
    expect(result.won, isTrue);
  });

  test('Solorufer mit dem König im Talon: der Talon zählt mit', () {
    final match = _dealt(talon: [
      tarockCard(Suit.hearts, 8),
      ..._tarocks([8, 9, 10, 11, 12]),
    ]);
    _bids(match, [null, null, null, _solorufer]);
    match.callKing(1, Suit.hearts);
    expect(match.board.step, TarockStep.play);
    expect(match.board.partnerKnown, isFalse);
    _playOut(match);
    final result = match.board.result!;
    expect(result.partner, isNull);
    expect(result.talonForDeclarer, isTrue);
    expect(result.sideThirds + tarockThirds(_taken(match, result)), 210);
  });

  group('Abrechnung', () {
    /// Ein Stich mit leeren Karten; [first] spielt [cards] aus.
    TarockTrick trick(int winner, List<TarockCard> cards, {int first = 0}) => (
          cards: [
            for (final (i, c) in cards.indexed) ((first + i) % 4, c),
          ],
          winner: winner,
        );

    test('Pagat ultimo, Trull und König ultimo', () {
      // Platz 0 spielt mit Platz 2 und hat vor allem Tarock.
      final tricks = [
        for (var i = 0; i < 10; i++)
          trick(i < 6 ? 0 : 1, [
            _t(3 + i),
            tarockDeck[22 + i * 3],
            tarockDeck[23 + i * 3],
            tarockDeck[24 + i * 3],
          ]),
      ];
      TarockResult count(List<TarockTrick> last, TarockContract contract) =>
          countTarock(
            contract: contract,
            declarer: 0,
            partner: 2,
            calledKing: tarockCard(Suit.diamonds, 8),
            tricks: [...tricks, ...last],
            talon: const [],
            discards: const [],
          );
      final diamonds = tarockCard(Suit.diamonds, 8);
      final made = count([
        trick(0, [_t(22), _t(21), _t(13), _t(14)]),
        trick(0, [_t(1), tarockDeck[52], diamonds, tarockDeck[51]]),
      ], _rufer);
      expect(
        made.bonuses,
        containsAll([
          (TarockBonus.trull, true),
          (TarockBonus.pagat, true),
          (TarockBonus.kingUltimo, true),
        ]),
      );
      // Verliert der Partner den Pagat im letzten Stich, zahlt die Seite.
      final lost = count([
        trick(0, [_t(22), _t(21), _t(13), _t(14)]),
        trick(1, [tarockDeck[52], _t(15), _t(1), diamonds]),
      ], _solorufer);
      expect(
        lost.bonuses,
        containsAll(
            [(TarockBonus.pagat, false), (TarockBonus.kingUltimo, false)]),
      );
      // Sticht der eigene Partner den Pagat, ist er trotzdem verloren.
      final partner = count([
        trick(0, [_t(22), _t(21), _t(13), _t(14)]),
        trick(0, [_t(15), tarockDeck[51], _t(1), diamonds]),
      ], _rufer);
      expect(partner.bonuses, contains((TarockBonus.pagat, false)));
      expect(tarockBonusValue(TarockBonus.uhu, _rufer), 2);
      expect(tarockBonusValue(TarockBonus.uhu, _solorufer), 4);
      expect(tarockBonusValue(TarockBonus.valat, _dreier), 16);
    });

    test('verlorener Sechserdreier zählt doppelt', () {
      final result = giveUpTarock(_sechser, 2, const []);
      expect(result.points, [8, 8, -24, 8]);
    });
  });

  test('ganze Partien: Punkte ergeben null, der Stand geht durchs Netz', () {
    final random = Random(3);
    final bots = [
      TarockEasyBot(random: random),
      TarockMediumBot(random: random),
      TarockEasyBot(random: random),
      TarockHardBot(random: random, deals: 4),
    ];
    final seen = <TarockContract>{};
    final match = TarockMatch(
      rules: const TarockRules(rounds: 16),
      random: random,
    );
    while (match.phase != MatchPhase.matchOver) {
      match.startNextRound();
      while (match.toMove != null) {
        final p = match.toMove!;
        for (var seat = 0; seat <= 4; seat++) {
          final table = TarockSnapshot.of(match, _seats, seat);
          final text = jsonEncode(table.toJson());
          final copy =
              TarockSnapshot.fromJson(jsonDecode(text) as Map<String, Object?>);
          expect(jsonEncode(copy.toJson()), text);
          if (seat == 4) continue;
          expect(table.hand, match.hand(seat));
          // Der abgespielte Stand ist auf jedem Gerät derselbe.
          final board = TarockBoard.after(table.dealer, table.events);
          expect(board.step, match.board.step);
          expect((board.toMove! + seat) % 4, p);
        }
        bots[p].chooseMove(TarockView.of(match, p)).applyTo(match, p);
      }
      final result = match.board.result!;
      seen.add(result.contract);
      expect(result.points.reduce((a, b) => a + b), 0);
      if (!result.gaveUp && !result.contract.negative) {
        expect(result.sideThirds + tarockThirds(_taken(match, result)), 210);
      }
      if (result.contract.negative) {
        expect(result.thirds.reduce((a, b) => a + b), 210);
      }
    }
    expect(seen.length, greaterThan(1));
    expect(match.roundNumber, 16);
  });

  test('eine Partie lässt sich fortsetzen', () {
    final match = TarockMatch.resume(
      rules: const TarockRules(rounds: 4),
      completedRounds: 3,
      lastDealer: 2,
      scores: const [5, -7, 1, 1],
      random: Random(1),
    )..startNextRound();
    expect(match.dealer, 3);
    _playOut(match);
    expect(match.phase, MatchPhase.matchOver);
    for (final scores in [
      [1, 2, 3, 4],
      [0, 0],
    ]) {
      expect(
        () => TarockMatch.resume(
          rules: const TarockRules(),
          completedRounds: 1,
          lastDealer: 0,
          scores: scores,
        ),
        throwsArgumentError,
      );
    }
  });

  test('unsinnige Züge werden abgelehnt', () {
    final match = _dealt();
    for (final (action, cards) in [
      ('bid', [99]),
      ('bid', [1, 2]),
      ('king', [0]),
      ('take', [0]),
      ('discard', [-1]),
      ('play', [60]),
      ('tanzen', <int>[]),
    ]) {
      expect(() => TarockMove(action, cards).applyTo(match, 2), illegal);
    }
  });

  test('stärkere Stufen holen mehr Punkte', () {
    double average(int deals, TarockBot bot, TarockBot other, int seed) {
      final random = Random(seed);
      var points = 0;
      for (var i = 0; i < deals; i++) {
        final match = TarockMatch(firstDealer: i ~/ 4 % 4, random: random)
          ..startNextRound();
        while (match.toMove != null) {
          final p = match.toMove!;
          (p == i % 4 ? bot : other)
              .chooseMove(TarockView.of(match, p))
              .applyTo(match, p);
        }
        points += match.scores[i % 4];
      }
      return points / deals;
    }

    final random = Random(7);
    final easy = TarockEasyBot(random: random);
    final medium = TarockMediumBot(random: random);
    final hard = TarockHardBot(random: random, deals: 30);
    expect(average(160, medium, easy, 1), greaterThan(0.3));
    expect(average(60, hard, medium, 2), greaterThan(0.3));
  });
}

final _seats = <SeatInfo>[
  for (final name in ['Resi', 'Poldi', 'Xaver', 'Zenzi'])
    SeatInfo(name, SeatStatus.bot),
];

/// Was die Gegner bekommen haben.
List<TarockCard> _taken(TarockMatch match, TarockResult result) => [
      if (!result.talonForDeclarer) ...result.talon,
      for (final t in match.board.tricks)
        if (!result.attacks(t.winner))
          for (final (_, c) in t.cards) c,
    ];
