import 'dart:convert';

import 'package:kom_games/kom_games.dart';
import 'package:krone_core/krone_core.dart';
import 'package:praesident_core/praesident_core.dart';
import 'package:test/test.dart';

void main() {
  test('jede Partie kommt unverändert beim Server an', () {
    for (final setup in [
      TableSetup.praesident(
        const GameSetup(
          players: 6,
          level: BotLevel.hard,
          settings: RuleSettings(packs: 3, rounds: 7, oneTurnPerTrick: true),
        ),
      ),
      for (final v in WhistVariant.values)
        TableSetup.whist(WhistSetup(variant: v, knockoutPlayers: 6)),
      for (final n in [2, 3, 4])
        TableSetup.schnapsen(SchnapsenSetup(players: n)),
      TableSetup.krone(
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

  test('Spielstand von Kronenkampf', () {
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
