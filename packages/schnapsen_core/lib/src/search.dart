import 'dart:math';

import 'board.dart';
import 'bots.dart';
import 'rules.dart';

// Karten sind hier Zahlen (Card.id: Farbe mal 5 plus Stärke), Hände Bitmasken.

const _eyes = [2, 3, 4, 10, 11];
const _allCards = (1 << 20) - 1;

int _suitMask(int suit) => 31 << suit * 5;

/// König und Dame der Farbe.
int _pairMask(int suit) => 6 << suit * 5;

int _lowest(int mask) => (mask & -mask).bitLength - 1;
int _highest(int mask) => mask.bitLength - 1;

int _count(int mask) {
  var n = 0;
  for (var m = mask; m != 0; m &= m - 1) {
    n++;
  }
  return n;
}

bool _beats(int code, int best, int trump) =>
    code ~/ 5 == best ~/ 5 ? code > best : code ~/ 5 == trump;

/// Erlaubte Antworten auf [led] bei Farb- und Stichzwang.
int _strictReplies(int hand, int led, int trump) {
  final same = hand & _suitMask(led ~/ 5);
  if (same != 0) {
    final higher = same >> led + 1 << led + 1;
    return higher != 0 ? higher : same;
  }
  final trumps = hand & _suitMask(trump);
  return trumps != 0 ? trumps : hand;
}

int _meld(int hand, int code, int trump) {
  final rank = code % 5;
  if (rank != 1 && rank != 2) return 0;
  final pair = _pairMask(code ~/ 5);
  if (hand & pair != pair) return 0;
  return code ~/ 5 == trump ? 40 : 20;
}

/// Punkte für einen Sieg ohne Zudrehen.
int _worth(int loserTricks, int loserEyes) => loserTricks == 0
    ? 3
    : loserEyes < 33
        ? 2
        : 1;

/// Die Suche hinter [SchnapsenHardBot]. Lässt sich zwischen den Schritten
/// unterbrechen, damit die Oberfläche flüssig bleibt.
class SchnapsenSearch {
  SchnapsenSearch(this.view, {Random? random, this.deals = defaultDeals})
      : _random = random ?? Random(),
        _start = _State.fromView(view) {
    _solid = ruleOfThumb(view);
    // Melden gewinnt, und Tauschen schadet nie.
    if (view.canSwap || view.canProve66()) return;
    for (final c in view.legal) {
      _totals[c.id] = 0;
    }
    if (view.canClose) _totals[_close] = 0;
    _noteOpponent();
  }

  static const int defaultDeals = 240;

  /// Ab welchem Vorteil in Punkten die Suche von der Faustregel abweicht.
  static const double margin = 0.03;

  static const _close = -1;

  /// Der Zug nach den Faustregeln der Stufe „Mittel“.
  static SchnapsenMove ruleOfThumb(SchnapsenView view) =>
      view.claiming(_ruleOfThumb(view));

  static SchnapsenMove _ruleOfThumb(SchnapsenView view) {
    if (view.canSwap) return SchnapsenMove.swap;
    final state = _State.fromView(view);
    if (view.canClose && state.wantsToClose()) return SchnapsenMove.close;
    return SchnapsenMove.play(schnapsenDeck[state.ruleOfThumb()]);
  }

  final SchnapsenView view;
  final int deals;
  final Random _random;
  final _State _start;
  late final SchnapsenMove _solid;

  /// Summe der Punkte je möglichem Zug.
  final Map<int, double> _totals = {};

  /// Karten, die sicher beim Gegner sind.
  int _known = 0;
  int _opponentCards = schnapsenHand;
  final List<int> _unseen = [];

  /// Antworten des Gegners unter Farb- und Stichzwang: (angespielt, gelegt).
  final List<(int, int)> _replies = [];
  int _done = 0;

  bool get isDone => _totals.length <= 1 || _done >= deals;

