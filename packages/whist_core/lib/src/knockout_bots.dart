import 'dart:math';

import 'package:card_core/card_core.dart';

import 'bits.dart';
import 'bots.dart' show whistCode, whistDeckByCode;
import 'knockout.dart';
import 'rules.dart';

/// Ein Zug: eine Karte spielen, die Gnadenkarte aufheben oder den Trumpf
/// bestimmen.
sealed class KnockoutMove {
  const KnockoutMove();
  void applyTo(KnockoutMatch match, int seat);
}

class KnockoutPlay extends KnockoutMove {
  const KnockoutPlay(this.card);
  final Card card;

  @override
  void applyTo(KnockoutMatch match, int seat) => match.play(seat, card);
}

class KnockoutHold extends KnockoutMove {
  const KnockoutHold();

  @override
  void applyTo(KnockoutMatch match, int seat) => match.hold(seat);
}

class KnockoutTrump extends KnockoutMove {
  const KnockoutTrump(this.suit);
  final Suit suit;

  @override
  void applyTo(KnockoutMatch match, int seat) => match.nameTrump(seat, suit);
}

/// Was ein Spieler am Tisch sehen darf. Die KI bekommt nie fremde Karten.
class KnockoutView {
  KnockoutView({
    required this.seat,
    required this.start,
    required this.hand,
    required this.events,
  });

  KnockoutView.of(KnockoutMatch match, this.seat)
      : start = match.start,
        hand = match.hand(seat),
        events = match.events;

  final int seat;
  final KnockoutStart start;
  final List<Card> hand;

  /// Alle Ereignisse der laufenden Runde.
  final List<KnockoutEvent> events;

  late final KnockoutBoard board = KnockoutBoard.after(start, events);
  late final List<Card> legal = whistLegal(hand, board.led);
}

/// Gemeinsame Schnittstelle aller KI-Stufen.
typedef KnockoutBot = TableBot<KnockoutView, KnockoutMove>;

/// Stufe „Leicht“: sticht, wenn es geht, und legt oft irgendetwas.
class KnockoutEasyBot extends KnockoutBot {
  KnockoutEasyBot({Random? random}) : _random = random ?? Random();

  final Random _random;

  @override
  KnockoutMove chooseMove(KnockoutView view) {
    final board = view.board;
    final trump = board.trump;
    if (trump == null) {
      return KnockoutTrump(view.hand[_random.nextInt(view.hand.length)].suit);
    }
    if (board.mayHold(view.seat) && _random.nextBool()) {
      return const KnockoutHold();
    }
    final legal = view.legal;
    final winning = board.winning;
    if (winning == null || _random.nextDouble() < 0.3) {
      return KnockoutPlay(legal[_random.nextInt(legal.length)]);
    }
    int cost(Card c) => whistStrength(c.rank) + (c.suit == trump ? 13 : 0);
    final sorted = [...legal]..sort((a, b) => cost(a) - cost(b));
    return KnockoutPlay(
      sorted.where((c) => whistBeats(c, winning.card, trump)).firstOrNull ??
          sorted.first,
    );
  }
}

/// Stufe „Mittel“: Faustregeln.
class KnockoutMediumBot extends KnockoutBot {
  @override
  KnockoutMove chooseMove(KnockoutView view) =>
      _toMove(_ruleOfThumb(_State.fromView(view), view));
}

/// Stufe „Schwer“: verteilt die unbekannten Karten immer wieder zufällig und
/// spielt jeden möglichen Zug mit Faustregeln zu Ende.
class KnockoutHardBot extends KnockoutBot
    with SearchingBot<KnockoutView, KnockoutMove> {
  KnockoutHardBot({Random? random, this.deals = KnockoutSearch.defaultDeals})
      : _random = random ?? Random();

  final Random _random;
  final int deals;

  @override
  KnockoutSearch search(KnockoutView view, {Random? random}) =>
      KnockoutSearch(view, random: random ?? _random, deals: deals);
}

// Züge als Zahl: Karten wie bei [whistCode], dahinter Aufheben und Trümpfe.
const _hold = 52;
const _firstTrump = 53;

