import 'dart:math';

import 'package:schnapsen_core/schnapsen_core.dart';

import 'bot_thinking.dart';
import 'game_kind.dart';
import 'game_setup.dart';

/// Was vor einer Partie Schnapsen gewählt wird.
class SchnapsenSetup extends GameSetup {
  const SchnapsenSetup({this.level = BotLevel.medium, this.players = 2});

  factory SchnapsenSetup.fromJson(Map<String, Object?> json) => SchnapsenSetup(
    level: BotLevel.values.byName(json['level']! as String),
    // Fehlt in Spielständen vor dem Spiel zu dritt.
    players: (json['players'] as int? ?? 2).clamp(minPlayers, maxPlayers),
  );

  static const minPlayers = schnapsenPlayers;
  static final int maxPlayers = ContractSeats.four.players;

  @override
  GameKind get kind => GameKind.schnapsen;

  @override
  String get title => switch (players) {
    2 => tr('Schnapsen zu zweit', 'Schnapsen for two'),
    3 => tr(
      'Schnapsen zu dritt mit Ansagen',
      'Schnapsen for three with bidding',
    ),
    _ => tr('Bauernschnapsen zu viert', 'Bauernschnapsen for four'),
  };

  @override
  final BotLevel level;
  @override
  final int players;

  @override
  TableGame tableGame({SavedSchnapsen? resumeFrom}) => players == 2
      ? SchnapsenGame(
          createBot: level.pick(
            SchnapsenEasyBot.new,
            SchnapsenMediumBot.new,
            SchnapsenHardBot.new,
          ),
          think: thinkInBackground,
          resume: resumeFrom?.toMatch,
          other: _withPlayers,
        )
      : ContractGame(
          ContractSeats.of(players),
          createBot: level.pick(
            ContractBot.easy,
            ContractBot.medium,
            ContractBot.hard,
          ),
          think: thinkInBackground,
          resume: resumeFrom?.toContractMatch,
          other: _withPlayers,
        );

  TableGame _withPlayers(int size) => copyWith(players: size).tableGame();

  @override
  SavedSchnapsen? savedAfter(MatchSnapshot table) {
    if (table.phase == MatchPhase.matchOver) return null;
    final (dealer, scores) = switch (table) {
      SchnapsenSnapshot() => (table.dealer, table.scores),
      ContractSnapshot() => (table.dealer, table.scores),
      _ => throw ArgumentError.value(table, 'table'),
    };
    return SavedSchnapsen(
      setup: this,
      completedRounds: table.roundNumber,
      lastDealer: dealer,
      scores: scores,
    );
  }

  SchnapsenSetup copyWith({BotLevel? level, int? players}) => SchnapsenSetup(
    level: level ?? this.level,
    players: players ?? this.players,
  );

  @override
  Map<String, Object?> toJson() => {'level': level.name, 'players': players};
}

/// Spielstand von Schnapsen zwischen zwei Runden. Der Mensch sitzt auf Platz 0.
class SavedSchnapsen extends SavedGame {
  const SavedSchnapsen({
    required this.setup,
    required this.completedRounds,
    required this.lastDealer,
    required this.scores,
  });

  factory SavedSchnapsen.fromJson(Map<String, Object?> json) {
    final saved = SavedSchnapsen(
      setup: SchnapsenSetup.fromJson(json['setup']! as Map<String, Object?>),
      completedRounds: json['completedRounds']! as int,
      lastDealer: json['lastDealer']! as int,
      scores: (json['scores']! as List).cast<int>().toList(),
    );
    if (saved.setup.players != saved.scores.length) {
      throw const FormatException('Spielerzahl passt nicht zum Punktestand');
    }
    return saved..check();
  }

  @override
  final SchnapsenSetup setup;
  final int completedRounds;
  final int lastDealer;

  /// Je Spieler; zu viert haben Partner gleich viele Punkte.
  final List<int> scores;

  @override
  String get progress => tr(
    'Runde ${completedRounds + 1}, Stand $standing',
    'round ${completedRounds + 1}, score $standing',
  );

  /// Der Stand als Text, zu viert je Paar.
  String get standing =>
      (scores.length == 4 ? scores.take(2) : scores).join(' : ');

  /// Die Partie zu zweit.
  SchnapsenMatch toMatch(Random random) => SchnapsenMatch.resume(
    completedRounds: completedRounds,
    lastDealer: lastDealer,
    scores: scores,
    random: random,
  );

  /// Die Partie zu dritt oder zu viert.
  ContractMatch toContractMatch(Random random) => ContractMatch.resume(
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
