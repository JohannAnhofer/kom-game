import 'dart:math';

import 'package:krone_core/krone_core.dart';

import 'bot_thinking.dart';
import 'game_kind.dart';
import 'game_setup.dart';

/// Was vor einer Partie Kingsrush gewählt wird.
class KroneSetup extends GameSetup {
  KroneSetup({
    this.players = 4,
    this.level = BotLevel.medium,
    KroneRules? rules,
  }) : rules = rules ?? KroneRules();

  factory KroneSetup.fromJson(Map<String, Object?> json) => KroneSetup(
    players: (json['players']! as int).clamp(kroneMinPlayers, kroneMaxPlayers),
    level: BotLevel.values.byName(json['level']! as String),
    rules: KroneRules.fromJson(json['rules']! as Map<String, Object?>),
  );

  @override
  GameKind get kind => GameKind.krone;

  @override
  String get title => tr(
    '${kind.label}: Der Kampf um die Krone',
    '${kind.label}: The Battle for the Crown',
  );

  @override
  final int players;
  @override
  final BotLevel level;
  final KroneRules rules;

  /// So viele Karten bekommt jeder höchstens.
  int get cardsEach => (rules.packs.length * cardsPerPack / players).ceil();

  @override
  TableGame tableGame({SavedKrone? resumeFrom}) => KroneGame(
    settings: rules,
    createBot: level.pick(
      KroneEasyBot.new,
      KroneMediumBot.new,
      KroneHardBot.new,
    ),
    think: thinkInBackground,
    resume: resumeFrom?.toMatch,
  );

  @override
  SavedKrone? savedAfter(KroneSnapshot table) =>
      table.phase == MatchPhase.matchOver
      ? null
      : SavedKrone(
          setup: this,
          completedRounds: table.roundNumber,
          lastDealer: table.dealer,
          scores: table.scores,
          lastFinishOrder: table.lastFinishOrder!,
        );

  KroneSetup copyWith({int? players, BotLevel? level, KroneRules? rules}) =>
      KroneSetup(
        players: players ?? this.players,
        level: level ?? this.level,
        rules: rules ?? this.rules,
      );

  @override
  Map<String, Object?> toJson() => {
    'players': players,
    'level': level.name,
    'rules': rules.toJson(),
  };
}

/// Spielstand von Kingsrush zwischen zwei Runden. Der Mensch sitzt auf
/// Platz 0.
class SavedKrone extends SavedGame {
  const SavedKrone({
    required this.setup,
    required this.completedRounds,
    required this.lastDealer,
    required this.scores,
    required this.lastFinishOrder,
  });

  factory SavedKrone.fromJson(Map<String, Object?> json) {
    final saved = SavedKrone(
      setup: KroneSetup.fromJson(json['setup']! as Map<String, Object?>),
      completedRounds: json['completedRounds']! as int,
      lastDealer: json['lastDealer']! as int,
      scores: (json['scores']! as List).cast<int>().toList(),
      lastFinishOrder: (json['lastFinishOrder']! as List).cast<int>().toList(),
    );
    if (saved.scores.length != saved.setup.players) {
      throw const FormatException('Spielerzahl passt nicht zum Punktestand');
    }
    return saved..check();
  }

  @override
  final KroneSetup setup;
  final int completedRounds;
  final int lastDealer;
  final List<int> scores;
  final List<int> lastFinishOrder;

  @override
  String get progress => tr(
    'Runde ${completedRounds + 1} von ${setup.rules.rounds}',
    'round ${completedRounds + 1} of ${setup.rules.rounds}',
  );

  KroneMatch toMatch(Random random) => KroneMatch.resume(
    rules: setup.rules,
    completedRounds: completedRounds,
    lastDealer: lastDealer,
    scores: scores,
    lastFinishOrder: lastFinishOrder,
    random: random,
  );

  @override
  Map<String, Object?> toJson() => {
    'setup': setup.toJson(),
    'completedRounds': completedRounds,
    'lastDealer': lastDealer,
    'scores': scores,
    'lastFinishOrder': lastFinishOrder,
  };
}
