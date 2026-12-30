import 'dart:math';

import 'package:krone_core/krone_core.dart';
import 'package:praesident_core/praesident_core.dart';
import 'package:schnapsen_core/schnapsen_core.dart';
import 'package:whist_core/whist_core.dart';

import 'bot_thinking.dart';

/// Die Spiele der App. Ein neues Spiel bekommt hier einen Eintrag.
enum GameKind {
  praesident('Präsident', 'President'),
  whist('Whist', 'Whist'),
  schnapsen('Schnapsen', 'Schnapsen'),
  krone('Kingsrush', 'Kingsrush');

  const GameKind(this._german, this._english);
  final String _german;
  final String _english;
  String get label => tr(_german, _english);

  /// Kennung aus den Nachrichten der Tischleitung.
  static GameKind? byId(String id) => switch (id) {
    PraesidentGame.gameId => praesident,
    WhistGame.gameId ||
    DuelGame.gameId ||
    KnockoutGame.gameId ||
    SoloGame.gameId => whist,
    SchnapsenGame.gameId ||
    ContractGame.threeId ||
    ContractGame.fourId => schnapsen,
    KroneGame.gameId => krone,
    _ => null,
  };
}

/// Stärke der KI-Gegner.
enum BotLevel {
  easy('Leicht', 'Easy'),
  medium('Mittel', 'Medium'),
  hard('Schwer', 'Hard');

  const BotLevel(this._german, this._english);
  final String _german;
  final String _english;
  String get label => tr(_german, _english);

  Bot create(Random random) => switch (this) {
    BotLevel.easy => EasyBot(random: random),
    BotLevel.medium => MediumBot(),
    BotLevel.hard => HardBot(random: random),
  };

  Bot createDefault() => create(Random());

  WhistBot createWhist() => switch (this) {
    BotLevel.easy => WhistEasyBot(),
    BotLevel.medium => WhistMediumBot(),
    BotLevel.hard => WhistHardBot(),
  };

  /// Für Whist zu zweit.
  DuelBot createDuel() => switch (this) {
    BotLevel.easy => DuelEasyBot(),
    BotLevel.medium => DuelMediumBot(),
    BotLevel.hard => DuelHardBot(),
  };

  KnockoutBot createKnockout() => switch (this) {
    BotLevel.easy => KnockoutEasyBot(),
    BotLevel.medium => KnockoutMediumBot(),
    BotLevel.hard => KnockoutHardBot(),
  };

  SoloBot createSolo() => switch (this) {
    BotLevel.easy => SoloEasyBot(),
    BotLevel.medium => SoloMediumBot(),
    BotLevel.hard => SoloHardBot(),
  };

  SchnapsenBot createSchnapsen() => switch (this) {
    BotLevel.easy => SchnapsenEasyBot(),
    BotLevel.medium => SchnapsenMediumBot(),
    BotLevel.hard => SchnapsenHardBot(),
  };

  /// Für Schnapsen mit Ansagen.
  ContractBot createContract() => switch (this) {
    BotLevel.easy => ContractBot.easy(),
    BotLevel.medium => ContractBot.medium(),
    BotLevel.hard => ContractBot.hard(),
  };

  KroneBot createKrone() => switch (this) {
    BotLevel.easy => KroneEasyBot(),
    BotLevel.medium => KroneMediumBot(),
    BotLevel.hard => KroneHardBot(),
  };
}

/// Was vor einer Partie Präsident gewählt wird.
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

  TableGame get tableGame => PraesidentGame(
    settings: settings,
    createBot: level.createDefault,
    think: thinkInBackground,
  );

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

/// Spielstand von Präsident zwischen zwei Runden.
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
class WhistSetup {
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
  final BotLevel level;

  /// Gelten zu viert und zu zweit.
  final WhistRules rules;
  final SoloRules soloRules;

  int get players => switch (variant) {
    WhistVariant.classic || WhistVariant.solo => whistPlayers,
    WhistVariant.duel => duelPlayers,
    WhistVariant.knockout => knockoutPlayers,
  };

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

  /// Das Spiel für die Tischleitung, auf Wunsch ab dem Stand [resumeFrom].
  TableGame tableGame({SavedWhist? resumeFrom}) => switch (variant) {
    WhistVariant.classic => WhistGame(
      settings: rules,
      createBot: level.createWhist,
      think: thinkWhistInBackground,
      resume: resumeFrom?.toMatch,
    ),
    WhistVariant.duel => DuelGame(
      settings: rules,
      createBot: level.createDuel,
      think: thinkDuelInBackground,
      resume: resumeFrom?.toDuelMatch,
    ),
    WhistVariant.knockout => KnockoutGame(
      createBot: level.createKnockout,
      think: thinkKnockoutInBackground,
      resume: resumeFrom?.toKnockoutMatch,
    ),
    WhistVariant.solo => SoloGame(
      settings: soloRules,
      createBot: level.createSolo,
      think: thinkSoloInBackground,
      resume: resumeFrom?.toSoloMatch,
    ),
  };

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

  Map<String, Object?> toJson() => {
    'variant': variant.name,
    'knockoutPlayers': knockoutPlayers,
    'level': level.name,
    'rules': rules.toJson(),
    'soloRules': soloRules.toJson(),
  };
}