KnockoutMove _toMove(int code) => code < _hold
    ? KnockoutPlay(whistDeckByCode[code])
    : code == _hold
        ? const KnockoutHold()
        : KnockoutTrump(Suit.values[code - _firstTrump]);

int _ruleOfThumb(_State state, KnockoutView view) =>
    view.board.trump == null ? _bestTrump(view.hand) : state.ruleOfThumb();

/// Lange Farben mit hohen Karten eignen sich als Trumpf.
int _bestTrump(List<Card> hand) {
  final worth = List.filled(4, 0);
  for (final c in hand) {
    worth[c.suit.index] += 10 + whistStrength(c.rank);
  }
  return _firstTrump + worth.indexOf(worth.reduce(max));
}

/// Die schrittweise Suche hinter [KnockoutHardBot]. Lässt sich zwischen den
/// Schritten unterbrechen, damit die Oberfläche flüssig bleibt.
class KnockoutSearch implements MoveSearch<KnockoutMove> {
  KnockoutSearch(this.view, {Random? random, this.deals = defaultDeals})
      : _random = random ?? Random(),
        _start = _State.fromView(view) {
    final board = view.board;
    final me = view.seat;
    _solid = _ruleOfThumb(_start, view);
    if (board.trump == null) {
      for (var s = 0; s < 4; s++) {
        _totals[_firstTrump + s] = 0;
      }
    } else {
      for (final c in view.legal) {
        _totals[whistCode(c)] = 0;
      }
      if (board.mayHold(me)) _totals[_hold] = 0;
    }
    final known = {...view.hand, if (view.start.turnUp case final c?) c};
    Suit? led;
    for (final e in view.events) {
      switch (e) {
        case KnockoutPlayed(:final player, :final card):
          known.add(card);
          led ??= card.suit;
          if (card.suit != led) _void[player][led.index] = true;
        case KnockoutTrickWon():
          led = null;
        case KnockoutTrumpNamed() || KnockoutHeld():
          break;
      }
    }
    for (final c in whistDeck) {
      if (!known.contains(c)) _unseen.add(whistCode(c));
    }
    _needed = List.of(board.cardsLeft)..[me] = 0;
  }

  static const int defaultDeals = 1000;

  /// Ab welchem Vorteil die Suche von der Faustregel abweicht.
  static const double margin = 0.06;

  final KnockoutView view;
  final int deals;
  final Random _random;
  final _State _start;
  late final int _solid;

  /// Summe der Bewertungen je möglichem Zug.
  final Map<int, double> _totals = {};
  final List<int> _unseen = [];
  late final List<int> _needed;

  /// Wer welche Farbe nachweislich nicht mehr hat.
  late final List<List<bool>> _void =
      List.generate(view.start.players, (_) => List.filled(4, false));
  int _done = 0;

  @override
  bool get isDone => _totals.length <= 1 || _done >= deals;

  @override
  KnockoutMove get best {
    var top = _solid;
    for (final MapEntry(key: code, value: total) in _totals.entries) {
      if (total > _totals[top]!) top = code;
    }
    final gain = (_totals[top]! - _totals[_solid]!) / max(1, _done);
    return _toMove(gain > margin ? top : _solid);
  }

  /// Spielt eine zufällige Verteilung mit jedem Zug durch.
  @override
  void step() {
    if (isDone) return;
    final dealt = _deal();
    for (final code in _totals.keys) {
      final state = _State.copy(dealt)..act(code);
      _totals[code] = _totals[code]! + _value(state..finish());
    }
    _done++;
  }

  /// Überleben ist das Wichtigste, danach die meisten Stiche, denn damit
  /// bestimmt man den nächsten Trumpf.
  double _value(_State end) {
    final me = view.seat;
    final own = end.tricks[me];
    final start = view.start;
    if (own == 0) return start.graceUsed || start.isLast ? -6 : -3;
    var equal = 0;
    var gone = 0;
    for (var p = 0; p < start.players; p++) {
      if (p == me || !start.isIn(p)) continue;
      if (end.tricks[p] > own) equal = 99;
      if (end.tricks[p] == own) equal++;
      if (end.tricks[p] == 0) gone++;
    }
    return 0.2 * own +
        (equal > 10 ? 0 : 0.8 / (equal + 1)) +
        (start.graceUsed ? 0.3 : 0.1) * gone;
  }

