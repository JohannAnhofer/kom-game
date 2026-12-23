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

/// Wie eine Runde ausgegangen ist.
class ContractResult {
  const ContractResult({
    required this.declarerWon,
    required this.points,
    required this.lastTrick,
  });
  final bool declarerWon;

  /// Für den Alleinspieler oder für jeden seiner Gegner.
  final int points;

  /// Ohne 66 Augen durch den letzten Stich entschieden.
  final bool lastTrick;
}

/// Der offene Stand einer Runde Schnapsen zu dritt, auf jedem Gerät gleich
/// aus den Ereignissen berechnet.
class ContractBoard {
  ContractBoard({required this.caller}) : _turn = caller;

  factory ContractBoard.after(int caller, Iterable<ContractEvent> events) =>
      events.fold(ContractBoard(caller: caller), (b, e) => b..apply(e));

  static const int players = 3;
  static const int handSize = 6;
  static const int talonSize = 2;

  /// Karten, aus denen der Rufer den Trumpf wählt.
  static const int firstCards = 3;

  /// In so vielen Stichen muss ein Schnapser gelingen.
  static const int quickTricks = 4;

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
  final List<int> tricks = List.filled(players, 0);
  final List<int> _eyes = [0, 0];
  final List<int> _melds = [0, 0];

  ContractResult? result;

  Suit? get trump => contract.trumps ? calledSuit : null;

  /// Wer am Zug ist.
  int? get toMove => step == ContractStep.done ? null : _turn;

  /// 0 ist der Alleinspieler, 1 sind seine Gegner.
  int sideOf(int player) => player == declarer ? 0 : 1;

  int tricksOf(int side) => [
        for (var p = 0; p < players; p++)
          if (sideOf(p) == side) tricks[p],
      ].fold(0, (a, b) => a + b);

  /// Augen aus Stichen und Ansagen. Ansagen zählen erst mit einem Stich.
  int eyes(int side) => tricksOf(side) == 0 ? 0 : _eyes[side] + _melds[side];

  /// Angesagte Augen, die noch auf den ersten Stich warten.
  int waitingMeld(int side) => tricksOf(side) == 0 ? _melds[side] : 0;

  bool outbids(Contract c) => c.points > contract.points;

  List<Card> get trickCards => [for (final p in trick) p.card];

  static int next(int player) => (player + 1) % players;

  void apply(ContractEvent event) {
    final p = event.player;
    switch (event) {
      case ContractTrumpNamed(:final suit):
        calledSuit = suit;
        step = ContractStep.bid;
      case ContractBid(contract: final c):
        bids[p] = c;
        _turn = next(p);
        if (c != null) {
          contract = c;
          declarer = p;
          _passes = 0;
        } else {
          _passes++;
        }
        // Alle anderen haben auf die letzte Ansage gepasst, oder niemand hat
        // etwas angesagt.
        final enough = contract == Contract.normal ? players : players - 1;
        if (_passes == enough) {
          step = ContractStep.discard;
          _turn = declarer;
        }
      case ContractTalonTaken():
        break;
      case ContractDiscarded():
        step = ContractStep.play;
        _turn = contract.trumps ? caller : declarer;
      case ContractPlayed(:final meld):
        trick.add(event);
        _melds[sideOf(p)] += meld;
        _turn = next(p);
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
        if (done < handSize) return null;
        return ContractResult(
          declarerWon: sideOf(last.player) == 0,
          points: 1,
          lastTrick: true,
        );
      case ContractGoal.noTrick:
        if (tricksOf(0) > 0) return end(false);
        return done == handSize ? end(true) : null;
      case ContractGoal.quick:
        if (lost) return end(false);
        if (eyes(0) >= schnapsenGoal) return end(true);
        return done == quickTricks ? end(false) : null;
      case ContractGoal.allTricks:
        if (lost) return end(false);
        return done == handSize ? end(true) : null;
    }
  }
}
