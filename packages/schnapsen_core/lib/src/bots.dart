import 'dart:math';

import 'package:card_core/card_core.dart';

import 'board.dart';
import 'match.dart';
import 'rules.dart';
import 'search.dart';

enum SchnapsenAction { play, swap, close, claim }

/// Was ein Spieler am Zug tun kann.
class SchnapsenMove {
  const SchnapsenMove(this.action, [this.card]);
  const SchnapsenMove.play(Card this.card) : action = SchnapsenAction.play;

  static const swap = SchnapsenMove(SchnapsenAction.swap);
  static const close = SchnapsenMove(SchnapsenAction.close);

  /// Meldet 66 Augen, auf Wunsch mitsamt der Ansage eines Paars.
  const SchnapsenMove.claim([this.card]) : action = SchnapsenAction.claim;

  final SchnapsenAction action;

  /// Immer bei [SchnapsenAction.play] gesetzt, bei [SchnapsenAction.claim]
  /// nur mit einem Paar.
  final Card? card;

  void applyTo(SchnapsenMatch match, int player) => switch (action) {
        SchnapsenAction.play => match.play(player, card!),
        SchnapsenAction.swap => match.swap(player),
        SchnapsenAction.close => match.close(player),
        SchnapsenAction.claim => match.claim(player, card),
      };

  @override
  String toString() => card == null ? action.name : '${action.name} $card';
}

/// Was ein Spieler am Tisch sehen darf. Die KI bekommt nie fremde Karten.
class SchnapsenView {
  SchnapsenView({
    required this.seat,
    required this.turnUp,
    required this.hand,
    required this.events,
  });

  SchnapsenView.of(SchnapsenMatch match, this.seat)
      : turnUp = match.turnUp,
        hand = match.hand(seat),
        events = match.eventsFor(seat);

  final int seat;
  final Card turnUp;
  final List<Card> hand;

  /// Alle sichtbaren Ereignisse der laufenden Runde.
  final List<SchnapsenEvent> events;

  late final SchnapsenBoard board = SchnapsenBoard.after(turnUp, events);
  late final List<Card> legal = schnapsenLegal(
    hand,
    board.trick.firstOrNull?.card,
    board.trump,
    strict: board.strict,
  );

  bool get canSwap =>
      board.canSwap && hand.contains(schnapsenCard(board.trump, Rank.jack));
  bool get canClose => board.canClose;

  /// Ob es für 66 reicht, mit [card] samt der Ansage des Paars.
  bool canProve66([Card? card]) {
    if (!board.canClaim(seat)) return false;
    final meld = card == null ? 0 : schnapsenMeld(card, hand, board.trump);
    if (card != null && meld == 0) return false;
    return board.eyes(seat) + meld >= schnapsenGoal;
  }

  /// [move], aber mit gemeldeten 66 Augen, wenn es sich damit ausgeht.
  SchnapsenMove claiming(SchnapsenMove move) {
    if (canProve66()) return const SchnapsenMove.claim();
    final card = move.card;
    return card != null && canProve66(card) ? SchnapsenMove.claim(card) : move;
  }
}

/// Gemeinsame Schnittstelle aller KI-Stufen.
abstract class SchnapsenBot {
  SchnapsenMove chooseMove(SchnapsenView view);
}

/// Stufe „Leicht“: sticht gern, zählt aber schlecht mit, vergisst oft das
/// Tauschen und das Melden und dreht nie zu.
class SchnapsenEasyBot extends SchnapsenBot {
  SchnapsenEasyBot({Random? random}) : _random = random ?? Random();

  final Random _random;

  @override
  SchnapsenMove chooseMove(SchnapsenView view) {
    final move = _choose(view);
    return _random.nextBool() ? view.claiming(move) : move;
  }

  SchnapsenMove _choose(SchnapsenView view) {
    if (view.canSwap && _random.nextBool()) return SchnapsenMove.swap;
    final legal = view.legal;
    final led = view.board.trick.firstOrNull?.card;
    if (led == null || _random.nextDouble() < 0.3) {
      return SchnapsenMove.play(legal[_random.nextInt(legal.length)]);
    }
    final trump = view.board.trump;
    int cost(Card c) => schnapsenEyes(c.rank) + (c.suit == trump ? 12 : 0);
    final sorted = [...legal]..sort((a, b) => cost(a) - cost(b));
    return SchnapsenMove.play(
      sorted.where((c) => schnapsenBeats(c, led, trump)).firstOrNull ??
          sorted.first,
    );
  }
}

/// Stufe „Mittel“: spielt nach den üblichen Faustregeln und zählt mit.
class SchnapsenMediumBot extends SchnapsenBot {
  @override
  SchnapsenMove chooseMove(SchnapsenView view) =>
      SchnapsenSearch.ruleOfThumb(view);
}

/// Stufe „Schwer“: verteilt die unbekannten Karten immer wieder zufällig und
/// spielt jeden möglichen Zug durch. Ist der Talon weg, rechnet er exakt.
class SchnapsenHardBot extends SchnapsenBot {
  SchnapsenHardBot({
    Random? random,
    this.deals = SchnapsenSearch.defaultDeals,
  }) : _random = random ?? Random();

  final Random _random;
  final int deals;

  @override
  SchnapsenMove chooseMove(SchnapsenView view) {
    final search = SchnapsenSearch(view, random: _random, deals: deals);
    while (!search.isDone) {
      search.step();
    }
    return search.best;
  }
}