  _State _deal() {
    for (var attempt = 0; attempt < 30; attempt++) {
      final state = _tryDeal(respectVoids: true);
      if (state != null) return state;
    }
    return _tryDeal(respectVoids: false)!;
  }

  _State? _tryDeal({required bool respectVoids}) {
    final state = _State.copy(_start);
    _unseen.shuffle(_random);
    final given = List.filled(_unseen.length, false);
    for (final (p, count) in _needed.indexed) {
      var needed = count;
      for (var i = 0; i < _unseen.length && needed > 0; i++) {
        final code = _unseen[i];
        if (given[i] || (respectVoids && _void[p][code ~/ 13])) continue;
        given[i] = true;
        state.give(p, code);
        needed--;
      }
      if (needed > 0) return null;
    }
    return state;
  }
}

/// Kompakter Spielstand für schnelle Simulationen: je Spieler und Farbe eine
/// Bitmaske der Stärken.
class _State {
  _State.fromView(KnockoutView view)
      : players = view.start.players,
        handSize = view.start.handSize,
        trump = view.board.trump?.index ?? -1,
        toMove = view.board.toMove ?? view.seat,
        grace = [
          for (var p = 0; p < view.start.players; p++) view.start.hasGrace(p),
        ],
        hands = List.filled(view.start.players * 4, 0),
        left = List.of(view.board.cardsLeft),
        tricks = List.of(view.board.tricks),
        gone = List.filled(4, 0) {
    if (view.start.turnUp case final c?) _markGone(whistCode(c));
    for (final c in view.hand) {
      give(view.seat, whistCode(c));
    }
    // Wer im laufenden Stich schon dran war.
    for (final e in view.events) {
      switch (e) {
        case KnockoutPlayed(:final player, :final card):
          _markGone(whistCode(card));
          _acted |= 1 << player;
        case KnockoutHeld(:final player):
          _acted |= 1 << player;
        case KnockoutTrickWon():
          _acted = 0;
          done++;
        case KnockoutTrumpNamed():
          break;
      }
    }
    for (final p in view.board.trick) {
      _addToTrick(p.player, whistCode(p.card));
    }
    _firstLeader = view.start.after(view.start.dealer);
  }

  _State.copy(_State o)
      : players = o.players,
        handSize = o.handSize,
        trump = o.trump,
        toMove = o.toMove,
        grace = o.grace,
        hands = List.of(o.hands),
        left = List.of(o.left),
        tricks = List.of(o.tricks),
        gone = List.of(o.gone),
        led = o.led,
        best = o.best,
        winner = o.winner,
        done = o.done,
        _acted = o._acted,
        _firstLeader = o._firstLeader;

  final int players;
  final int handSize;
  int trump;
  int toMove;

  /// Wer nur eine Gnadenkarte hat.
  final List<bool> grace;

  /// Hand von Spieler p in Farbe s an Stelle `p * 4 + s`.
  final List<int> hands;
  final List<int> left;
  final List<int> tricks;

  /// Karten je Farbe, die niemand mehr haben kann.
  final List<int> gone;

  int led = -1;
  int best = -1;
  int winner = -1;

  /// Fertige Stiche.
  int done = 0;
  int _acted = 0;
  int _firstLeader = 0;

  void give(int player, int code) =>
      hands[player * 4 + code ~/ 13] |= 1 << code % 13;

  void _markGone(int code) => gone[code ~/ 13] |= 1 << code % 13;

  bool _beats(int code) =>
      code ~/ 13 == best ~/ 13 ? code > best : code ~/ 13 == trump;

  void _addToTrick(int player, int code) {
    if (led < 0) led = code ~/ 13;
    if (best < 0 || _beats(code)) {
      best = code;
      winner = player;
    }
  }

