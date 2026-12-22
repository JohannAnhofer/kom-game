import 'dart:math';

import 'package:praesident_core/praesident_core.dart';

/// Stärke der KI-Gegner.
enum BotLevel {
  easy('Leicht'),
  medium('Mittel'),
  hard('Schwer');

  const BotLevel(this.label);
  final String label;

  Bot create(Random random) => switch (this) {
    BotLevel.easy => EasyBot(random: random),
    BotLevel.medium => MediumBot(),
    BotLevel.hard => HardBot(random: random),
  };

  Bot createDefault() => create(Random());
}

/// Was vor einer Partie gewählt wird.
class GameSetup {
  const GameSetup({
    this.players = 4,
    this.level = BotLevel.medium,
    this.settings = const RuleSettings(),
  });

  factory GameSetup.fromJson(Map<String, Object?> json) => GameSetup(
    players: (json['players']! as int).clamp(minPlayers, maxPlayers),
    level: BotLevel.values.byName(json['level']! as String),
    settings: RuleSettings(
      packs: (json['packs']! as int).clamp(1, maxPacks),
      rounds: (json['rounds']! as int).clamp(1, maxRounds),
      jokersAreWild: json['jokersAreWild']! as bool,
      passIsFinal: json['passIsFinal']! as bool,
      // Fehlt in Spielständen vor Version 0.3.
      oneTurnPerTrick: json['oneTurnPerTrick'] as bool? ?? false,
    ),
  );

  static const minPlayers = 3;
  static const maxPlayers = 8;
  static const maxPacks = 4;
  static const maxRounds = 20;

  final int players;
  final BotLevel level;
  final RuleSettings settings;

  GameSetup copyWith({int? players, BotLevel? level, RuleSettings? settings}) =>
      GameSetup(
        players: players ?? this.players,
        level: level ?? this.level,
        settings: settings ?? this.settings,
      );

  Map<String, Object?> toJson() => {
    'players': players,
    'level': level.name,
    'packs': settings.packs,
    'rounds': settings.rounds,
    'jokersAreWild': settings.jokersAreWild,
    'passIsFinal': settings.passIsFinal,
    'oneTurnPerTrick': settings.oneTurnPerTrick,
  };
}

/// Spielstand zwischen zwei Runden.
class SavedGame {
  const SavedGame({
    required this.setup,
    required this.completedRounds,
    required this.scores,
    required this.lastFinishOrder,
  });

  factory SavedGame.fromJson(Map<String, Object?> json) {
    final saved = SavedGame(
      setup: GameSetup.fromJson(json['setup']! as Map<String, Object?>),
      completedRounds: json['completedRounds']! as int,
      scores: (json['scores']! as List).cast<int>().toList(),
      lastFinishOrder: (json['lastFinishOrder']! as List).cast<int>().toList(),
    );
    if (saved.scores.length != saved.setup.players) {
      throw const FormatException('Spielerzahl passt nicht zum Punktestand');
    }
    saved.toMatch(Random()); // prüft den Rest
    return saved;
  }

  final GameSetup setup;
  final int completedRounds;
  final List<int> scores;
  final List<int> lastFinishOrder;

  Match toMatch(Random random) => Match.resume(
    settings: setup.settings,
    completedRounds: completedRounds,
    scores: scores,
    lastFinishOrder: lastFinishOrder,
    random: random,
  );

  Map<String, Object?> toJson() => {
    'setup': setup.toJson(),
    'completedRounds': completedRounds,
    'scores': scores,
    'lastFinishOrder': lastFinishOrder,
  };
}
