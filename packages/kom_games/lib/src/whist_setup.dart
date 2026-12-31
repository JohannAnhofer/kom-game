import 'dart:math';

import 'package:whist_core/whist_core.dart';

import 'bot_thinking.dart';
import 'game_kind.dart';
import 'game_setup.dart';

/// Die Spielarten von Whist.
enum WhistVariant {
  classic('Klassisch', 'Classic'),
  duel('Zu zweit', 'Two players'),
  knockout('Knock-out', 'Knockout'),
  solo('Solo', 'Solo');

  const WhistVariant(this._german, this._english);
  final String _german;
  final String _english;
  String get label => tr(_german, _english);
}

/// Was vor einer Partie Whist gewählt wird.
class WhistSetup extends GameSetup {
  const WhistSetup({
    this.variant = WhistVariant.classic,
    this.knockoutPlayers = 4,
    this.level = BotLevel.medium,
    this.rules = const WhistRules(),
    this.soloRules = const SoloRules(),
  });

  factory WhistSetup.fromJson(Map<String, Object?> json) => WhistSetup(
    // Fehlt in Spielständen vor Version 0.11.
    variant: switch (json['variant']) {
      final String name => WhistVariant.values.byName(name),
      _ => WhistVariant.classic,
    },
    knockoutPlayers: (json['knockoutPlayers'] as int? ?? 4).clamp(
      knockoutMinPlayers,
      knockoutMaxPlayers,
    ),
    level: BotLevel.values.byName(json['level']! as String),
    rules: WhistRules.fromJson(json['rules']! as Map<String, Object?>),
    // Fehlt in Spielständen vor Version 0.13.
    soloRules: switch (json['soloRules']) {
      final Map<String, Object?> json => SoloRules.fromJson(json),
      _ => const SoloRules(),
    },
  );

  final WhistVariant variant;

  /// Spieler beim Knock-out-Whist. Sonst steht die Zahl fest.
  final int knockoutPlayers;
  @override
  GameKind get kind => GameKind.whist;

  @override
  final BotLevel level;

  /// Gelten zu viert und zu zweit.
  final WhistRules rules;
  final SoloRules soloRules;

  @override
  int get players => switch (variant) {
    WhistVariant.classic || WhistVariant.solo => whistPlayers,
    WhistVariant.duel => duelPlayers,
    WhistVariant.knockout => knockoutPlayers,
  };

  @override
  String get title => switch (variant) {
    WhistVariant.classic => tr(
      'Klassisches Whist zu viert',
      'Classic whist for four',
    ),
    WhistVariant.duel => tr(
      'Whist zu zweit mit Stapel',
      'Whist for two with a stock',
    ),
    WhistVariant.knockout => tr(
      'Knock-out-Whist mit $players Spielern',
      'Knockout whist with $players players',
    ),
    WhistVariant.solo => tr(
      'Solo-Whist mit Ansagen',
      'Solo whist with bidding',
    ),
  };

  @override
  TableGame tableGame({SavedWhist? resumeFrom}) => switch (variant) {
    WhistVariant.classic => WhistGame(
      settings: rules,
      createBot: level.pick(
        WhistEasyBot.new,
        WhistMediumBot.new,
        WhistHardBot.new,
      ),
      think: thinkInBackground,
      resume: resumeFrom?.toMatch,
    ),
    WhistVariant.duel => DuelGame(
      settings: rules,
      createBot: level.pick(
        DuelEasyBot.new,
        DuelMediumBot.new,
        DuelHardBot.new,
      ),
      think: thinkInBackground,
      resume: resumeFrom?.toDuelMatch,
    ),
    WhistVariant.knockout => KnockoutGame(
      createBot: level.pick(
        KnockoutEasyBot.new,
        KnockoutMediumBot.new,
        KnockoutHardBot.new,
      ),
      think: thinkInBackground,
      resume: resumeFrom?.toKnockoutMatch,
    ),
    WhistVariant.solo => SoloGame(
      settings: soloRules,
      createBot: level.pick(
        SoloEasyBot.new,
        SoloMediumBot.new,
        SoloHardBot.new,
      ),
      think: thinkInBackground,
      resume: resumeFrom?.toSoloMatch,
    ),
  };

  @override
  SavedWhist? savedAfter(MatchSnapshot table) {
    if (table.phase == MatchPhase.matchOver) return null;
    return switch (table) {
      WhistSnapshot() => SavedWhist(
        setup: this,
        completedRounds: table.roundNumber,
        lastDealer: table.dealer,
        // Nach einer gewonnenen Partie beginnt die nächste bei null.
        scores: table.isGameOver ? const [0, 0] : table.scores,
        games: table.games,
      ),
      DuelSnapshot() => SavedWhist(
        setup: this,
        completedRounds: table.roundNumber,
        lastDealer: table.dealer,
        scores: table.scores,
      ),
      KnockoutSnapshot() => SavedWhist(
        setup: this,
        completedRounds: table.roundNumber,
        lastDealer: table.start.dealer,
        knockout: KnockoutProgress(
          standing: table.standing,
          lastTricks: KnockoutBoard.after(table.start, table.events).tricks,
          graceUsed: table.graceUsed,
        ),
      ),
      SoloSnapshot() => SavedWhist(
        setup: this,
        completedRounds: table.completedRounds,
        lastDealer: table.dealer,
        scores: table.scores,
      ),
      _ => throw ArgumentError.value(table, 'table'),
    };
  }