  SchnapsenMove get best {
    if (_done == 0) return _solid;
    final solid = _solid.card?.id ?? _close;
    double value(int key) => _totals[key]! / _done;
    var top = solid;
    for (final key in _totals.keys) {
      if (value(key) > value(top)) top = key;
    }
    if (value(top) - value(solid) <= margin) return _solid;
    return top == _close
        ? SchnapsenMove.close
        : view.claiming(SchnapsenMove.play(schnapsenDeck[top]));
  }

  void _noteOpponent() {
    final other = 1 - view.seat;
    final board = SchnapsenBoard(view.turnUp);
    var seen = 0;
    for (final e in view.events) {
      final open = board.trumpCard.id;
      switch (e) {
        case SchnapsenPlayed(:final player, :final card, :final meld):
          seen |= 1 << card.id;
          if (player != other) break;
          _known &= ~(1 << card.id);
          _opponentCards--;
          if (meld > 0) _known |= 1 << schnapsenMate(card)!.id;
          final led = board.trick.firstOrNull;
          if (led != null && board.strict) _replies.add((led.card.id, card.id));
        case SchnapsenDrew(:final player, :final card):
          if (player != other) break;
          _opponentCards++;
          if (card != null) _known |= 1 << card.id;
        case SchnapsenSwapped(:final player):
          if (player == other) _known |= 1 << open;
        case SchnapsenTrickWon() || SchnapsenClosed() || SchnapsenClaimed():
          break;
      }
      board.apply(e);
    }
    var away = seen | _known;
    for (final c in view.hand) {
      away |= 1 << c.id;
    }
    if (board.talon > 0) away |= 1 << board.trumpCard.id;
    for (var code = 0; code < 20; code++) {
      if (away >> code & 1 == 0) _unseen.add(code);
    }
  }

  bool _plausible(int hand) {
    // Von hinten nach vorn: Die gelegten Karten waren vorher auf der Hand.
    var held = hand;
    for (final (led, reply) in _replies.reversed) {
      held |= 1 << reply;
      if (_strictReplies(held, led, _start.trump) >> reply & 1 == 0) {
        return false;
      }
    }
    return true;
  }

  /// Spielt eine zufällige Kartenverteilung mit jedem Zug durch.
  void step() {
    if (isDone) return;
    final missing = _opponentCards - _count(_known);
    var hand = _known;
    for (var attempt = 0; attempt < 40; attempt++) {
      _unseen.shuffle(_random);
      hand = _known;
      for (var i = 0; i < missing; i++) {
        hand |= 1 << _unseen[i];
      }
      if (_plausible(hand)) break;
    }
    final world = _State.copy(_start)
      ..hands[1 - view.seat] = hand
      ..talon = [..._unseen.skip(missing)];
    for (final key in _totals.keys) {
      final state = _State.copy(world);
      if (key == _close) {
        state.close();
      } else {
        state.play(key);
      }
      _totals[key] = _totals[key]! + state.finish(view.seat);
    }
    _done++;
  }
}

/// Kompakter Spielstand für schnelle Simulationen. Hier meldet sich jeder,
/// sobald er 66 Augen hat.
class _State {
  _State.fromView(SchnapsenView view)
      : trump = view.board.trump.index,
        open = view.board.trumpCard.id,
        toMove = view.seat {
    final board = view.board;
    talonSize = board.talon;
    closer = board.closedBy ?? -1;
    for (var p = 0; p < 2; p++) {
      tricks[p] = board.tricks[p];
      eyes[p] = board.eyes(p) + board.waitingMeld(p);
    }
    for (final e in view.events) {
      if (e is SchnapsenPlayed) gone |= 1 << e.card.id;
    }
    if (closer >= 0) {
      final before = SchnapsenBoard.after(
        view.turnUp,
        view.events.takeWhile((e) => e is! SchnapsenClosed),
      );
      _setStakes(before.tricks[1 - closer], before.eyes(1 - closer));
    }
    led = board.trick.firstOrNull?.card.id ?? -1;
    for (final c in view.hand) {
      hands[toMove] |= 1 << c.id;
    }
  }

