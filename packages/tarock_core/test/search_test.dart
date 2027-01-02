import 'dart:math';

import 'package:tarock_core/src/dealer.dart';
import 'package:tarock_core/src/endgame.dart';
import 'package:tarock_core/src/sim.dart';
import 'package:tarock_core/tarock_core.dart';
import 'package:test/test.dart';

/// Spielt Runden bis zum Stich [tricks], beim Ausspielen irgendwie.
Iterable<TarockMatch> _played(Random random, {required int tricks}) sync* {
  final setup = TarockEasyBot(random: random);
  while (true) {
    final match = TarockMatch(random: random, firstDealer: random.nextInt(4))
      ..startNextRound();
    while (match.toMove != null &&
        !(match.board.step == TarockStep.play &&
            match.board.tricks.length == tricks)) {
      final p = match.toMove!;
      final view = TarockView.of(match, p);
      final move = match.board.step == TarockStep.play
          ? TarockMove.play(view.legal[random.nextInt(view.legal.length)])
          : setup.chooseMove(view);
      move.applyTo(match, p);
    }
    if (match.toMove != null) yield match;
  }
}

void main() {
  group('Die letzten Stiche', () {
    /// Probiert jede Karte durch und zählt am Ende mit [countTarock].
    double bruteForce(
      TarockSim sim,
      int? partner,
      List<TarockCard> talon,
      List<TarockCard> discards,
      List<TarockClaim> claims,
    ) {
      if (sim.isOver) {
        final result = countTarock(
          contract: sim.contract,
          declarer: sim.declarer,
          partner: partner,
          calledKing: sim.called < 0 ? null : tarockDeck[sim.called],
          tricks: sim.tricks,
          talon: talon,
          discards: discards,
          claims: claims,
        );
        return result.points[sim.declarer] / (partner == null ? 3 : 1) +
            (result.sideThirds - tarockNeeded) * 0.01;
      }
      final up = sim.toMove == sim.declarer || sim.toMove == partner;
      return [
        for (final id in sim.legal())
          bruteForce(sim.copy()..play(id), partner, talon, discards, claims),
      ].reduce(up ? max : min);
    }

    for (final left in [1, 2, 3]) {
      test('genau wie jede Karte durchprobiert, $left vor dem Ende', () {
        final random = Random(left);
        final matches = _played(random, tricks: tarockTricks - left)
            .where((m) =>
                m.board.contract!.hasDeclarer && m.board.contract!.goal == null)
            .take(left == 3 ? 30 : 80);
        for (final match in matches) {
          final board = match.board;
          final me = match.toMove!;
          final sim = TarockSim.fromView(TarockView.of(match, me));
          for (var p = 0; p < tarockPlayers; p++) {
            if (p == me) continue;
            for (final c in match.hand(p)) {
              sim.give(p, c.id);
            }
          }
          var partner = board.partner;
          for (var p = 0; p < tarockPlayers; p++) {
            if (p != board.declarer &&
                match.hand(p).contains(board.calledKing)) {
              partner = p;
            }
          }
          final discards =
              match.events.whereType<TarockDiscarded>().firstOrNull?.cards ??
                  const <TarockCard>[];
          final inPlay = {
            for (var p = 0; p < tarockPlayers; p++) ...match.hand(p),
            for (final t in board.tricks)
              for (final (_, card) in t.cards) card,
            ...discards,
          };
          final talon = [
            for (final c in tarockDeck)
              if (!inPlay.contains(c)) c,
          ];
          final units = TarockEndgame(
            sim,
            partner: partner,
            talon: talon,
            discards: discards,
            claims: board.claims,
          ).solve();
          expect(
            units,
            closeTo(
              bruteForce(sim, partner, talon, discards, board.claims),
              1e-6,
            ),
            reason: '${board.contract} ${board.claims}',
          );
        }
      });
    }

    test('gibt auf, wenn es zu lange dauert', () {
      final match = _played(Random(5), tricks: 6).firstWhere((m) =>
          m.board.contract!.hasDeclarer && m.board.contract!.goal == null);
      final sim = TarockSim.fromView(TarockView.of(match, match.toMove!));
      for (var p = 0; p < tarockPlayers; p++) {
        if (p == match.toMove) continue;
        for (final c in match.hand(p)) {
          sim.give(p, c.id);
        }
      }
      final before = List.of(sim.hands);
      final units = TarockEndgame(
        sim,
        partner: null,
        talon: const [],
        discards: const [],
        claims: const [],
      ).solve(budget: 50);
      expect(units, isNull);
      expect(sim.hands, before, reason: 'der Stand bleibt, wie er war');
    });
  });

  test('jeder bekommt so viele Karten, wie er hat, und nur mögliche', () {
    final random = Random(3);
    final setup = TarockMediumBot(random: random);
    for (var round = 0; round < 25; round++) {
      final match = TarockMatch(random: random, firstDealer: round % 4)
        ..startNextRound();
      while (match.toMove != null) {
        final me = match.toMove!;
        final view = TarockView.of(match, me);
        final board = match.board;
        if (board.step == TarockStep.play && board.open == null) {
          final dealer = TarockDealer(view, random, candidates: 2);
          final sim = TarockSim.fromView(view);
          for (var i = 0; i < 5; i++) {
            final guess = dealer.next();
            for (var p = 0; p < tarockPlayers; p++) {
              if (p == me) continue;
              expect(guess.hands[p], hasLength(match.hand(p).length));
              expect(guess.hands[p].where((c) => sim.isVoid(p, c.id)), isEmpty);
            }
            final all = [
              for (final h in guess.hands) ...h,
              ...guess.hidden,
              ...match.hand(me),
            ];
            expect(all.toSet(), hasLength(all.length));
          }
          // Hier zählt nur die Verteilung, gespielt wird irgendwie.
          TarockMove.play(view.legal[random.nextInt(view.legal.length)])
              .applyTo(match, me);
        } else {
          setup.chooseMove(view).applyTo(match, me);
        }
      }
    }
  });
}
