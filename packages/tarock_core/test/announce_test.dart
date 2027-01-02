import 'dart:convert';
import 'dart:math';

import 'package:tarock_core/tarock_core.dart';
import 'package:test/test.dart';

const _kontra = TarockSay(null, 1);
const _rekontra = TarockSay(null, 2);
const _subkontra = TarockSay(null, 3);
const _trull = TarockSay(TarockBonus.trull, 0);
const _pagat = TarockSay(TarockBonus.pagat, 0);
const _uhu = TarockSay(TarockBonus.uhu, 0);
const _ultimo = TarockSay(TarockBonus.kingUltimo, 0);

TarockCard _t(int n) => tarockCard(Suit.none, n);
TarockCard _heart(int n) => tarockCard(Suit.hearts, n);

/// Geber ist Platz 0. Die Vorhand auf Platz 1 hat [one], Platz 2 hat [two] und
/// im Talon liegen [talon]; der Rest ist egal.
TarockMatch _dealt({
  List<int> one = const [22, 21, 20, 19, 18, 17, 1, 2, 3],
  List<TarockCard>? two,
  List<TarockCard> talon = const [],
}) {
  final fixed = {
    1: [for (final n in one) _t(n)],
    2: two ?? [_heart(8)],
  };
  final used = {...fixed[1]!, ...fixed[2]!, ...talon};
  // Zuerst die Farbkarten ohne Könige, zum Schluss die Tarock.
  final rest = [
    for (final c in tarockDeck)
      if (!used.contains(c) && !c.isTarock && !c.isKing) c,
    for (final c in tarockDeck)
      if (!used.contains(c) && (c.isTarock || c.isKing)) c,
  ];
  final hands = [
    for (final p in [1, 2, 3, 0])
      [
        ...?fixed[p],
        for (var n = fixed[p]?.length ?? 0; n < tarockTricks; n++)
          rest.removeAt(0),
      ],
  ];
  final all = [...talon, ...rest];
  return TarockMatch(random: Random(1))
    ..deal([
      for (final h in hands) ...h.take(6),
      ...all,
      for (final h in hands) ...h.skip(6),
    ]);
}

/// Spielt [contract] von der Vorhand bis zur Ansagerunde.
void _start(TarockMatch match, TarockContract contract) {
  while (match.board.step == TarockStep.bid) {
    final p = match.toMove!;
    match.bid(p, p == 1 ? contract : null);
  }
  if (match.board.step == TarockStep.callKing) match.callKing(1, Suit.hearts);
  if (match.board.step == TarockStep.takeTalon) match.takeHalf(1, 0);
  if (match.board.step == TarockStep.discard) {
    final allowed = tarockDiscardable(match.hand(1), 3);
    match.discard(1, allowed.take(3).toList());
  }
  expect(match.board.step, TarockStep.announce);
}