  _State.copy(_State o)
      : trump = o.trump,
        open = o.open,
        toMove = o.toMove,
        talon = o.talon,
        talonSize = o.talonSize,
        _next = o._next,
        closer = o.closer,
        closerWins = o.closerWins,
        closerLoses = o.closerLoses,
        gone = o.gone,
        led = o.led,
        winner = o.winner,
        points = o.points {
    for (var p = 0; p < 2; p++) {
      hands[p] = o.hands[p];
      eyes[p] = o.eyes[p];
      tricks[p] = o.tricks[p];
    }
  }

  final int trump;

  /// Die offene Karte unter dem Talon.
  int open;
  int toMove;

  /// Verdeckte Karten in der Reihenfolge, in der sie gezogen werden.
  List<int> talon = const [];
  int _next = 0;

  /// Karten im Talon samt der offenen.
  int talonSize = 0;

  /// Wer zugedreht hat, sonst -1.
  int closer = -1;
  int closerWins = 0;
  int closerLoses = 0;

  final List<int> hands = [0, 0];

  /// Augen samt Ansagen; sie zählen erst mit einem Stich.
  final List<int> eyes = [0, 0];
  final List<int> tricks = [0, 0];

  /// Schon ausgespielte Karten.
  int gone = 0;
  int led = -1;

  int winner = -1;
  int points = 0;

  bool get strict => closer >= 0 || talonSize == 0;

  void _setStakes(int otherTricks, int otherEyes) {
    closerWins = _worth(otherTricks, otherEyes);
    closerLoses = otherTricks == 0 ? 3 : 2;
  }

  void close() {
    closer = toMove;
    _setStakes(tricks[1 - toMove], eyes[1 - toMove]);
  }

  void _checkGoal(int p) {
    if (tricks[p] == 0 || eyes[p] < schnapsenGoal) return;
    winner = p;
    points = closer < 0
        ? _worth(tricks[1 - p], eyes[1 - p])
        : closer == p
            ? closerWins
            : closerLoses;
  }

  void play(int code) {
    final p = toMove;
    if (led < 0) {
      eyes[p] += _meld(hands[p], code, trump);
      _remove(p, code);
      led = code;
      toMove = 1 - p;
      _checkGoal(p);
      return;
    }
    _remove(p, code);
    final w = _beats(code, led, trump) ? p : 1 - p;
    eyes[w] += _eyes[code % 5] + _eyes[led % 5];
    tricks[w]++;
    led = -1;
    toMove = w;
    _checkGoal(w);
    if (winner < 0 && !strict) {
      _draw(w);
      _draw(1 - w);
    }
  }

  void _remove(int p, int code) {
    hands[p] &= ~(1 << code);
    gone |= 1 << code;
  }

  void _draw(int p) {
    talonSize--;
    hands[p] |= 1 << (_next < talon.length ? talon[_next++] : open);
  }

  /// Spielt die Runde zu Ende und liefert die Punkte aus Sicht von [player].
  double finish(int player) {
    while (winner < 0) {
      if (strict) {
        final value = _solve();
        return (toMove == player ? value : -value).toDouble();
      }
      if (led < 0) {
        final jack = trump * 5;
        if (hands[toMove] >> jack & 1 == 1) {
          hands[toMove] ^= 1 << jack | 1 << open;
          open = jack;
        }
        if (talonSize >= 4 && wantsToClose()) {
          close();
          continue;
        }
      }
      play(ruleOfThumb());
    }
    return (winner == player ? points : -points).toDouble();
  }

  // --- Exakte Lösung, wenn nicht mehr gezogen wird -------------------------

  /// Bestes Ergebnis für [toMove], wenn beide alle Karten kennen.
  int _solve() {
    final me = toMove;
    final other = 1 - me;
    if (led < 0) {
      return _lead(me, hands[me], hands[other], eyes[me], eyes[other],
          tricks[me], tricks[other], -3, 3);
    }
    return _reply(other, hands[other], hands[me], eyes[other], eyes[me],
        tricks[other], tricks[me], led, -3, 3);
  }

