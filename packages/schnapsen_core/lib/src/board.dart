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

/// Hat gemeldet, 66 Augen zu haben.
class SchnapsenClaimed extends SchnapsenEvent {
  const SchnapsenClaimed(super.player);
}

enum SchnapsenEnding {
  /// Jemand hat zu Recht 66 Augen gemeldet.
  goal,

  /// Jemand hat 66 Augen gemeldet und sich verzählt.
  claimFailed,

  /// Niemand hat sich gemeldet, der letzte Stich entscheidet.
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

  /// Wer 66 gemeldet hat. Damit ist die Runde vorbei.
  int? claimedBy;

  /// Der laufende Stich.
  final List<SchnapsenPlayed> trick = [];

  final List<int> tricks = [0, 0];

  /// Der erste Stich jedes Spielers, leer ohne Stich. Nur er bleibt
  /// einsehbar, alle weiteren liegen verdeckt.
  final List<List<Card>> firstTricks = [const [], const []];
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

  /// Ob [player] beim Anspielen 66 melden darf. Ohne Stich zählt noch nichts.
  bool canClaim(int player) =>
      trick.isEmpty && claimedBy == null && tricks[player] > 0;

  /// Augen aus Stichen und Ansagen. Ansagen zählen erst mit einem Stich.
  /// Während der Runde zählt jeder selbst mit, das Spiel zeigt sie nicht.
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
        if (tricks[p] == 0) {
          firstTricks[p] = [for (final e in trick) e.card];
        }
        trick.clear();
        tricks[p]++;
        _lastWinner = p;
      case SchnapsenDrew():
        talon--;
      case SchnapsenSwapped():
        trumpCard = schnapsenCard(trump, Rank.jack);
      case SchnapsenClaimed():
        claimedBy = p;
      case SchnapsenClosed():
        closedBy = p;
        _closerWins = _worth(1 - p);
        _closerLoses = tricks[1 - p] == 0 ? 3 : 2;
    }
  }

  /// Der Ausgang, sobald er feststeht.
  SchnapsenResult? get result {
    // Nach dem Zudrehen gelten die Punkte, die dabei festgelegt wurden.
    SchnapsenResult won(int p, int points, SchnapsenEnding ending) =>
        switch (closedBy) {
          null => SchnapsenResult(p, points, ending),
          final closer when closer == p =>
            SchnapsenResult(p, _closerWins, ending),
          _ => SchnapsenResult(p, _closerLoses, SchnapsenEnding.closeFailed),
        };
    if (claimedBy case final p?) {
      if (eyes(p) >= schnapsenGoal) {
        return won(p, _worth(1 - p), SchnapsenEnding.goal);
      }
      return SchnapsenResult(
        1 - p,
        closedBy == p
            ? _closerLoses
            : tricks[1 - p] == 0
                ? 3
                : 2,
        SchnapsenEnding.claimFailed,
      );
    }
    // Alle Karten außer dem Rest eines zugedrehten Talons sind gespielt.
    if (trick.isNotEmpty || _played + talon < 20) return null;
    final last = _lastWinner;
    final enough = eyes(last) >= schnapsenGoal;
    // Ohne 66 Augen hat der Zudreher auch mit dem letzten Stich verloren.
    if (closedBy == last && !enough) {
      return won(1 - last, 0, SchnapsenEnding.closeFailed);
    }
    return won(last, enough ? _worth(1 - last) : 1, SchnapsenEnding.lastTrick);
  }
}