/// Spielstand von Whist zwischen zwei Runden. Der Mensch sitzt auf Platz 0.
class SavedWhist {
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
    // Prüft die Werte.
    switch (saved.setup.variant) {
      case WhistVariant.classic:
        saved.toMatch(Random());
      case WhistVariant.duel:
        saved.toDuelMatch(Random());
      case WhistVariant.knockout:
        if (saved.knockout?.standing.length != saved.setup.players) {
          throw const FormatException('Spielerzahl passt nicht zum Stand');
        }
        saved.toKnockoutMatch(Random());
      case WhistVariant.solo:
        saved.toSoloMatch(Random());
    }
    return saved;
  }

  final WhistSetup setup;
  final int completedRounds;
  final int lastDealer;

  /// Zuerst die eigenen Punkte, dann die der Gegner, beim Solo-Whist je
  /// Spieler. Leer beim Knock-out-Whist, dort gilt [knockout].
  final List<int> scores;

  /// Gewonnene Partien beim Robber, zuerst die eigenen.
  final List<int> games;
  final KnockoutProgress? knockout;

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

/// Was vor einer Partie Schnapsen gewählt wird.
class SchnapsenSetup {
  const SchnapsenSetup({this.level = BotLevel.medium, this.players = 2});

  factory SchnapsenSetup.fromJson(Map<String, Object?> json) => SchnapsenSetup(
    level: BotLevel.values.byName(json['level']! as String),
    // Fehlt in Spielständen vor dem Spiel zu dritt.
    players: (json['players'] as int? ?? 2).clamp(minPlayers, maxPlayers),
  );

  static const minPlayers = schnapsenPlayers;
  static final int maxPlayers = ContractSeats.four.players;

  final BotLevel level;
  final int players;

  /// Das Spiel für die Tischleitung, auf Wunsch ab dem Stand [resumeFrom].
  TableGame tableGame({SavedSchnapsen? resumeFrom}) => players == 2
      ? SchnapsenGame(
          createBot: level.createSchnapsen,
          think: thinkSchnapsenInBackground,
          resume: resumeFrom?.toMatch,
          other: _withPlayers,
        )
      : ContractGame(
          ContractSeats.of(players),
          createBot: level.createContract,
          think: thinkContractInBackground,
          resume: resumeFrom?.toContractMatch,
          other: _withPlayers,
        );

  TableGame _withPlayers(int size) => copyWith(players: size).tableGame();

  SchnapsenSetup copyWith({BotLevel? level, int? players}) => SchnapsenSetup(
    level: level ?? this.level,
    players: players ?? this.players,
  );

  Map<String, Object?> toJson() => {'level': level.name, 'players': players};
}

/// Spielstand von Schnapsen zwischen zwei Runden. Der Mensch sitzt auf Platz 0.
class SavedSchnapsen {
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
    // Prüft die Werte.
    if (saved.setup.players != saved.scores.length) {
      throw ArgumentError.value(saved.scores, 'scores');
    }
    if (saved.setup.players == 2) {
      saved.toMatch(Random());
    } else {
      saved.toContractMatch(Random());
    }
    return saved;
  }

  final SchnapsenSetup setup;
  final int completedRounds;
  final int lastDealer;

  /// Je Spieler; zu viert haben Partner gleich viele Punkte.
  final List<int> scores;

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

  Map<String, Object?> toJson() => {
    'setup': setup.toJson(),
    'completedRounds': completedRounds,
    'lastDealer': lastDealer,
    'scores': scores,
  };
}

/// Was vor einer Partie Kingsrush gewählt wird.
class KroneSetup {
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

  final int players;
  final BotLevel level;
  final KroneRules rules;

  /// So viele Karten bekommt jeder höchstens.
  int get cardsEach => (rules.packs.length * cardsPerPack / players).ceil();

  /// Das Spiel für die Tischleitung, auf Wunsch ab dem Stand [resumeFrom].
  TableGame tableGame({SavedKrone? resumeFrom}) => KroneGame(
    settings: rules,
    createBot: level.createKrone,
    think: thinkKroneInBackground,
    resume: resumeFrom?.toMatch,
  );

  KroneSetup copyWith({int? players, BotLevel? level, KroneRules? rules}) =>
      KroneSetup(
        players: players ?? this.players,
        level: level ?? this.level,
        rules: rules ?? this.rules,
      );

  Map<String, Object?> toJson() => {
    'players': players,
    'level': level.name,
    'rules': rules.toJson(),
  };
}

/// Spielstand von Kingsrush zwischen zwei Runden. Der Mensch sitzt auf
/// Platz 0.
class SavedKrone {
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
    saved.toMatch(Random()); // prüft den Rest
    return saved;
  }

  final KroneSetup setup;
  final int completedRounds;
  final int lastDealer;
  final List<int> scores;
  final List<int> lastFinishOrder;

  KroneMatch toMatch(Random random) => KroneMatch.resume(
    rules: setup.rules,
    completedRounds: completedRounds,
    lastDealer: lastDealer,
    scores: scores,
    lastFinishOrder: lastFinishOrder,
    random: random,
  );

  Map<String, Object?> toJson() => {
    'setup': setup.toJson(),
    'completedRounds': completedRounds,
    'lastDealer': lastDealer,
    'scores': scores,
    'lastFinishOrder': lastFinishOrder,
  };
}
