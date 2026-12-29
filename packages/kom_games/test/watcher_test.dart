import 'dart:convert';
import 'dart:math';

import 'package:kom_games/kom_games.dart';
import 'package:krone_core/krone_core.dart';
import 'package:praesident_core/praesident_core.dart';
import 'package:schnapsen_core/schnapsen_core.dart';
import 'package:test/test.dart';
import 'package:whist_core/whist_core.dart';

/// Was nur einen Spieler angeht und beim Zuschauer leer ist.
const _own = {'hand', 'dealt', 'exchange', 'question', 'now', 'bans'};

/// Prüft [seen] vom Zuschauer: Es gleicht dem, was Platz 0 sieht, und alles
/// daran sehen auch die [others].
void _expectPublic(Object? seen, Object? first, List<Object?> others) {
  if (seen == null) return;
  if (seen is! List) {
    expect(seen, first);
    expect(others, everyElement(isNotNull));
    return;
  }
  expect(first, hasLength(seen.length));
  for (final other in others) {
    expect(other, hasLength(seen.length));
  }
  for (var i = 0; i < seen.length; i++) {
    _expectPublic(seen[i], (first! as List)[i], [
      for (final other in others) (other! as List)[i],
    ]);
  }
}

/// Spielt [setup] mit der KI und prüft jeden Stand des Zuschauers.
Future<void> _watch(
  TableSetup setup,
  void Function(Map<String, Object?> json) parse, {
  int rounds = 3,
  int seed = 5,
}) async {
  final n = setup.size;
  final infos = [
    for (var p = 0; p < n; p++) SeatInfo('Platz $p', SeatStatus.bot),
  ];
  final match = setup.game.begin(n, Random(seed));
  Map<String, Object?> view(int seat) =>
      jsonDecode(jsonEncode(match.view(seat, infos))) as Map<String, Object?>;

  void check() {
    final seen = view(n);
    final all = [for (var p = 0; p < n; p++) view(p)];
    parse(seen);
    for (final key in _own) {
      if (key == 'now' || !seen.containsKey(key)) continue;
      // Zu Beginn heißt „dealt“ bei Kingsrush nur, wie viele es sind.
      if (key == 'dealt' && setup.kind == GameKind.krone) continue;
      expect(seen[key], anyOf(isNull, isEmpty), reason: key);
    }
    for (final key in seen.keys.where((k) => !_own.contains(k))) {
      if (key == 'events') {
        _expectPublic(seen[key], all.first[key], [
          for (final v in all.skip(1)) v[key],
        ]);
      } else if (key != 'toMove' || seen[key] != null) {
        expect(seen[key], all.first[key], reason: key);
      }
    }
    if (seen['now'] case final Map<String, Object?> now) {
      for (final v in all) {
        final own = v['now']! as Map<String, Object?>;
        for (final entry in now['swapped'] as List? ?? const []) {
          expect(own['swapped'], contains(equals(entry)));
        }
      }
      expect(now['only'], isNull);
      expect(now['stored'], isNull);
      expect(now['bans'], isEmpty);
    }
  }

  for (var round = 0; round < rounds && !match.isOver; round++) {
    match.nextRound();
    while (true) {
      match.settle((_) => true);
      check();
      final seat = match.toMove;
      if (seat == null) break;
      (await match.think(seat))();
    }
  }
}

void main() {
  test('Präsident', () async {
    await _watch(
      TableSetup.praesident(const GameSetup(level: BotLevel.easy)),
      TableSnapshot.fromJson,
    );
  });

  for (final (variant, parse) in [
    (WhistVariant.classic, WhistSnapshot.fromJson),
    (WhistVariant.duel, DuelSnapshot.fromJson),
    (WhistVariant.knockout, KnockoutSnapshot.fromJson),
    (WhistVariant.solo, SoloSnapshot.fromJson),
  ]) {
    test('Whist: ${variant.label}', () async {
      await _watch(
        TableSetup.whist(WhistSetup(variant: variant, level: BotLevel.easy)),
        parse,
      );
    });
  }

  test('beim Whist zu zweit bleibt verdeckt, was jemand zieht', () {
    final match = DuelMatch(random: Random(3))..startNextRound();
    match.play(match.toMove!, match.legalCards().first);
    match.play(match.toMove!, match.legalCards().first);
    Iterable<DuelDrew> draws(int seat) =>
        match.eventsFor(seat).whereType<DuelDrew>();
    expect(draws(duelPlayers).single.hidden, isNull);
    expect([
      for (var p = 0; p < duelPlayers; p++) draws(p).single.hidden,
    ], contains(isNotNull));
  });

  for (final players in [2, 3, 4]) {
    test('Schnapsen mit $players', () async {
      await _watch(
        TableSetup.schnapsen(
          SchnapsenSetup(players: players, level: BotLevel.easy),
        ),
        players == 2 ? SchnapsenSnapshot.fromJson : ContractSnapshot.fromJson,
        rounds: 6,
      );
    });
  }

  for (final seed in [1, 2, 3]) {
    test('Kingsrush mit allen Kartensätzen ($seed)', () async {
      await _watch(
        TableSetup.krone(
          KroneSetup(
            players: 5,
            level: BotLevel.easy,
            rules: KroneRules(
              packs: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
              rounds: 3,
            ),
          ),
        ),
        KroneSnapshot.fromJson,
        rounds: 2,
        seed: seed,
      );
    });
  }
}
