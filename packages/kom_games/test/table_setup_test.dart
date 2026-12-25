import 'dart:convert';

import 'package:kom_games/kom_games.dart';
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
    ]) {
      final text = jsonEncode(setup.toJson());
      final copy = TableSetup.fromJson(
        jsonDecode(text) as Map<String, Object?>,
      );
      expect(jsonEncode(copy.toJson()), text);
      expect(copy.game.id, setup.game.id);
      expect(copy.game.rules, setup.game.rules);
      expect(copy.size, setup.size);
    }
  });

  test('Unsinn wird abgelehnt', () {
    for (final json in <Map<String, Object?>>[
      {},
      {'game': 'mau-mau', 'setup': <String, Object?>{}},
      {'game': 'whist', 'setup': <String, Object?>{}},
      {'game': 'whist', 'setup': 3},
    ]) {
      expect(() => TableSetup.fromJson(json), throwsFormatException);
    }
  });
}
