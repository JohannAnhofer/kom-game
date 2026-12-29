import 'dart:math';

import 'package:card_core/card_core.dart';

import 'abilities.dart';
import 'effects.dart';
import 'round.dart';

/// Was ein Spieler vom Stand einer Runde weiß, in Zahlen für die KI „Schwer“.
/// Die meisten sind 0, darum stehen hier nur die anderen: [at] sagt, welche es
/// sind, und [values], wie groß.
class KroneOutlook {
  /// Der Stand von [round] aus Sicht von [me], der noch Karten hat.
  KroneOutlook(KroneRound round, int me) {
    final n = round.playerCount;
    final spent = round.spent;
    final others = [
      for (final p in _after(round.seating, me))
        if (round.isPlaying(p)) p,
    ];
    final share = 1 / max(1, others.length);

    // Die eigenen Karten.
    final mine = _count(round.hand(me));
    for (var r = 0; r < _ranks; r++) {
      final count = mine[r];
      if (count == 0) continue;
      _add(r, count / 6);
      _add(_ranks + r, 1);
      if (count > 1) _add(2 * _ranks + r, 1);
      if (count > 2) _add(3 * _ranks + r, 1);
    }
    // Die der anderen, ohne zu wissen, wer welche hat.
    final theirs = _count(others.expand(round.hand));
    final total = theirs.fold(0, (sum, count) => sum + count);
    for (var r = 0; r < _ranks; r++) {
      _add(4 * _ranks + r, 4 * theirs[r] / max(1, total));
    }

    // Wie weit jeder ist.
    final size = round.hand(me).length;
    var next = 5 * _ranks;
    _add(next, 1 / 1);
    _add(next + 1, size / 20);
    _add(next + 2, size / max(1, total * share) / 2);
    _add(next + 3, others.length / 4);
    _add(next + 4, (n - 1 - others.length) / 4);
    _add(next + 5, round.lockedFor(me) / 3);
    if (size <= 6) _add(next + 5 + size, 1);
    next += 12;
    final sizes = [for (final p in others) round.hand(p).length]..sort();
    for (final (i, s) in sizes.take(3).indexed) {
      _add(next + i, s / 20);
      if (s <= 5) _add(next + 3 + i, (6 - s) / 5);
    }
    next += 6;
    for (final (i, p) in others.indexed) {
      final s = round.hand(p).length;
      _add(next + 5 * i, 1);
      _add(next + 5 * i + 1, s / 20);
      if (s <= 5) _add(next + 5 * i + 2, (6 - s) / 5);
      _add(next + 5 * i + 3, round.lockedFor(p) / 3);
      if (round.hasActed(p)) _add(next + 5 * i + 4, 1);
    }
    next += 35;

    // Der laufende Stich.
    final turn = round.toMove;
    if (round.toBeat case final beat?) {
      final waiting =
          others.where((p) => !round.hasActed(p) && round.lockedFor(p) == 0);
      final own = beat.player == me;
      final base = own ? next : next + 5;
      _add(base, 1);
      _add(base + 1, beat.rank.index / 13);
      _add(base + 2, beat.size / 4);
      _add(base + 3, waiting.length * share);
      if (beat.unbeatable || waiting.isEmpty) _add(base + 4, 1);
      if (!round.hasActed(me)) _add(next + 10, 1);
    } else {
      _add(next + 11, 1);
      if (turn == me) _add(next + 12, 1);
    }
    next += 13;

    // Karten mit Fähigkeit auf der Hand und vor jemandem.
    const abilities = KroneAbility.values;
    for (final p in [me, ...others]) {
      final weight = p == me ? 1.0 : share;
      final hand = round.hand(p);
      for (final c in hand) {
        final ability = kroneAbilityOf(c);
        if (ability == null || spent.contains(c)) continue;
        _add(next + ability.index + (p == me ? 0 : abilities.length), weight);
      }
      for (final c in round.laidBy(p)) {
        final ability = kroneAbilityOf(c);
        if (ability == null || hand.contains(c)) continue;
        _add(
          next + ability.index + (p == me ? 2 : 3) * abilities.length,
          weight,
        );
      }
    }
    next += 4 * abilities.length;

    // Was gerade wirkt.
    for (final s in round.statuses) {
      if (!round.isPlaying(s.player)) continue;
      final at = next + s.mark.index * 4 + (s.player == me ? 0 : 2);
      final weight = s.player == me ? 1.0 : share;
      final amount = s.mark == KroneMark.muted || s.mark == KroneMark.sealed
          ? 1
          : max(1, s.amount);
      _add(at, weight);
      _add(at + 1, weight * s.rounds * amount / 4);
    }
    assert(next + 4 * KroneMark.values.length == length);
  }

  static final int _ranks = Rank.values.length;

  /// So viele Zahlen sind es insgesamt.
  static final int length = 5 * _ranks +
      12 +
      6 +
      35 +
      13 +
      4 * KroneAbility.values.length +
      4 * KroneMark.values.length;

  final List<int> at = [];
  final List<double> values = [];

  void _add(int index, double value) {
    if (value == 0) return;
    at.add(index);
    values.add(value);
  }

  static List<int> _count(Iterable<Card> cards) {
    final counts = List.filled(_ranks, 0);
    for (final c in cards) {
      counts[c.rank.index]++;
    }
    return counts;
  }

  static Iterable<int> _after(List<int> seating, int me) {
    final at = seating.indexOf(me);
    return [...seating.skip(at + 1), ...seating.take(at)];
  }
}
