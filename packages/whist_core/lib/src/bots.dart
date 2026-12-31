import 'dart:math';

import 'package:card_core/card_core.dart';

import 'match.dart';
import 'rules.dart';
import 'trick_state.dart';

/// Was ein Spieler am Tisch sehen darf. Die KI bekommt nie fremde Karten.
class WhistView {
  WhistView({
    required this.seat,
    required this.dealer,
    required this.trumpCard,
    required this.hand,
    required this.events,
  });

  WhistView.of(WhistMatch match, this.seat)
      : dealer = match.dealer,
        trumpCard = match.trumpCard,
        hand = match.hand(seat),
        events = match.events;

  final int seat;
  final int dealer;
  final Card trumpCard;
  final List<Card> hand;

  /// Alle Ereignisse der laufenden Runde.
  final List<WhistEvent> events;

  late final List<WhistPlayed> trick = whistCurrentTrick(events);
  late final List<Card> legal = whistLegal(hand, trick.firstOrNull?.card.suit);
}

/// Gemeinsame Schnittstelle aller KI-Stufen.
typedef WhistBot = TableBot<WhistView, Card>;

/// Stufe „Leicht“: sticht, wenn es geht, achtet aber weder auf den Partner
/// noch auf schon gespielte Karten und legt oft irgendetwas.
class WhistEasyBot extends WhistBot {
  WhistEasyBot({Random? random}) : _random = random ?? Random();

  final Random _random;

  @override
  Card chooseMove(WhistView view) {
    final legal = view.legal;
    if (view.trick.isEmpty || _random.nextDouble() < 0.3) {
      return legal[_random.nextInt(legal.length)];
    }
    final trump = view.trumpCard.suit;
    final trick = [for (final p in view.trick) p.card];
    final best = trick[whistWinner(trick, trump)];
    final sorted = [...legal]..sort((a, b) {
        int cost(Card c) => whistStrength(c.rank) + (c.suit == trump ? 13 : 0);
        return cost(a) - cost(b);
      });
    return sorted.where((c) => whistBeats(c, best, trump)).firstOrNull ??
        sorted.first;
  }
}

/// Stufe „Mittel“: die üblichen Faustregeln. Hohe Karten merkt er sich, den
/// Stich des Partners lässt er stehen.
class WhistMediumBot extends WhistBot {
  @override
  Card chooseMove(WhistView view) {
    final state = _State.fromView(view)..setHand(view.seat, view.hand);
    return whistDeckByCode[state.ruleOfThumb()];
  }
}

/// Stufe „Schwer“: verteilt die unbekannten Karten immer wieder zufällig,
/// passend zu allem bisher Gesehenen, und spielt jede mögliche Karte mit den
/// Faustregeln von [WhistMediumBot] zu Ende.
class WhistHardBot extends WhistBot with SearchingBot<WhistView, Card> {
  WhistHardBot({Random? random, this.deals = WhistSearch.defaultDeals})
      : _random = random ?? Random();

  final Random _random;
  final int deals;

  @override
  WhistSearch search(WhistView view, {Random? random}) =>
      WhistSearch(view, random: random ?? _random, deals: deals);
}

/// Die schrittweise Suche hinter [WhistHardBot]. Lässt sich zwischen den
/// Schritten unterbrechen, damit die Oberfläche flüssig bleibt.
class WhistSearch implements MoveSearch<Card> {
  WhistSearch(this.view, {Random? random, this.deals = defaultDeals})
      : _random = random ?? Random(),
        _start = _State.fromView(view) {
    _start.setHand(view.seat, view.hand);
    _solid = _start.ruleOfThumb();
    for (final c in view.legal) {
      _totals[whistCode(c)] = 0;
    }
    final known = {...view.hand};
    for (final e in view.events) {
      if (e is WhistPlayed) known.add(e.card);
    }
    final played = List.filled(whistPlayers, 0);
    Suit? led;
    for (final e in view.events) {
      switch (e) {
        case WhistPlayed(:final player, :final card):
          played[player]++;
          led ??= card.suit;
          if (card.suit != led) _void[player][led.index] = true;
        case WhistTrickWon():
          led = null;
      }
    }
    for (var p = 0; p < whistPlayers; p++) {
      if (p != view.seat) _needed[p] = whistTricks - played[p];
    }
    // Die Trumpfkarte lag offen: Sie steckt beim Geber.
    if (!known.contains(view.trumpCard) && view.dealer != view.seat) {
      known.add(view.trumpCard);
      _needed[view.dealer]--;
      _start.give(view.dealer, whistCode(view.trumpCard));
    }
    for (final c in whistDeck) {
      if (!known.contains(c)) _unseen.add(whistCode(c));
    }
  }