  void act(int code) {
    if (code >= _firstTrump) {
      trump = code - _firstTrump;
      toMove = _firstLeader;
      return;
    }
    if (code != _hold) {
      hands[toMove * 4 + code ~/ 13] &= ~(1 << code % 13);
      left[toMove]--;
      _markGone(code);
      _addToTrick(toMove, code);
    }
    _acted |= 1 << toMove;
    if (_findNext(toMove + 1)) return;
    tricks[winner]++;
    done++;
    _acted = 0;
    led = best = -1;
    _findNext(winner);
  }

  /// Sucht ab [from] den Nächsten, der noch dran ist.
  bool _findNext(int from) {
    for (var i = 0; i < players; i++) {
      final p = (from + i) % players;
      if (left[p] > 0 && _acted >> p & 1 == 0) {
        toMove = p;
        return true;
      }
    }
    return false;
  }

  void finish() {
    while (done < handSize) {
      act(ruleOfThumb());
    }
  }

  int _hand(int suit) => hands[toMove * 4 + suit];

  /// Niemand sonst hat in dieser Farbe eine höhere Karte.
  bool _isMaster(int suit, int rank) =>
      (allRanks & ~gone[suit] & ~_hand(suit)) >> rank == 0;

  /// Wie viele nach dem Spieler am Zug noch in diesen Stich legen.
  int get _toFollow {
    var n = 0;
    for (var p = 0; p < players; p++) {
      if (p != toMove && left[p] > 0 && _acted >> p & 1 == 0) n++;
    }
    return n;
  }

  int ruleOfThumb() {
    if (grace[toMove] && done < handSize - 1) return _useGrace();
    return led < 0 ? _lead() : _follow();
  }

  /// Die Gnadenkarte nur legen, wenn sie gute Aussichten hat.
  int _useGrace() {
    var code = -1;
    for (var s = 0; s < 4; s++) {
      if (_hand(s) != 0) code = s * 13 + lowestBit(_hand(s));
    }
    if (best >= 0 && !_beats(code)) return _hold;
    final after = _toFollow;
    if (after == 0) return code;
    final suit = code ~/ 13;
    final rank = code % 13;
    if (suit == trump) {
      return _isMaster(suit, rank) || rank + 3 >= 8 + after ? code : _hold;
    }
    return rank >= 11 && after <= 2 ? code : _hold;
  }

  int _follow() {
    final same = _hand(led);
    final last = _toFollow == 0;
    if (same != 0) {
      final low = led * 13 + lowestBit(same);
      if (best ~/ 13 != led) return low;
      final higher = same & ~((1 << best % 13 + 1) - 1);
      if (higher == 0) return low;
      return led * 13 + (last ? lowestBit(higher) : highestBit(higher));
    }
    final trumps = _hand(trump);
    final usable =
        best ~/ 13 == trump ? trumps & ~((1 << best % 13 + 1) - 1) : trumps;
    return usable != 0 ? trump * 13 + lowestBit(usable) : _cheapest();
  }

  int _lead() {
    var strongest = -1;
    var strength = -1;
    for (var s = 0; s < 4; s++) {
      final mine = _hand(s);
      if (mine == 0) continue;
      final top = highestBit(mine);
      if (_isMaster(s, top)) return s * 13 + top;
      if (s != trump && top > strength) {
        strength = top;
        strongest = s * 13 + top;
      }
    }
    // König oder Dame anspielen, sonst niedrig bleiben.
    if (strength >= 10) return strongest;
    return _cheapest();
  }

  /// Die Karte, die am wenigsten fehlt, am liebsten aus einer kurzen Farbe.
  int _cheapest() {
    var bestCost = 1 << 20;
    var result = -1;
    for (var s = 0; s < 4; s++) {
      final mine = _hand(s);
      if (mine == 0) continue;
      final rank = lowestBit(mine);
      final cost = rank * 10 + countBits(mine) + (s == trump ? 1000 : 0);
      if (cost < bestCost) {
        bestCost = cost;
        result = s * 13 + rank;
      }
    }
    return result;
  }
}