  int _winValue(int p, int loserTricks, int loserEyes) => closer < 0
      ? _worth(loserTricks, loserEyes)
      : closer == p
          ? closerWins
          : closerLoses;

  /// Wert für [me], der mit der Hand [mine] anspielt.
  int _lead(int me, int mine, int theirs, int myEyes, int theirEyes,
      int myTricks, int theirTricks, int alpha, int beta) {
    if (mine == 0) {
      if (closer < 0) return 1;
      return closer == me ? -closerLoses : closerLoses;
    }
    var best = -4;
    var low = alpha;
    for (var m = mine; m != 0;) {
      final code = _highest(m);
      m ^= 1 << code;
      final eyes = myEyes + _meld(mine, code, trump);
      final int value;
      if (myTricks > 0 && eyes >= schnapsenGoal) {
        value = _winValue(me, theirTricks, theirEyes);
      } else {
        value = -_reply(me, mine ^ 1 << code, theirs, eyes, theirEyes, myTricks,
            theirTricks, code, -beta, -low);
      }
      if (value > best) best = value;
      if (best > low) low = best;
      if (low >= beta) break;
    }
    return best;
  }

  /// Wert für den Gegner von [me], der auf [ledCode] antwortet.
  int _reply(int me, int mine, int theirs, int myEyes, int theirEyes,
      int myTricks, int theirTricks, int ledCode, int alpha, int beta) {
    var best = -4;
    var low = alpha;
    for (var m = _strictReplies(theirs, ledCode, trump); m != 0;) {
      final code = _highest(m);
      m ^= 1 << code;
      final sum = _eyes[code % 5] + _eyes[ledCode % 5];
      final rest = theirs ^ 1 << code;
      final int value;
      if (_beats(code, ledCode, trump)) {
        value = theirEyes + sum >= schnapsenGoal
            ? _winValue(1 - me, myTricks, myEyes)
            : _lead(1 - me, rest, mine, theirEyes + sum, myEyes,
                theirTricks + 1, myTricks, low, beta);
      } else {
        value = myEyes + sum >= schnapsenGoal
            ? -_winValue(me, theirTricks, theirEyes)
            : -_lead(me, mine, rest, myEyes + sum, theirEyes, myTricks + 1,
                theirTricks, -beta, -low);
      }
      if (value > best) best = value;
      if (best > low) low = best;
      if (low >= beta) break;
    }
    return best;
  }

  // --- Faustregeln ---------------------------------------------------------
  // Sie nutzen nur, was der Spieler am Zug wissen darf.

  int get _mine => hands[toMove];

  /// Karten, die noch beim Gegner sein können.
  int get _outside {
    final out = _allCards & ~gone & ~_mine;
    return talonSize > 0 ? out & ~(1 << open) : out;
  }

  /// Niemand sonst hat in dieser Farbe eine höhere Karte.
  bool _isMaster(int code) =>
      (_outside & _suitMask(code ~/ 5)) >> code + 1 << code + 1 == 0;

  /// Was es kostet, die Karte herzugeben.
  int _cost(int code) {
    final suit = code ~/ 5;
    final rank = code % 5;
    var cost = _eyes[rank] + (suit == trump ? 12 : 0);
    if (rank == 1 || rank == 2) {
      final mate = 1 << suit * 5 + 3 - rank;
      if (_mine & mate != 0) {
        cost += suit == trump ? 40 : 20;
      } else if (_outside & mate != 0 && !strict) {
        cost += suit == trump ? 6 : 3;
      }
    }
    return cost;
  }

  int _cheapest(int cards) {
    var best = -1;
    var bestCost = 1 << 20;
    for (var m = cards; m != 0; m &= m - 1) {
      final code = _lowest(m);
      final cost = _cost(code);
      if (cost < bestCost) {
        bestCost = cost;
        best = code;
      }
    }
    return best;
  }

