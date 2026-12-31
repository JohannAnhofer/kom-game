import 'dart:math';

import 'package:card_core/card_core.dart';

import 'game_kind.dart';

/// Stärke der KI-Gegner.
enum BotLevel {
  easy('Leicht', 'Easy'),
  medium('Mittel', 'Medium'),
  hard('Schwer', 'Hard');

  const BotLevel(this._german, this._english);
  final String _german;
  final String _english;
  String get label => tr(_german, _english);

  /// Was ein Spiel für diese Stufe vorsieht.
  T pick<T>(T easy, T medium, T hard) => switch (this) {
    BotLevel.easy => easy,
    BotLevel.medium => medium,
    BotLevel.hard => hard,
  };
}

/// Was vor einer Partie gewählt wird.
abstract class GameSetup {
  const GameSetup();

  GameKind get kind;

  /// Plätze am Tisch.
  int get players;
  BotLevel get level;

  /// Das Spiel mit seiner Spielart, in einer Zeile.
  String get title;

  /// Das Spiel für die Tischleitung, auf Wunsch ab dem Stand [resumeFrom].
  TableGame tableGame({covariant SavedGame? resumeFrom});

  /// Der Spielstand nach der Runde in [table]; `null`, wenn die Partie vorbei
  /// ist.
  SavedGame? savedAfter(covariant MatchSnapshot table);

  Map<String, Object?> toJson();
}

/// Spielstand zwischen zwei Runden. Der Mensch sitzt auf Platz 0.
abstract class SavedGame {
  const SavedGame();

  GameSetup get setup;

  /// Wo es weitergeht, in wenigen Worten.
  String get progress;

  /// Wirft, wenn es mit diesen Werten nicht weitergehen kann.
  void check() =>
      setup.tableGame(resumeFrom: this).begin(setup.players, Random());

  Map<String, Object?> toJson();
}
