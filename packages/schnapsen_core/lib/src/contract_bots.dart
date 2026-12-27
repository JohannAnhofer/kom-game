import 'dart:math';

import 'package:card_core/card_core.dart';

import 'contract.dart';
import 'contract_board.dart';
import 'contract_match.dart';
import 'contract_search.dart';
import 'rules.dart';

enum ContractAction { trump, bid, discard, kontra, play, claim, layDown }

/// Was ein Spieler am Zug tun kann.
class ContractMove {
  /// Bestimmt die Farbe von [card] zum Trumpf; ohne Karte wird aufgeschlagen.
  ContractMove.trump([Card? card])
      : action = ContractAction.trump,
        cards = [if (card != null) card],
        call = null,
        said = false;

  /// Sagt [call] an oder erhöht nach dem Talon darauf; ohne „weiter“.
  const ContractMove.bid([this.call])
      : action = ContractAction.bid,
        cards = const [],
        said = false;

  /// Spritzt oder spritzt zurück; ohne [said] „weiter“.
  const ContractMove.kontra({required this.said})
      : action = ContractAction.kontra,
        cards = const [],
        call = null;

  /// Meldet 66 Augen, auf Wunsch mitsamt der Ansage eines Paars.
  ContractMove.claim([Card? card])
      : action = ContractAction.claim,
        cards = [if (card != null) card],
        call = null,
        said = false;

  /// Ruft „Aufgelegt“.
  const ContractMove.layDown()
      : action = ContractAction.layDown,
        cards = const [],
        call = null,
        said = false;

  const ContractMove.discard(this.cards)
      : action = ContractAction.discard,
        call = null,
        said = false;

  ContractMove.play(Card card)
      : action = ContractAction.play,
        cards = [card],
        call = null,
        said = false;

  final ContractAction action;
  final List<Card> cards;
  final ContractCall? call;
  final bool said;

  void applyTo(ContractMatch match, int player) {
    switch (action) {
      case ContractAction.trump:
        match.nameTrump(player, cards.firstOrNull);
      case ContractAction.bid:
        match.bid(player, call);
      case ContractAction.discard:
        match.discard(player, cards);
      case ContractAction.kontra:
        match.kontra(player, said: said);
      case ContractAction.play:
        match.play(player, cards.single);
      case ContractAction.claim:
        match.claim(player, cards.firstOrNull);
      case ContractAction.layDown:
        match.layDown(player);
    }
  }

  @override
  String toString() => '${action.name} ${call ?? (said ? 'ja' : cards)}';
}

/// Was ein Spieler am Tisch sehen darf. Die KI bekommt nie fremde Karten.
class ContractView {
  ContractView({
    required this.seats,
    required this.seat,
    required this.caller,
    required this.dealt,
    required this.events,
  });

  ContractView.of(ContractMatch match, this.seat)
      : seats = match.seats,
        caller = match.board.caller,
        dealt = match.dealt(seat),
        events = match.eventsFor(seat);

  final ContractSeats seats;
  final int seat;
  final int caller;

  /// Die an diesen Platz ausgeteilten Karten ohne Talon.
  final List<Card> dealt;

  /// Alle sichtbaren Ereignisse der laufenden Runde.
  final List<ContractEvent> events;

  late final ContractBoard board = ContractBoard.after(seats, caller, events);

  /// Die Hand nach allen Ereignissen.
  late final List<Card> hand = events.fold(
    [...dealt],
    (hand, e) => contractHandAfter(hand, e, seat),
  );

  /// Ob es für 66 reicht, mit [card] samt der Ansage des Paars.
  bool canProve66([Card? card]) {
    if (!board.canClaim(seat)) return false;
    final meld = card == null ? 0 : contractMeld(board, card, hand);
    if (card != null && meld == 0) return false;
    return board.eyes(board.sideOf(seat)) + meld >= schnapsenGoal;
  }

  /// [move], aber mit gemeldeten 66 Augen, wenn es sich damit ausgeht.
  ContractMove claiming(ContractMove move) {
    if (canProve66()) return ContractMove.claim();
    return move.action == ContractAction.play && canProve66(move.cards.single)
        ? ContractMove.claim(move.cards.single)
        : move;
  }

