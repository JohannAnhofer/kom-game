import 'dart:math';

import 'package:praesident_core/praesident_core.dart';

import 'bot_thinking.dart';
import 'game_kind.dart';
import 'game_setup.dart';

/// Was vor einer Partie Präsident gewählt wird.
class PraesidentSetup extends GameSetup {
  const PraesidentSetup({
    this.players = 4,
    this.level = BotLevel.medium,
    this.settings = const RuleSettings(),
  });

  factory PraesidentSetup.fromJson(Map<String, Object?> json) =>
      PraesidentSetup(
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

  @override
  GameKind get kind => GameKind.praesident;

  @override
  String get title =>
      tr('Präsident mit Rommé-Karten', 'President with rummy cards');

  @override
  final int players;
  @override
  final BotLevel level;
  final RuleSettings settings;

  @override
  TableGame tableGame({SavedPraesident? resumeFrom}) => PraesidentGame(
    settings: settings,
    createBot: level.pick(EasyBot.new, MediumBot.new, HardBot.new),
    think: thinkInBackground,
    resume: resumeFrom?.toMatch,
  );

  @override
  SavedPraesident? savedAfter(PraesidentSnapshot table) =>
      table.phase == MatchPhase.matchOver
      ? null
      : SavedPraesident(
          setup: this,
          completedRounds: table.roundNumber,
          scores: table.scores,
          lastFinishOrder: table.lastFinishOrder!,
        );

  PraesidentSetup copyWith({
    int? players,
    BotLevel? level,
    RuleSettings? settings,
  }) => PraesidentSetup(
    players: players ?? this.players,
    level: level ?? this.level,
    settings: settings ?? this.settings,
  );

  @override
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

/// Spielstand von Präsident zwischen zwei Runden.
class SavedPraesident extends SavedGame {
  const SavedPraesident({
    required this.setup,
    required this.completedRounds,
    required this.scores,
    required this.lastFinishOrder,
  });

  factory SavedPraesident.fromJson(Map<String, Object?> json) {
    final saved = SavedPraesident(
      setup: PraesidentSetup.fromJson(json['setup']! as Map<String, Object?>),
      completedRounds: json['completedRounds']! as int,
      scores: (json['scores']! as List).cast<int>().toList(),
      lastFinishOrder: (json['lastFinishOrder']! as List).cast<int>().toList(),
    );
    if (saved.scores.length != saved.setup.players) {
      throw const FormatException('Spielerzahl passt nicht zum Punktestand');
    }
    return saved..check();
  }

  @override
  final PraesidentSetup setup;
  final int completedRounds;
  final List<int> scores;
  final List<int> lastFinishOrder;

  @override
  String get progress => tr(
    'Runde ${completedRounds + 1} von ${setup.settings.rounds}',
    'round ${completedRounds + 1} of ${setup.settings.rounds}',
  );

  Match toMatch(Random random) => Match.resume(
    settings: setup.settings,
    completedRounds: completedRounds,
    scores: scores,
    lastFinishOrder: lastFinishOrder,
    random: random,
  );

  @override
  Map<String, Object?> toJson() => {
    'setup': setup.toJson(),
    'completedRounds': completedRounds,
    'scores': scores,
    'lastFinishOrder': lastFinishOrder,
  };
}