  WhistSetup copyWith({
    WhistVariant? variant,
    int? knockoutPlayers,
    BotLevel? level,
    WhistRules? rules,
    SoloRules? soloRules,
  }) => WhistSetup(
    variant: variant ?? this.variant,
    knockoutPlayers: knockoutPlayers ?? this.knockoutPlayers,
    level: level ?? this.level,
    rules: rules ?? this.rules,
    soloRules: soloRules ?? this.soloRules,
  );

  @override
  Map<String, Object?> toJson() => {
    'variant': variant.name,
    'knockoutPlayers': knockoutPlayers,
    'level': level.name,
    'rules': rules.toJson(),
    'soloRules': soloRules.toJson(),
  };
}

/// Spielstand von Whist zwischen zwei Runden. Der Mensch sitzt auf Platz 0.
class SavedWhist extends SavedGame {
  const SavedWhist({
    required this.setup,
    required this.completedRounds,
    required this.lastDealer,
    this.scores = const [],
    this.games = const [0, 0],
    this.knockout,
  });

  factory SavedWhist.fromJson(Map<String, Object?> json) {
    final saved = SavedWhist(
      setup: WhistSetup.fromJson(json['setup']! as Map<String, Object?>),
      completedRounds: json['completedRounds']! as int,
      lastDealer: json['lastDealer']! as int,
      scores: (json['scores']! as List).cast<int>().toList(),
      games: (json['games'] as List?)?.cast<int>().toList() ?? const [0, 0],
      knockout: switch (json['knockout']) {
        final Map<String, Object?> json => KnockoutProgress.fromJson(json),
        _ => null,
      },
    );
    if (saved.setup.variant == WhistVariant.knockout &&
        saved.knockout?.standing.length != saved.setup.players) {
      throw const FormatException('Spielerzahl passt nicht zum Stand');
    }
    return saved..check();
  }

  @override
  final WhistSetup setup;
  final int completedRounds;
  final int lastDealer;

  /// Zuerst die eigenen Punkte, dann die der Gegner, beim Solo-Whist je
  /// Spieler. Leer beim Knock-out-Whist, dort gilt [knockout].
  final List<int> scores;

  /// Gewonnene Partien beim Robber, zuerst die eigenen.
  final List<int> games;
  final KnockoutProgress? knockout;

  @override
  String get progress => '$next, $summary';

  /// Womit es weitergeht: der Runde oder beim Robber der Partie.
  String get next => setup.variant == WhistVariant.classic && setup.rules.rubber
      ? tr(
          'Partie ${games[0] + games[1] + 1}',
          'Game ${games[0] + games[1] + 1}',
        )
      : tr('Runde ${completedRounds + 1}', 'Round ${completedRounds + 1}');

  /// Wie es steht, in wenigen Worten.
  String get summary => switch (knockout) {
    final k? => tr(
      'noch ${k.standing.where((s) => s.isIn).length} Spieler',
      '${k.standing.where((s) => s.isIn).length} players left',
    ),
    null when setup.variant == WhistVariant.solo => tr(
      'du hast ${signed(scores.first)}',
      'you have ${signed(scores.first)}',
    ),
    null => tr('Stand ${scores.join(' : ')}', 'Score ${scores.join(' : ')}'),
  };

  WhistMatch toMatch(Random random) => WhistMatch.resume(
    rules: setup.rules,
    completedRounds: completedRounds,
    lastDealer: lastDealer,
    scores: scores,
    games: games,
    random: random,
  );

  /// Die Partie zu zweit.
  DuelMatch toDuelMatch(Random random) => DuelMatch.resume(
    rules: setup.rules,
    completedRounds: completedRounds,
    lastDealer: lastDealer,
    scores: scores,
    random: random,
  );

  KnockoutMatch toKnockoutMatch(Random random) => KnockoutMatch.resume(
    completedRounds: completedRounds,
    lastDealer: lastDealer,
    standing: knockout!.standing,
    lastTricks: knockout!.lastTricks,
    graceUsed: knockout!.graceUsed,
    random: random,
  );

  SoloMatch toSoloMatch(Random random) => SoloMatch.resume(
    rules: setup.soloRules,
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
    'games': games,
    'knockout': knockout?.toJson(),
  };
}

/// Punkte mit Vorzeichen: „+3“, „0“, „−1“.
String signed(int points) => switch (points) {
  > 0 => '+$points',
  < 0 => '−${-points}',
  _ => '0',
};

/// Was beim Knock-out-Whist statt Punkten in die nächste Runde mitgeht.
class KnockoutProgress {
  const KnockoutProgress({
    required this.standing,
    required this.lastTricks,
    required this.graceUsed,
  });

  factory KnockoutProgress.fromJson(Map<String, Object?> json) =>
      KnockoutProgress(
        standing: [
          for (final s in json['standing']! as List)
            KnockoutStanding.values.byName(s as String),
        ],
        lastTricks: (json['lastTricks']! as List).cast<int>().toList(),
        graceUsed: json['graceUsed']! as bool,
      );

  final List<KnockoutStanding> standing;

  /// Stiche der letzten Runde. Wer die meisten hatte, bestimmt den Trumpf.
  final List<int> lastTricks;
  final bool graceUsed;

  Map<String, Object?> toJson() => {
    'standing': [for (final s in standing) s.name],
    'lastTricks': lastTricks,
    'graceUsed': graceUsed,
  };
}