void main() {
  final illegal = throwsA(isA<IllegalMoveException>());

  group('Ansagerunde', () {
    test('ohne Ansage wird jeder einmal gefragt', () {
      final match = _dealt();
      _start(match, TarockContract.rufer);
      for (final p in [1, 2, 3, 0]) {
        expect(match.toMove, p);
        match.announce(p, const []);
      }
      expect(match.board.step, TarockStep.play);
      expect(match.toMove, 1);
      expect(match.board.claims, isEmpty);
    });

    test('nach einer Ansage kommen die drei anderen noch einmal dran', () {
      final match = _dealt();
      _start(match, TarockContract.rufer);
      match
        ..announce(1, const [])
        ..announce(2, const [])
        ..announce(3, [_kontra])
        ..announce(0, const [])
        ..announce(1, [_rekontra])
        ..announce(2, const [])
        ..announce(3, [_subkontra])
        ..announce(0, const []);
      expect(() => match.announce(1, [const TarockSay(null, 3)]), illegal);
      match
        ..announce(1, const [])
        ..announce(2, const []);
      expect(match.board.step, TarockStep.play);
      expect(match.board.claimOf(null)!.level, 3);
    });

    test('Kontra geben nur die Gegner, Rekontra nur die andere Seite', () {
      final match = _dealt();
      _start(match, TarockContract.rufer);
      expect(() => match.announce(1, [_kontra]), illegal);
      match.announce(1, [_trull]);
      // Platz 2 hat den gerufenen König und darf kein Kontra geben.
      expect(() => match.announce(2, [_kontra]), illegal);
      match.announce(2, const []);
      expect(() => match.announce(3, [_rekontra]), illegal);
      expect(() => match.announce(3, [_trull]), illegal);
      match.announce(3, [const TarockSay(TarockBonus.trull, 1)]);
      expect(match.board.attacks(3), isFalse);
      expect(match.board.attacks(2), isNull);
      expect(match.board.claimOf(TarockBonus.trull)!.level, 1);
      expect(match.board.claimOf(null), isNull);
    });

    test('ein Gegner sagt Prämien erst an, wenn man ihn kennt', () {
      final match = _dealt();
      _start(match, TarockContract.rufer);
      match
        ..announce(1, const [])
        ..announce(2, const []);
      expect(() => match.announce(3, [_trull]), illegal);
      // Zusammen mit einem Kontra geht es, in beliebiger Reihenfolge.
      match.announce(3, [_trull, _kontra]);
      expect(match.board.claimOf(TarockBonus.trull)!.attacks, isFalse);
      expect(match.board.defenders, {3});
    });

    test('der Partner verrät sich mit einer Ansage', () {
      final match = _dealt();
      _start(match, TarockContract.rufer);
      match.announce(1, const []);
      expect(match.board.partnerKnown, isFalse);
      match.announce(2, [_ultimo]);
      expect(match.board.partnerKnown, isTrue);
      expect(match.board.partner, 2);
      // Jetzt kennt man auch die Gegner.
      match.announce(3, [const TarockSay(TarockBonus.kings, 0)]);
      expect(match.board.claimOf(TarockBonus.kings)!.attacks, isFalse);
    });

    test('einen Vogel kann man nur ansagen, wenn man ihn hat', () {
      final match = _dealt(one: [22, 21, 20, 19, 18, 17, 16, 1]);
      _start(match, TarockContract.rufer);
      expect(match.board.saysOf(1, match.hand(1)), contains(_pagat));
      expect(() => match.announce(1, [_uhu]), illegal);
      match.announce(1, [_pagat]);
    });

    test('beim Bettler gibt es nur Kontra, beim Trischaken gar nichts', () {
      final match = _dealt();
      _start(match, TarockContract.bettler);
      // Die Vorhand hat selbst nichts zu sagen.
      expect(match.toMove, 2);
      expect(match.board.saysOf(2, match.hand(2)), [_kontra]);
      match.announce(2, [_kontra]);
      // Die anderen Gegner haben dem nichts hinzuzufügen.
      expect(match.toMove, 1);
      match.announce(1, [_rekontra]);

      final other = _dealt();
      while (other.board.step == TarockStep.bid) {
        final p = other.toMove!;
        other.bid(p, p == 1 ? TarockContract.trischaken : null);
      }
      expect(other.board.step, TarockStep.play);
    });
  });

  group('Besserrufer', () {
    test('ohne Vogel kann man ihn nicht bieten', () {
      final match = _dealt(one: [22, 21, 20, 19, 18, 17]);
      for (final p in [2, 3, 0]) {
        match.bid(p, null);
      }
      expect(match.hand(1).any((c) => c.isBird), isFalse);
      expect(() => match.bid(1, TarockContract.besserrufer), illegal);
      expect(TarockView.of(match, 1).bids,
          isNot(contains(TarockContract.besserrufer)));
    });

    test('der Spieler muss zuerst einen Vogel ansagen', () {
      final match = _dealt();
      _start(match, TarockContract.besserrufer);
      expect(match.board.needsBird, isTrue);
      expect(() => match.announce(1, const []), illegal);
      expect(() => match.announce(1, [_trull]), illegal);
      match.announce(1, [_trull, _uhu]);
      expect(match.board.needsBird, isFalse);
    });

    test('Aufgeben kostet so viel wie ein verlorener Pagat', () {
      final match = _dealt(two: const [], talon: [_heart(8)]);
      for (final p in [2, 3, 0]) {
        match.bid(p, null);
      }
      match
        ..bid(1, TarockContract.besserrufer)
        ..callKing(1, Suit.hearts)
        ..giveUp(1);
      expect(match.scores, [3, -9, 3, 3]);
    });

    test('der einzige Vogel bleibt auf der Hand', () {
      final hand = [_t(2), _t(7), _t(9), _heart(1), _heart(8)];
      expect(tarockDiscardable(hand, 3), contains(_t(2)));
      expect(tarockDiscardable(hand, 3, keepBird: true),
          unorderedEquals([_t(7), _t(9), _heart(1)]));
      expect(
          tarockDiscardError(hand, [_heart(1), _t(2), _t(7)], 3,
              keepBird: true),
          isNotNull);
      expect(
          tarockDiscardError([_t(3), ...hand], [_heart(1), _t(2), _t(7)], 3,
              keepBird: true),
          isNull);
    });
  });

  test('Angesagte Karten bleiben bis zu ihrem Stich', () {
    final reserved = {_t(1): 11, _t(2): 10};
    final hand = [_t(1), _t(2), _t(9)];
    expect(tarockKeepReserved(hand, reserved, 4), [_t(9)]);
    // Muss eine weg, ist es der höhere Vogel.
    expect(tarockKeepReserved([_t(1), _t(2)], reserved, 4), [_t(2)]);
    expect(tarockKeepReserved(hand, reserved, 10), [_t(2)]);
    expect(tarockKeepReserved([_t(1)], reserved, 11), [_t(1)]);
    expect(tarockKeepReserved([_t(1), _t(2)], reserved, 11), [_t(1)]);
  });

  group('Abrechnung', () {
    /// Platz 0 spielt mit Platz 1. Im letzten Stich liegt der Pagat von Platz
    /// 0, den [last] gewinnt; die Trull teilen sich beide Seiten.
    List<int> points(
      List<TarockClaim> claims, {
      required int last,
      TarockContract contract = TarockContract.rufer,
    }) {
      final plain = [
        for (final c in tarockDeck)
          if (!c.isTrull && c != _heart(8)) c,
      ];
      final tricks = [
        for (var i = 0; i < 11; i++)
          (
            cards: [
              (0, i == 0 ? _t(21) : plain.removeLast()),
              (1, i == 0 ? _heart(8) : plain.removeLast()),
              (2, i == 1 ? _t(22) : plain.removeLast()),
              (3, plain.removeLast()),
            ],
            winner: i == 1 ? 2 : 0,
          ),
        (
          cards: [
            (0, _t(1)),
            for (final p in [1, 2, 3]) (p, plain.removeAt(0)),
          ],
          winner: last,
        ),
      ];
      final result = countTarock(
        contract: contract,
        declarer: 0,
        partner: contract.calls ? 1 : null,
        calledKing: contract.calls ? _heart(8) : null,
        tricks: tricks,
        talon: const [],
        discards: const [],
        claims: claims,
      );
      expect(result.won, isTrue);
      final back = TarockResult.fromJson(
        jsonDecode(jsonEncode(result.toJson())) as Map<String, Object?>,
      );
      expect(back.toJson(), result.toJson());
      return result.points;
    }

    TarockClaim claim(TarockBonus? bonus, {int level = 0, bool own = true}) =>
        TarockClaim(bonus, own ? 0 : 2, attacks: own, level: level);

    test('still, angesagt, verloren und mit Kontra', () {
      final silent = points([], last: 0)[0];
      int more(List<TarockClaim> claims, {int last = 0}) =>
          points(claims, last: last)[0] - silent;
      // Still zählt der Pagat 1, angesagt 2, mit Kontra 4.
      expect(more([claim(TarockBonus.pagat)]), 1);
      expect(more([claim(TarockBonus.pagat, level: 1)]), 3);
      expect(more([claim(TarockBonus.pagat)], last: 2), -3);
      // Die Trull hat niemand ganz.
      expect(more([claim(TarockBonus.trull)]), -2);
      expect(more([claim(TarockBonus.trull, own: false)]), 2);
      // Kontra auf das Spiel verdoppelt nur das Spiel.
      expect(more([claim(null, level: 1)]), 1);
      expect(more([claim(null, level: 3)]), 7);
    });

    test('im Solospiel zählt alles doppelt', () {
      final silent = points([], last: 0, contract: TarockContract.solorufer)[0];
      expect(
        points([claim(TarockBonus.pagat)],
                last: 0, contract: TarockContract.solorufer)[0] -
            silent,
        2,
      );
    });
  });

  test('Ansagen gehen unverändert übers Netz', () {
    for (final bonus in [null, ...TarockBonus.values]) {
      for (var level = bonus == null ? 1 : 0; level <= 3; level++) {
        final say = TarockSay(bonus, level);
        expect(TarockSay.fromCode(say.code), say);
      }
    }
    for (final code in [-1, 0, 36, 1000]) {
      expect(() => TarockSay.fromCode(code), illegal);
    }
    final match = _dealt();
    _start(match, TarockContract.rufer);
    TarockMove.announce([_trull, _pagat]).applyTo(match, 1);
    for (var seat = 0; seat <= 4; seat++) {
      final view = TarockSnapshot.fromJson(
        jsonDecode(jsonEncode(TarockSnapshot.of(match, _seats, seat).toJson()))
            as Map<String, Object?>,
      );
      final said = view.events.whereType<TarockAnnounced>().single;
      expect(said.player, (1 - seat) % tarockPlayers);
      expect(said.says, [_trull, _pagat]);
    }
  });

  test('die KI hält sich an die Regeln und an ihre Ansagen', () {
    final random = Random(3);
    final bot = TarockMediumBot(random: random);
    var claims = 0;
    var kontras = 0;
    for (var i = 0; i < 60; i++) {
      final match = TarockMatch(firstDealer: i % 4, random: random)
        ..startNextRound();
      while (match.toMove != null) {
        final p = match.toMove!;
        bot.chooseMove(TarockView.of(match, p)).applyTo(match, p);
      }
      claims += match.board.claims.where((c) => c.bonus != null).length;
      kontras += match.board.claims.where((c) => c.level > 0).length;
      expect(match.scores.reduce((a, b) => a + b), 0);
      for (var seat = 0; seat <= 4; seat++) {
        final json = jsonEncode(TarockSnapshot.of(
          match,
          _seats,
          seat,
        ).toJson());
        final back =
            TarockSnapshot.fromJson(jsonDecode(json) as Map<String, Object?>);
        expect(jsonEncode(back.toJson()), json);
      }
    }
    expect(claims, greaterThan(5));
    expect(kontras, inInclusiveRange(1, 30));
  });
}

final _seats = <SeatInfo>[
  for (final name in ['Resi', 'Poldi', 'Xaver', 'Zenzi'])
    SeatInfo(name, SeatStatus.bot),
];