  /// Zudrehen, wenn die sicheren Stiche und Ansagen für 66 reichen.
  bool wantsToClose() {
    final trumps = _count(_mine & _suitMask(trump));
    if (trumps < 2) return false;
    final outTrumps = _count(_outside & _suitMask(trump));
    var sum = eyes[toMove];
    for (var s = 0; s < 4; s++) {
      if (_mine & _pairMask(s) == _pairMask(s)) sum += s == trump ? 40 : 20;
    }
    var sure = 0;
    for (var m = _mine; m != 0; m &= m - 1) {
      final code = _lowest(m);
      if (!_isMaster(code)) continue;
      if (code ~/ 5 != trump && outTrumps > trumps) continue;
      sure++;
      sum += _eyes[code % 5] + 3;
    }
    return sure >= 2 && sum >= schnapsenGoal;
  }

  int ruleOfThumb() => led < 0 ? _chooseLead() : _chooseReply();

  int _chooseLead() {
    final mine = _mine;
    // Ansagen, die Trumpffarbe zuerst, und dabei die Dame opfern.
    for (final s in [trump, 0, 1, 2, 3]) {
      if (mine & _pairMask(s) == _pairMask(s)) return s * 5 + 1;
    }
    final outTrumps = _outside & _suitMask(trump);
    if (strict) {
      // Trümpfe ziehen, dann sichere Karten, sonst billig aussteigen.
      final trumps = mine & _suitMask(trump);
      if (trumps != 0 && outTrumps != 0 && _isMaster(_highest(trumps))) {
        return _highest(trumps);
      }
      var best = -1;
      for (var m = mine; m != 0; m &= m - 1) {
        final code = _lowest(m);
        if (!_isMaster(code) || code ~/ 5 == trump) continue;
        if (best < 0 || code % 5 > best % 5) best = code;
      }
      if (best >= 0) return best;
      return _cheapest(mine);
    }
    // Reicht ein sicherer Stich für 66?
    for (var m = mine & _suitMask(trump); m != 0; m &= m - 1) {
      final code = _lowest(m);
      if (_isMaster(code) && eyes[toMove] + _eyes[code % 5] + 2 >= 66) {
        return code;
      }
    }
    return _cheapest(mine);
  }

  int _chooseReply() {
    final mine = _mine;
    final options = strict ? _strictReplies(mine, led, trump) : mine;
    final ledEyes = _eyes[led % 5];
    final suit = _suitMask(led ~/ 5);
    final higher = (options & suit) >> led + 1 << led + 1;
    final trumps = led ~/ 5 == trump ? 0 : options & _suitMask(trump);
    final winning = higher | trumps;
    if (winning != 0) {
      // 66 mitnehmen, wenn es sich ausgeht.
      for (var m = winning; m != 0; m &= m - 1) {
        final code = _lowest(m);
        if (eyes[toMove] + ledEyes + _eyes[code % 5] >= schnapsenGoal) {
          return code;
        }
      }
    }
    if (strict) {
      if (higher != 0) return _highest(higher);
      return _cheapest(options);
    }
    final discard =
        _cheapest(options & ~winning == 0 ? options : options & ~winning);
    if (winning == 0) return discard;
    // Der Gegner wäre sonst fertig oder fast fertig.
    final danger = eyes[1 - toMove] + ledEyes + _eyes[discard % 5] >= 60;
    final ten = led ~/ 5 * 5 + 3;
    if (higher >> ten & 1 == 1 && led ~/ 5 != trump) return ten;
    if (ledEyes >= 10 || danger) {
      return higher != 0 ? _cheapest(higher) : _cheapest(trumps);
    }
    if (higher != 0) {
      final code = _cheapest(higher);
      if (_cost(code) <= _cost(discard) + 4) return code;
    }
    return discard;
  }
}