  /// Ob beim Anspielen sicher ist, dass alle übrigen Stiche gelingen, egal wie
  /// die unbekannten Karten verteilt sind. Schnapser rechnet das nicht durch.
  bool get isSafe {
    if (!board.canLayDown(seat) ||
        board.trick.isNotEmpty ||
        board.contract.goal != ContractGoal.allTricks) {
      return false;
    }
    final gone = {
      ...dealt,
      for (final e in events)
        ...switch (e) {
          ContractTalonTaken(:final cards?) => cards,
          ContractPlayed(:final card) => [card],
          _ => const <Card>[],
        },
    };
    int strength(Card c) => board.contract.strength(c.rank);
    for (final suit in {
      for (final c in hand) c.suit,
      if (board.trump case final trump?) trump,
    }) {
      final own = [
        for (final c in hand)
          if (c.suit == suit) strength(c),
      ]..sort((a, b) => b - a);
      final others = [
        for (final c in schnapsenDeck)
          if (c.suit == suit && !gone.contains(c)) strength(c),
      ];
      // Von oben gespielt, fällt mit jeder Karte mindestens eine fremde. Bis
      // keine mehr da ist, muss jede eigene höher sein als alle fremden.
      for (final (i, s) in own.indexed) {
        if (i < others.length && others.any((o) => o > s)) return false;
      }
      // Bleibt ein fremder Trumpf übrig, sticht er eine andere Farbe.
      if (suit == board.trump &&
          own.length < others.length &&
          own.length < hand.length) {
        return false;
      }
    }
    return true;
  }

  late final List<Card> legal =
      board.contract.legal(hand, board.trickCards, board.trump);
}

/// Die Hand von [seat] nach [event].
List<Card> contractHandAfter(List<Card> hand, ContractEvent event, int seat) {
  if (event.player != seat) return hand;
  return switch (event) {
    ContractTalonTaken(:final cards) => [...hand, ...cards!],
    ContractDiscarded(:final cards) => [
        for (final c in hand)
          if (!cards!.contains(c)) c,
      ],
    ContractPlayed(:final card) => [
        for (final c in hand)
          if (c != card) c,
      ],
    ContractTrumpNamed() ||
    ContractBid() ||
    ContractDoubled() ||
    ContractClaimed() ||
    ContractLaidDown() ||
    ContractTrickWon() =>
      hand,
  };
}

/// Eine KI für das Spiel mit Ansagen. Die Stufen unterscheiden sich darin,
/// wie viele Kartenverteilungen sie durchspielen und wie genau sie ausspielen.
class ContractBot {
  ContractBot.easy({Random? random})
      : this._(random,
            bidDeals: 24,
            playDeals: 0,
            sloppy: 0.3,
            caution: 1.2,
            kontraFrom: 0.8);

  ContractBot.medium({Random? random})
      : this._(random,
            bidDeals: 80,
            playDeals: 0,
            sloppy: 0,
            caution: 0.5,
            kontraFrom: 0.4);

  ContractBot.hard({Random? random})
      : this._(random,
            bidDeals: 300,
            playDeals: 200,
            sloppy: 0,
            caution: 0.2,
            kontraFrom: 0.3);

  ContractBot._(
    Random? random, {
    required this.bidDeals,
    required this.playDeals,
    required this.sloppy,
    required this.caution,
    required this.kontraFrom,
  }) : _random = random ?? Random();

  final Random _random;

  /// Verteilungen beim Ansagen und Ablegen.
  final int bidDeals;

  /// Verteilungen je Karte; 0 heißt, nur nach Faustregeln.
  final int playDeals;

  /// Wie oft irgendeine erlaubte Karte fällt.
  final double sloppy;

  /// So viele Punkte muss eine Ansage im Schnitt mehr versprechen als das,
  /// was ohne sie zu erwarten ist.
  final double caution;

  /// Ab diesem Vorteil, gemessen am Wert des Spiels, wird gespritzt.
  final double kontraFrom;

  /// Rechnet in Schritten, siehe [ContractSearch].
  ContractSearch search(ContractView view, {Random? random}) =>
      ContractSearch(view, this, random ?? _random);

  ContractMove chooseMove(ContractView view) {
    final s = search(view);
    while (!s.isDone) {
      s.step();
    }
    return s.best;
  }
}
