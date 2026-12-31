import 'dart:math';

import 'protocol.dart';

/// Wo eine Partie gerade steht.
enum MatchPhase {
  /// Vor der Runde werden noch Karten getauscht. Kommt nur bei Präsident vor.
  exchange,
  playing,
  roundOver,
  matchOver,
}

/// Eine Partie über mehrere Runden. Kennt alle Karten.
abstract interface class CardMatch {
  MatchPhase get phase;

  /// Die laufende Runde, ab 1.
  int get roundNumber;

  /// Alle Ereignisse der laufenden Runde von Anfang an.
  List<Object> get events;

  /// Wer am Zug ist; `null`, wenn gerade niemand etwas spielen kann.
  int? get toMove;

  void startNextRound();
}

/// Was ein Spieler von einer [CardMatch] sehen darf.
///
/// Die Plätze sind so gedreht, dass der Empfänger immer Platz 0 ist. Fremde
/// Karten sind nie enthalten. Jeder Stand ist vollständig, daher genügt nach
/// einem Verbindungsabbruch der neueste.
abstract interface class MatchSnapshot {
  List<SeatInfo> get seats;
  MatchPhase get phase;
  int get roundNumber;
  List<Object> get events;
  int? get toMove;

  Map<String, Object?> toJson();
}

/// Spieler mit dem höchsten Punktestand (bei Gleichstand mehrere).
List<int> leadersByScore(List<int> scores) {
  final best = scores.reduce(max);
  return [
    for (var p = 0; p < scores.length; p++)
      if (scores[p] == best) p
  ];
}
