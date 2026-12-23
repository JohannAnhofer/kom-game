import 'package:card_core/card_core.dart';

import 'contract.dart';
import 'rules.dart';

/// Ein Ereignis in einer Runde mit Ansagen.
sealed class ContractEvent {
  const ContractEvent(this.player);
  final int player;
}

/// Der Rufer hat den Trumpf bestimmt; [turned] ist die Karte, falls er
/// aufgeschlagen hat.
class ContractTrumpNamed extends ContractEvent {
  const ContractTrumpNamed(super.player, this.suit, {this.turned});
  final Suit suit;
  final Card? turned;
}

/// Eine Ansage oder, ohne [contract], „weiter“.
class ContractBid extends ContractEvent {
  const ContractBid(super.player, [this.contract]);
  final Contract? contract;
}

/// Hat den Talon genommen; [cards] sieht nur der Spieler selbst.
class ContractTalonTaken extends ContractEvent {
  const ContractTalonTaken(super.player, this.cards);
  final List<Card>? cards;
}

/// Hat zwei Karten abgelegt; [cards] sieht nur der Spieler selbst.
class ContractDiscarded extends ContractEvent {
  const ContractDiscarded(super.player, this.cards);
  final List<Card>? cards;
}

class ContractPlayed extends ContractEvent {
  const ContractPlayed(super.player, this.card, {this.meld = 0});
  final Card card;

  /// Augen der Ansage mit dieser Karte: 0, 20 oder 40.
  final int meld;
}

class ContractTrickWon extends ContractEvent {
  const ContractTrickWon(super.player);
}

/// Was in einer Runde gerade ansteht.
enum ContractStep { nameTrump, bid, discard, play, done }

/// Der Tisch für ein Spiel mit Ansagen: zu dritt mit Talon, zu viert in zwei
/// festen Paaren ohne Talon.
enum ContractSeats {
  three(players: 3, handSize: 6, talonSize: 2, quickTricks: 4),
  four(players: 4, handSize: 5, talonSize: 0, quickTricks: 3);

  const ContractSeats({
    required this.players,
    required this.handSize,
    required this.talonSize,
    required this.quickTricks,
  });

  /// Wirft [ArgumentError], wenn es das Spiel zu [players] nicht gibt.
  factory ContractSeats.of(int players) => values.firstWhere(
        (s) => s.players == players,
        orElse: () => throw ArgumentError.value(players, 'players'),
      );

  /// Karten, aus denen der Rufer den Trumpf wählt.
  static const int firstCards = 3;

  final int players;
  final int handSize;
  final int talonSize;

  /// In so vielen Stichen muss ein Schnapser gelingen.
  final int quickTricks;

  bool get pairs => this == four;

  int next(int player) => (player + 1) % players;

  /// Ob [a] und [b] gemeinsam gewinnen. Zu viert sitzen Partner einander
  /// gegenüber, zu dritt spielt jeder für sich.
  bool together(int a, int b) => pairs ? (a - b).isEven : a == b;
}

/// Wie eine Runde ausgegangen ist.
class ContractResult {
  const ContractResult({
    required this.declarerWon,
    required this.points,
    required this.lastTrick,
  });
  final bool declarerWon;

  /// Für den Alleinspieler und seinen Partner oder für jeden Gegner.
  final int points;

  /// Ohne 66 Augen durch den letzten Stich entschieden.
  final bool lastTrick;
}

/// Der offene Stand einer Runde Schnapsen mit Ansagen, auf jedem Gerät gleich
/// aus den Ereignissen berechnet.
class ContractBoard {
  ContractBoard(this.seats, {required this.caller}) : _turn = caller;

  factory ContractBoard.after(
    ContractSeats seats,
    int caller,
    Iterable<ContractEvent> events,
  ) =>
      events.fold(ContractBoard(seats, caller: caller), (b, e) => b..apply(e));

  final ContractSeats seats;

  /// Sitzt links vom Geber, bestimmt den Trumpf und spielt das normale Spiel.
  final int caller;

  ContractStep step = ContractStep.nameTrump;
  int _turn;

  /// Die Farbe des Rufers, auch wenn ein Spiel ohne Trumpf läuft.
  Suit? calledSuit;

  Contract contract = Contract.normal;
  late int declarer = caller;

  /// Letzte Äußerung jedes Spielers beim Ansagen: fehlt, solange er noch
  /// nichts gesagt hat; `null` ist „weiter“.
  final Map<int, Contract?> bids = {};
  int _passes = 0;

  final List<ContractPlayed> trick = [];

  /// Stiche je Spieler.
  late final List<int> tricks = List.filled(seats.players, 0);
  final List<int> _eyes = [0, 0];
  final List<int> _melds = [0, 0];

  ContractResult? result;

  Suit? get trump => contract.trumps ? calledSuit : null;

  /// Wer am Zug ist.
  int? get toMove => step == ContractStep.done ? null : _turn;

