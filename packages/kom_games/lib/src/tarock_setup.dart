import 'dart:math';

import 'package:tarock_core/tarock_core.dart';

import 'bot_thinking.dart';
import 'game_kind.dart';
import 'game_setup.dart';
import 'whist_setup.dart' show signed;

/// Was vor einer Partie Tarock gewählt wird. Gespielt wird Königrufen.
class TarockSetup extends GameSetup {
  const TarockSetup({
    this.level = BotLevel.medium,
    this.rules = const TarockRules(),
  });

  factory TarockSetup.fromJson(Map<String, Object?> json) => TarockSetup(
    level: BotLevel.values.byName(json['level']! as String),
    rules: TarockRules.fromJson(json['rules']! as Map<String, Object?>),
  );

  @override
  GameKind get kind => GameKind.tarock;

  @override
  int get players => tarockPlayers;

  @override
  final BotLevel level;
  final TarockRules rules;

  @override
  String get title =>
      tr('Tarock: Königrufen zu viert', 'Tarock: Königrufen for four');

  @override
  TableGame tableGame({SavedTarock? resumeFrom}) => TarockGame(
    settings: rules,
    createBot: level.pick(
      TarockEasyBot.new,
      TarockMediumBot.new,
      TarockHardBot.new,
    ),
    think: thinkInBackground,
    resume: resumeFrom?.toMatch,
  );

  @override
  SavedTarock? savedAfter(TarockSnapshot table) =>
      table.phase == MatchPhase.matchOver
      ? null
      : SavedTarock(
          setup: this,
          completedRounds: table.roundNumber,
          lastDealer: table.dealer,
          scores: table.scores,
        );

  TarockSetup copyWith({BotLevel? level, TarockRules? rules}) =>
      TarockSetup(level: level ?? this.level, rules: rules ?? this.rules);

  @override
  Map<String, Object?> toJson() => {
    'level': level.name,
    'rules': rules.toJson(),
  };
}

/// Spielstand von Tarock zwischen zwei Runden. Der Mensch sitzt auf Platz 0.
class SavedTarock extends SavedGame {
  const SavedTarock({
    required this.setup,
    required this.completedRounds,
    required this.lastDealer,
    required this.scores,
  });

  factory SavedTarock.fromJson(Map<String, Object?> json) => SavedTarock(
    setup: TarockSetup.fromJson(json['setup']! as Map<String, Object?>),
    completedRounds: json['completedRounds']! as int,
    lastDealer: json['lastDealer']! as int,
    scores: (json['scores']! as List).cast<int>().toList(),
  )..check();

  @override
  final TarockSetup setup;
  final int completedRounds;
  final int lastDealer;
  final List<int> scores;

  @override
  String get progress => tr(
    'Runde ${completedRounds + 1}, du hast ${signed(scores.first)}',
    'Round ${completedRounds + 1}, you have ${signed(scores.first)}',
  );

  TarockMatch toMatch(Random random) => TarockMatch.resume(
    rules: setup.rules,
    completedRounds: completedRounds,
    lastDealer: lastDealer,
    scores: scores,
    random: random,
  );

  @override
  Map<String, Object?> toJson() => {
    'setup': setup.toJson(),
    'completedRounds': completedRounds,
    'lastDealer': lastDealer,
    'scores': scores,
  };
}
