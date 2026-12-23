import 'package:card_core/card_core.dart';

import 'rules.dart';

/// Ein Ereignis im Verlauf einer Runde.
sealed class SchnapsenEvent {
  const SchnapsenEvent(this.player);
  final int player;
}

class SchnapsenPlayed extends SchnapsenEvent {
  const SchnapsenPlayed(super.player, this.card, {this.meld = 0});
  final Card card;

  /// Augen der Ansage mit dieser Karte: 0, 20 oder 40.
  final int meld;
}

class SchnapsenTrickWon extends SchnapsenEvent {
  const SchnapsenTrickWon(super.player);
}

class SchnapsenDrew extends SchnapsenEvent {
  const SchnapsenDrew(super.player, this.card);

  /// `null`, wenn der Betrachter die Karte nicht sehen darf.
  final Card? card;
}

/// Hat den Trumpfbuben gegen die offene Trumpfkarte getauscht.
class SchnapsenSwapped extends SchnapsenEvent {
  const SchnapsenSwapped(super.player);
}

/// Hat den Talon zugedreht.
class SchnapsenClosed extends SchnapsenEvent {
  const SchnapsenClosed(super.player);
}

enum SchnapsenEnding {
  /// Jemand hat 66 Augen erreicht.
  goal,

  /// Niemand hatte 66 Augen, der letzte Stich entscheidet.
  lastTrick,

  /// Wer zugedreht hat, hat es nicht geschafft.
  closeFailed,
}

/// Wie eine Runde ausgegangen ist.
class SchnapsenResult {
  const SchnapsenResult(this.winner, this.points, this.ending);
  final int winner;
  final int points;
  final SchnapsenEnding ending;
}

/// Der offene Stand einer Runde: alles, was beide Spieler sehen. Entsteht
/// aus den Ereignissen, auf jedem Gerät gleich.
class SchnapsenBoard {
  SchnapsenBoard(Card turnUp) : trumpCard = turnUp;

  /// Der Stand nach [events].
  factory SchnapsenBoard.after(Card turnUp, Iterable<SchnapsenEvent> events) =>
      events.fold(SchnapsenBoard(turnUp), (board, e) => board..apply(e));

  /// Die offene Karte unter dem Talon, nach dem Tausch der Bube.
  Card trumpCard;
  Suit get trump => trumpCard.suit;

  /// Karten im Talon samt der offenen Trumpfkarte.
  int talon = 20 - schnapsenPlayers * schnapsenHand;

  int? closedBy;

  /// Der laufende Stich.
  final List<SchnapsenPlayed> trick = [];

  final List<int> tricks = [0, 0];
  final List<int> _eyes = [0, 0];
  final List<int> _melds = [0, 0];
  int _played = 0;
  int _lastWinner = 0;

  /// Was ein Sieg des Zudrehers wert ist, festgelegt beim Zudrehen.
  int _closerWins = 0;
  int _closerLoses = 0;

  /// Farb- und Stichzwang.
  bool get strict => closedBy != null || talon == 0;

  bool get canSwap => trick.isEmpty && closedBy == null && talon >= 2;

  /// Mit nur einer verdeckten Karte lohnt sich Zudrehen nicht mehr und ist
  /// nicht erlaubt.
  bool get canClose => trick.isEmpty && closedBy == null && talon >= 4;

  /// Augen aus Stichen und Ansagen. Ansagen zählen erst mit einem Stich.
  int eyes(int player) =>
      tricks[player] == 0 ? 0 : _eyes[player] + _melds[player];

  /// Angesagte Augen, die noch auf den ersten Stich warten.
  int waitingMeld(int player) => tricks[player] == 0 ? _melds[player] : 0;

  /// Punkte für einen Sieg gegen [loser] ohne Zudrehen.
  int _worth(int loser) => tricks[loser] == 0
      ? 3
      : eyes(loser) < 33
          ? 2
          : 1;

  void apply(SchnapsenEvent event) {
    final p = event.player;
    switch (event) {
      case SchnapsenPlayed(:final meld):
        trick.add(event);
        _melds[p] += meld;
        _played++;
      case SchnapsenTrickWon():
        for (final e in trick) {
          _eyes[p] += schnapsenEyes(e.card.rank);
        }
        trick.clear();
        tricks[p]++;
        _lastWinner = p;
      case SchnapsenDrew():
        talon--;
      case SchnapsenSwapped():
        trumpCard = schnapsenCard(trump, Rank.jack);
      case SchnapsenClosed():
        closedBy = p;
        _closerWins = _worth(1 - p);
        _closerLoses = tricks[1 - p] == 0 ? 3 : 2;
    }
  }

  /// Der Ausgang, sobald er feststeht.
  SchnapsenResult? get result {
    SchnapsenResult won(int p, SchnapsenEnding ending) => switch (closedBy) {
          null => SchnapsenResult(
              p,
              ending == SchnapsenEnding.lastTrick ? 1 : _worth(1 - p),
              ending,
            ),
          final closer when closer == p =>
            SchnapsenResult(p, _closerWins, ending),
          _ => SchnapsenResult(p, _closerLoses, SchnapsenEnding.closeFailed),
        };
    for (var p = 0; p < schnapsenPlayers; p++) {
      if (eyes(p) >= schnapsenGoal) return won(p, SchnapsenEnding.goal);
    }
    // Alle Karten außer dem Rest eines zugedrehten Talons sind gespielt.
    if (trick.isNotEmpty || _played + talon < 20) return null;
    return switch (closedBy) {
      null => won(_lastWinner, SchnapsenEnding.lastTrick),
      final closer => won(1 - closer, SchnapsenEnding.closeFailed),
    };
  }
}
