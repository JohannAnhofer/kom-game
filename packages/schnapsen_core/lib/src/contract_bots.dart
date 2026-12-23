import 'dart:math';

import 'package:card_core/card_core.dart';

import 'contract.dart';
import 'contract_board.dart';
import 'contract_match.dart';
import 'contract_search.dart';

enum ContractAction { trump, bid, discard, play }

/// Was ein Spieler am Zug tun kann.
class ContractMove {
  /// Bestimmt die Farbe von [card] zum Trumpf; ohne Karte wird aufgeschlagen.
  ContractMove.trump([Card? card])
      : action = ContractAction.trump,
        cards = [if (card != null) card],
        contract = null;

  /// Sagt [contract] an; ohne ihn „weiter“.
  const ContractMove.bid([this.contract])
      : action = ContractAction.bid,
        cards = const [];

  const ContractMove.discard(this.cards)
      : action = ContractAction.discard,
        contract = null;

  ContractMove.play(Card card)
      : action = ContractAction.play,
        cards = [card],
        contract = null;

  final ContractAction action;
  final List<Card> cards;
  final Contract? contract;

  void applyTo(ContractMatch match, int player) {
    switch (action) {
      case ContractAction.trump:
        match.nameTrump(player, cards.firstOrNull);
      case ContractAction.bid:
        match.bid(player, contract);
      case ContractAction.discard:
        match.discard(player, cards);
      case ContractAction.play:
        match.play(player, cards.single);
    }
  }

  @override
  String toString() => '${action.name} ${contract?.label ?? cards}';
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
    ContractTrumpNamed() || ContractBid() || ContractTrickWon() => hand,
  };
}

/// Eine KI für das Spiel mit Ansagen. Die Stufen unterscheiden sich darin,
/// wie viele Kartenverteilungen sie durchspielen und wie genau sie ausspielen.
class ContractBot {
  ContractBot.easy({Random? random})
      : this._(random, bidDeals: 24, playDeals: 0, sloppy: 0.3, caution: 1.2);

  ContractBot.medium({Random? random})
      : this._(random, bidDeals: 80, playDeals: 0, sloppy: 0, caution: 0.5);

  ContractBot.hard({Random? random})
      : this._(random, bidDeals: 300, playDeals: 200, sloppy: 0, caution: 0.2);

  ContractBot._(
    Random? random, {
    required this.bidDeals,
    required this.playDeals,
    required this.sloppy,
    required this.caution,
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