  /// Für wen die Stiche von [player] zählen: 0 ist der Alleinspieler, 1 sind
  /// alle, deren Stiche ihm schaden. Im normalen Spiel zu viert hilft ihm sein
  /// Partner; die Ansagen muss er selbst schaffen.
  int sideOf(int player) => player == declarer ||
          contract == Contract.normal && seats.together(player, declarer)
      ? 0
      : 1;

  /// Ob [player] mit dem Alleinspieler gewinnt und verliert.
  bool withDeclarer(int player) => seats.together(player, declarer);

  /// Der Partner des Alleinspielers setzt beim Bettler aus.
  bool sitsOut(int player) =>
      contract.goal == ContractGoal.noTrick &&
      player != declarer &&
      withDeclarer(player) &&
      (step == ContractStep.play || step == ContractStep.done);

  /// Karten in einem vollen Stich.
  int get trickSize => seats.pairs && contract.goal == ContractGoal.noTrick
      ? seats.players - 1
      : seats.players;

  int tricksOf(int side) => [
        for (var p = 0; p < seats.players; p++)
          if (sideOf(p) == side) tricks[p],
      ].fold(0, (a, b) => a + b);

  /// Augen aus Stichen und Ansagen. Ansagen zählen erst mit einem Stich.
  int eyes(int side) => tricksOf(side) == 0 ? 0 : _eyes[side] + _melds[side];

  /// Angesagte Augen, die noch auf den ersten Stich warten.
  int waitingMeld(int side) => tricksOf(side) == 0 ? _melds[side] : 0;

  bool outbids(Contract c) => c.points > contract.points;

  List<Card> get trickCards => [for (final p in trick) p.card];

  int _next(int player) {
    final p = seats.next(player);
    return sitsOut(p) ? seats.next(p) : p;
  }

  void _startPlay() {
    step = ContractStep.play;
    _turn = contract.trumps ? caller : declarer;
  }

  void apply(ContractEvent event) {
    final p = event.player;
    switch (event) {
      case ContractTrumpNamed(:final suit):
        calledSuit = suit;
        step = ContractStep.bid;
      case ContractBid(contract: final c):
        bids[p] = c;
        _turn = _next(p);
        if (c != null) {
          contract = c;
          declarer = p;
          _passes = 0;
        } else {
          _passes++;
        }
        // Alle anderen haben auf die letzte Ansage gepasst, oder niemand hat
        // etwas angesagt.
        final others = seats.players - 1;
        if (_passes < (contract == Contract.normal ? others + 1 : others)) {
          break;
        }
        if (seats.talonSize > 0) {
          step = ContractStep.discard;
          _turn = declarer;
        } else if (contract.wholeSuit) {
          // Mit allen Karten einer Farbe gehen sicher alle Stiche ein.
          step = ContractStep.done;
          result = ContractResult(
            declarerWon: true,
            points: contract.points,
            lastTrick: false,
          );
        } else {
          _startPlay();
        }
      case ContractTalonTaken():
        break;
      case ContractDiscarded():
        _startPlay();
      case ContractPlayed(:final meld):
        trick.add(event);
        _melds[sideOf(p)] += meld;
        _turn = _next(p);
      case ContractTrickWon():
        for (final e in trick) {
          _eyes[sideOf(p)] += schnapsenEyes(e.card.rank);
        }
        trick.clear();
        tricks[p]++;
        _turn = p;
    }
    if (event is ContractPlayed || event is ContractTrickWon) {
      result = _decide(event);
      if (result != null) step = ContractStep.done;
    }
  }

  ContractResult? _decide(ContractEvent last) {
    final done = tricksOf(0) + tricksOf(1);
    final lost = tricksOf(1) > 0;
    ContractResult end(bool won) => ContractResult(
          declarerWon: won,
          points: contract.points,
          lastTrick: false,
        );
    switch (contract.goal) {
      case ContractGoal.normal:
        for (final side in [0, 1]) {
          if (eyes(side) < schnapsenGoal) continue;
          final other = 1 - side;
          return ContractResult(
            declarerWon: side == 0,
            points: tricksOf(other) == 0
                ? 3
                : eyes(other) < 33
                    ? 2
                    : 1,
            lastTrick: false,
          );
        }
        if (done < seats.handSize) return null;
        return ContractResult(
          declarerWon: sideOf(last.player) == 0,
          points: 1,
          lastTrick: true,
        );
      case ContractGoal.noTrick:
        if (tricksOf(0) > 0) return end(false);
        return done == seats.handSize ? end(true) : null;
      case ContractGoal.quick:
        if (lost) return end(false);
        if (eyes(0) >= schnapsenGoal) return end(true);
        return done == seats.quickTricks ? end(false) : null;
      case ContractGoal.allTricks:
        if (lost) return end(false);
        return done == seats.handSize ? end(true) : null;
    }
  }
}
