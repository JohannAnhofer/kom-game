import 'dart:convert';

import 'package:kom_games/kom_games.dart';
import 'package:krone_core/krone_core.dart';
import 'package:praesident_core/praesident_core.dart';
import 'package:tarock_core/tarock_core.dart';
import 'package:test/test.dart';

void main() {
  test('jede Partie kommt unverändert beim Server an', () {
    for (final setup in [
      TableSetup(
        const PraesidentSetup(
          players: 6,
          level: BotLevel.hard,
          settings: RuleSettings(packs: 3, rounds: 7, oneTurnPerTrick: true),
        ),
      ),
      for (final v in WhistVariant.values)
        TableSetup(WhistSetup(variant: v, knockoutPlayers: 6)),
      for (final n in [2, 3, 4]) TableSetup(SchnapsenSetup(players: n)),
      TableSetup(
        const TarockSetup(level: BotLevel.hard, rules: TarockRules(rounds: 12)),
      ),
      TableSetup(
        KroneSetup(
          players: 7,
          level: BotLevel.easy,
          rules: KroneRules(packs: const [2, 5, 9], rounds: 5),
        ),
      ),
    ]) {
      final text = jsonEncode(setup.toJson());
      final copy = TableSetup.fromJson(
        jsonDecode(text) as Map<String, Object?>,
      );
      expect(jsonEncode(copy.toJson()), text);
      expect(copy.game.id, setup.game.id);
      expect(copy.game.rules, setup.game.rules);
      expect(copy.size, setup.size);
      expect(GameKind.byId(copy.game.id), setup.kind);
    }
  });

  test('Unsinn wird abgelehnt', () {
    for (final json in <Map<String, Object?>>[
      {},
      {'game': 'mau-mau', 'setup': <String, Object?>{}},
      {'game': 'whist', 'setup': <String, Object?>{}},
      {'game': 'whist', 'setup': 3},
      {
        'game': 'krone',
        'setup': {
          'players': 4,
          'level': 'easy',
          'rules': {
            'packs': [11],
            'rounds': 3,
          },
        },
      },
    ]) {
      expect(() => TableSetup.fromJson(json), throwsFormatException);
    }
  });

  test('Spielstand von Tarock', () {
    const saved = SavedTarock(
      setup: TarockSetup(),
      completedRounds: 2,
      lastDealer: 3,
      scores: [4, -6, 1, 1],
    );
    Map<String, Object?> json() =>
        jsonDecode(jsonEncode(saved.toJson())) as Map<String, Object?>;
    expect(SavedTarock.fromJson(json()).toJson(), saved.toJson());
    for (final (key, value) in [
      ('scores', [1, 2]),
      ('completedRounds', 8),
      ('lastDealer', 4),
    ]) {
      expect(
        () => SavedTarock.fromJson(json()..[key] = value),
        throwsArgumentError,
      );
    }
  });

  test('Spielstand von Kingsrush', () {
    final saved = SavedKrone(
      setup: KroneSetup(players: 5),
      completedRounds: 2,
      lastDealer: 4,
      scores: const [4, 6, 2, 1, 1],
      lastFinishOrder: const [1, 0, 2, 4, 3],
    );
    Map<String, Object?> json() =>
        jsonDecode(jsonEncode(saved.toJson())) as Map<String, Object?>;
    expect(SavedKrone.fromJson(json()).toJson(), saved.toJson());
    expect(
      () => SavedKrone.fromJson(json()..['scores'] = [1, 2]),
      throwsFormatException,
    );
    expect(
      () => SavedKrone.fromJson(json()..['completedRounds'] = 4),
      throwsArgumentError,
    );
  });
}