  static const int defaultDeals = 160;

  /// Ab welchem Vorteil in Stichen die Suche von der Faustregel abweicht.
  static const double margin = 0.05;

  final WhistView view;
  final int deals;
  final Random _random;
  final _State _start;
  late final int _solid;

  /// Summe der eigenen Stiche je möglicher Karte.
  final Map<int, int> _totals = {};
  final List<int> _unseen = [];
  final List<int> _needed = List.filled(whistPlayers, 0);

  /// Wer welche Farbe nachweislich nicht mehr hat.
  final List<List<bool>> _void =
      List.generate(whistPlayers, (_) => List.filled(4, false));
  int _done = 0;

  @override
  bool get isDone => _totals.length <= 1 || _done >= deals;

  @override
  Card get best {
    var top = _solid;
    for (final MapEntry(key: code, value: total) in _totals.entries) {
      if (total > _totals[top]!) top = code;
    }
    final gain = (_totals[top]! - _totals[_solid]!) / max(1, _done);
    return whistDeckByCode[gain > margin ? top : _solid];
  }

  /// Spielt eine zufällige Kartenverteilung mit jeder Karte durch.
  @override
  void step() {
    if (isDone) return;
    final dealt = _deal();
    for (final code in _totals.keys) {
      final state = _State.copy(dealt)..play(code);
      _totals[code] = _totals[code]! + state.finish(view.seat % 2);
    }
    _done++;
  }

  _State _deal() => dealUnseen(
        start: () => _State.copy(_start),
        unseen: _unseen,
        needed: _needed,
        mayHold: (p, _) => p != view.seat,
        isVoid: _void,
        random: _random,
      );
}

/// Ein Stand für schnelle Simulationen: Zwei Paare zählen ihre Stiche.
class _State extends TrickState {
  _State.fromView(WhistView view)
      : super(trump: view.trumpCard.suit.index, toMove: view.seat) {
    for (final e in view.events) {
      switch (e) {
        case WhistPlayed(:final card):
          markGone(whistCode(card));
        case WhistTrickWon(:final player):
          countTrick(player);
      }
    }
    for (final p in view.trick) {
      addToTrick(p.player, whistCode(p.card));
    }
  }

  _State.copy(_State o) : super.copy(o) {
    tricks.setAll(0, o.tricks);
  }

  final List<int> tricks = List.filled(2, 0);

  @override
  void countTrick(int winner) => tricks[winner % 2]++;

  /// Spielt die Runde zu Ende und liefert die Stiche von Paar [team].
  int finish(int team) {
    while (tricks[0] + tricks[1] < whistTricks) {
      play(ruleOfThumb());
    }
    return tricks[team];
  }

  int ruleOfThumb() {
    if (played == 0) return drawTrumps() ?? leadSafely();
    final partnerWins = winner == (toMove + 2) % whistPlayers;
    final last = played == whistPlayers - 1;
    final mine = hand(led);
    if (mine == 0) return cannotFollow(friendWins: partnerWins, last: last);

    final low = led * 13 + lowestBit(mine);
    // Eine andere Farbe hat schon getrumpft.
    if (best ~/ 13 != led) return low;
    final higher = above(mine);
    if (higher == 0) return low;
    final cheapest = led * 13 + lowestBit(higher);
    if (last) return partnerWins ? low : cheapest;
    final top = highestBit(higher);
    if (partnerWins) {
      // Nur überbieten, wenn der Partner noch zu schlagen ist und es sich
      // lohnt.
      final gap = others(led) & ((1 << top) - 1) >> best % 13 << best % 13;
      return isMaster(led, best % 13) || gap & ~(1 << best % 13) == 0
          ? low
          : led * 13 + lowestEqual(led, top);
    }
    if (isMaster(led, top)) return led * 13 + lowestEqual(led, top);
    // Zweite Hand niedrig, dritte Hand hoch.
    return played == 1 ? low : led * 13 + lowestEqual(led, top);
  }
}
