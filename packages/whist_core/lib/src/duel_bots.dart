import 'dart:math';

import 'package:card_core/card_core.dart';

import 'bits.dart';
import 'bots.dart' show whistCode, whistDeckByCode;
import 'duel.dart';
import 'rules.dart';

/// Was ein Spieler beim Whist zu zweit sehen darf.
class DuelView {
  DuelView({
    required this.seat,
    required this.trumpCard,
    required this.hand,
    required this.events,
  });

  DuelView.of(DuelMatch match, this.seat)
      : trumpCard = match.board.trumpCard,
        hand = match.hand(seat),
        events = match.eventsFor(seat);

  final int seat;
  final Card trumpCard;
  final List<Card> hand;

  /// Alle Ereignisse der laufenden Runde.
  final List<DuelEvent> events;

  late final DuelBoard board = DuelBoard.after(trumpCard, events);
  late final List<Card> legal =
      whistLegal(hand, board.trick.firstOrNull?.card.suit);
}

/// Gemeinsame Schnittstelle aller KI-Stufen.
typedef DuelBot = TableBot<DuelView, Card>;

/// Stufe „Leicht“: sticht, wenn es geht, ob es sich lohnt oder nicht, und legt
/// oft irgendetwas.
class DuelEasyBot extends DuelBot {
  DuelEasyBot({Random? random}) : _random = random ?? Random();

  final Random _random;

  @override
  Card chooseMove(DuelView view) {
    final legal = view.legal;
    final led = view.board.trick.firstOrNull?.card;
    if (led == null || _random.nextDouble() < 0.3) {
      return legal[_random.nextInt(legal.length)];
    }
    final trump = view.board.trump;
    int cost(Card c) => whistStrength(c.rank) + (c.suit == trump ? 13 : 0);
    final sorted = [...legal]..sort((a, b) => cost(a) - cost(b));
    return sorted.where((c) => whistBeats(c, led, trump)).firstOrNull ??
        sorted.first;
  }
}

/// Stufe „Mittel“: Faustregeln. Um gute offene Karten kämpft er, schlechte
/// überlässt er dem Gegner.
class DuelMediumBot extends DuelBot {
  @override
  Card chooseMove(DuelView view) =>
      whistDeckByCode[_State.fromView(view).ruleOfThumb()];
}

/// Stufe „Schwer“: probiert mögliche Verteilungen durch, solange der Stapel
/// reicht. Danach stehen alle Karten fest, und er rechnet genau.
class DuelHardBot extends DuelBot with SearchingBot<DuelView, Card> {
  DuelHardBot({Random? random, this.deals = DuelSearch.defaultDeals})
      : _random = random ?? Random();

  final Random _random;
  final int deals;

  @override
  DuelSearch search(DuelView view, {Random? random}) =>
      DuelSearch(view, random: random ?? _random, deals: deals);
}

/// Die schrittweise Suche hinter [DuelHardBot].
class DuelSearch implements MoveSearch<Card> {
  DuelSearch(this.view, {Random? random, this.deals = defaultDeals})
      : _random = random ?? Random(),
        _start = _State.fromView(view) {
    _solid = _start.ruleOfThumb();
    for (final c in view.legal) {
      _totals[whistCode(c)] = 0;
    }
    final me = view.seat;
    final known = {...view.hand, if (view.board.open case final c?) c};
    // Offen gezogene Karten des Gegners, die er noch hat.
    final shown = <Card>{};
    var open = view.trumpCard;
    var hiddenDraws = 0;
    Suit? led;
    for (final e in view.events) {
      switch (e) {
        case DuelPlayed(:final player, :final card):
          known.add(card);
          if (player != me) {
            shown.remove(card);
            if (led != null && card.suit != led) {
              _hiddenBeforeVoid[led.index] = hiddenDraws;
            }
          }
          led = led == null ? card.suit : null;
        case DuelTrickWon():
          led = null;
        case DuelDrew(:final player, :final next):
          if (player == me) {
            hiddenDraws++;
          } else {
            shown.add(open);
          }
          if (next != null) open = next;
      }
    }
    _hiddenDraws = hiddenDraws;
    for (final c in shown) {
      known.add(c);
      _start.give(1 - me, whistCode(c));
    }
    for (final c in whistDeck) {
      if (!known.contains(c)) _unseen.add(whistCode(c));
    }
    final reacts = view.board.trick.isNotEmpty;
    _needed = view.hand.length - (reacts ? 1 : 0) - shown.length;
    if (view.board.counts) {
      for (final code in _unseen) {
        _start.give(1 - me, code);
      }
    }
  }

  static const int defaultDeals = 300;

  /// Ab welchem Vorteil in Stichen die Suche von der Faustregel abweicht.
  static const double margin = 0.03;

  final DuelView view;
  final int deals;
  final Random _random;
  final _State _start;
  late final int _solid;

  /// Summe der eigenen Stiche je möglicher Karte.
  final Map<int, int> _totals = {};
  final List<int> _unseen = [];

  /// So viele unbekannte Karten hat der Gegner auf der Hand.
  late final int _needed;

  late final int _hiddenDraws;

  /// Verdeckt gezogene Karten des Gegners, bis er die Farbe zuletzt nicht
  /// bedienen konnte; -1, wenn er immer bedient hat.
  final List<int> _hiddenBeforeVoid = List.filled(4, -1);

  final _Solver _solver = _Solver();
  int _done = 0;

  /// Ohne Stapel ist nichts mehr ungewiss, ein Schritt rechnet eine Karte aus.
  bool get _exact => view.board.counts;

  @override
  bool get isDone =>
      _totals.length <= 1 || _done >= (_exact ? _totals.length : deals);

  @override
  Card get best {
    final tried = _exact ? _totals.keys.take(_done) : _totals.keys;
    if (_done == 0) return whistDeckByCode[_solid];
    if (_exact && !tried.contains(_solid)) return whistDeckByCode[_solid];
    var top = _solid;
    for (final code in tried) {
      if (_totals[code]! > _totals[top]!) top = code;
    }
    final gain = (_totals[top]! - _totals[_solid]!) / (_exact ? 1 : _done);
    return whistDeckByCode[gain > margin ? top : _solid];
  }

  /// Spielt eine zufällige Verteilung mit jeder Karte durch, oder rechnet die
  /// nächste Karte genau aus.
  @override
  void step() {
    if (isDone) return;
    if (_exact) {
      final code = _totals.keys.elementAt(_done);
      _totals[code] = _solver.tricksAfter(_start, code);
    } else {
      final dealt = _deal();
      for (final code in _totals.keys) {
        final state = _State.copy(dealt)..play(code);
        _totals[code] = _totals[code]! + state.finish(view.seat);
      }
    }
    _done++;
  }

  _State _deal() {
    for (var attempt = 0; attempt < 30; attempt++) {
      final state = _tryDeal(respectVoids: true);
      if (state != null) return state;
    }
    return _tryDeal(respectVoids: false)!;
  }

  _State? _tryDeal({required bool respectVoids}) {
    _unseen.shuffle(_random);
    final room = [
      for (final before in _hiddenBeforeVoid)
        before < 0 || !respectVoids ? whistTricks : _hiddenDraws - before,
    ];
    final state = _State.copy(_start);
    final stock = <int>[];
    var needed = _needed;
    for (final code in _unseen) {
      if (needed > 0 && room[code ~/ 13] > 0) {
        room[code ~/ 13]--;
        needed--;
        state.give(1 - view.seat, code);
      } else {
        stock.add(code);
      }
    }
    if (needed > 0) return null;
    state.stock = stock;
    return state;
  }
}

/// Kompakter Spielstand für schnelle Simulationen: je Spieler und Farbe eine
/// Bitmaske der Stärken.
class _State {
  _State.fromView(DuelView view)
      : trump = view.board.trump.index,
        toMove = view.seat,
        open = switch (view.board.open) {
          null => -1,
          final c => whistCode(c),
        } {
    for (final e in view.events) {
      if (e is DuelPlayed) _markGone(whistCode(e.card));
    }
    for (final c in view.hand) {
      give(view.seat, whistCode(c));
    }
    tricks.setAll(0, view.board.tricks);
    led = switch (view.board.trick.firstOrNull) {
      null => -1,
      final p => whistCode(p.card),
    };
  }

  _State.copy(_State o)
      : trump = o.trump,
        toMove = o.toMove,
        open = o.open,
        led = o.led,
        stock = o.stock {
    hands.setAll(0, o.hands);
    gone.setAll(0, o.gone);
    tricks.setAll(0, o.tricks);
  }

  final int trump;
  int toMove;

  /// Hand von Spieler p in Farbe s an Stelle `p * 4 + s`.
  final List<int> hands = List.filled(8, 0);

  /// Schon ausgespielte Karten je Farbe.
  final List<int> gone = List.filled(4, 0);
  final List<int> tricks = List.filled(2, 0);

  /// Die offene Karte, -1 ohne Stapel.
  int open;

  /// Der Rest des Stapels, abwechselnd verdeckt gezogen und aufgedeckt. Wird
  /// nie verändert, [_drawn] zählt mit.
  List<int> stock = const [];
  int _drawn = 0;

  /// Die angespielte Karte, -1 beim Anspielen.
  int led = -1;

  void give(int player, int code) =>
      hands[player * 4 + code ~/ 13] |= 1 << code % 13;

  void _markGone(int code) => gone[code ~/ 13] |= 1 << code % 13;

  bool _beats(int code) => _codeBeats(code, led, trump);

  void play(int code) {
    hands[toMove * 4 + code ~/ 13] &= ~(1 << code % 13);
    _markGone(code);
    if (led < 0) {
      led = code;
      toMove = 1 - toMove;
      return;
    }
    if (!_beats(code)) toMove = 1 - toMove;
    led = -1;
    if (open < 0) {
      tricks[toMove]++;
      return;
    }
    give(toMove, open);
    give(1 - toMove, stock[_drawn++]);
    open = _drawn < stock.length ? stock[_drawn++] : -1;
  }

  /// Spielt die Runde zu Ende und liefert die Stiche von [player].
  int finish(int player) {
    while (tricks[0] + tricks[1] < whistTricks) {
      play(ruleOfThumb());
    }
    return tricks[player];
  }

  int _hand(int suit) => hands[toMove * 4 + suit];

  /// Niemand sonst hat in dieser Farbe eine höhere Karte.
  bool _isMaster(int suit, int rank) =>
      (allRanks & ~gone[suit] & ~_hand(suit)) >> rank == 0;

  /// Wie gern man eine Karte auf der Hand hat.
  int _worth(int code) => code % 13 + (code ~/ 13 == trump ? _trumpWorth : 0);

  static const _trumpWorth = 9;

  /// Ab diesem Wert lohnt es sich, um die offene Karte zu kämpfen.
  static const _wanted = 8;

  int ruleOfThumb() => led < 0 ? _lead() : _follow();

  int _follow() {
    final suit = led ~/ 13;
    final same = _hand(suit);
    var low = -1;
    var winner = -1;
    if (same != 0) {
      low = suit * 13 + lowestBit(same);
      final higher = same & ~((1 << led % 13 + 1) - 1);
      if (higher != 0) winner = suit * 13 + lowestBit(higher);
    } else {
      low = _cheapest();
      if (suit != trump && _hand(trump) != 0) {
        winner = trump * 13 + lowestBit(_hand(trump));
      }
    }
    if (winner < 0) return low;
    if (open < 0) return winner;
    final worth = _worth(open);
    return worth >= _wanted && worth >= _worth(winner) - 3 ? winner : low;
  }

  int _lead() {
    if (open >= 0 && _worth(open) < _wanted) return _cheapest();
    // Sichere Stiche, kurze Farben zuerst, Trumpf zuletzt.
    var master = -1;
    var shortest = 100;
    var longSuit = -1;
    var longest = 0;
    for (var s = 0; s < 4; s++) {
      final mine = _hand(s);
      if (mine == 0) continue;
      final top = highestBit(mine);
      final length = countBits(mine) + (s == trump ? 20 : 0);
      if (_isMaster(s, top) && length < shortest) {
        shortest = length;
        master = s * 13 + top;
      }
      if (s != trump && length > longest) {
        longest = length;
        longSuit = s;
      }
    }
    if (open >= 0) {
      return master >= 0 && _worth(open) >= _worth(master) - 3
          ? master
          : _cheapest();
    }
    if (master >= 0) return master;
    return longSuit < 0
        ? trump * 13 + lowestBit(_hand(trump))
        : longSuit * 13 + lowestBit(_hand(longSuit));
  }

  /// Die Karte, die am wenigsten fehlt, am liebsten aus einer kurzen Farbe.
  int _cheapest() {
    var bestCost = 1 << 20;
    var result = -1;
    for (var s = 0; s < 4; s++) {
      final mine = _hand(s);
      if (mine == 0) continue;
      final code = s * 13 + lowestBit(mine);
      final cost = _worth(code) * 10 + countBits(mine);
      if (cost < bestCost) {
        bestCost = cost;
        result = code;
      }
    }
    return result;
  }
}

bool _codeBeats(int code, int led, int trump) =>
    code ~/ 13 == led ~/ 13 ? code > led : code ~/ 13 == trump;

/// Rechnet das Spiel ohne Stapel genau aus. Beide Hände sind dann bekannt.
class _Solver {
  /// Grenzen für die Stiche des Anspielenden je Stand: untere und obere,
  /// zusammen als `untere * 16 + obere`.
  final Map<int, int> _known = {};
  final List<int> _hands = List.filled(8, 0);
  int _trump = 0;
  int nodes = 0;

  /// Stiche in der ganzen Runde für den, der in [state] am Zug ist, wenn er
  /// [code] spielt und danach beide bestmöglich.
  int tricksAfter(_State state, int code) {
    _trump = state.trump;
    _hands.setAll(0, state.hands);
    final me = state.toMove;
    final own = state.tricks[me];
    _hands[me * 4 + code ~/ 13] &= ~(1 << code % 13);
    if (state.led >= 0) {
      final won = _codeBeats(code, state.led, _trump);
      final left = _cardsLeft(me);
      return own +
          (won ? 1 + _exactly(me, left) : left - _exactly(1 - me, left));
    }
    // Der Gegner wählt die beste Antwort.
    final left = _cardsLeft(me);
    var least = 99;
    for (final reply in _replies(1 - me, code)) {
      _take(1 - me, reply);
      final won = !_codeBeats(reply, code, _trump);
      final mine = won ? 1 + _exactly(me, left) : left - _exactly(1 - me, left);
      _giveBack(1 - me, reply);
      if (mine < least) least = mine;
    }
    return own + least;
  }

  int _cardsLeft(int p) {
    var n = 0;
    for (var s = 0; s < 4; s++) {
      n += countBits(_hands[p * 4 + s]);
    }
    return n;
  }

  void _take(int p, int code) =>
      _hands[p * 4 + code ~/ 13] &= ~(1 << code % 13);
  void _giveBack(int p, int code) =>
      _hands[p * 4 + code ~/ 13] |= 1 << code % 13;

  /// Stiche des Anspielenden [p] bei noch [left] Karten je Hand.
  int _exactly(int p, int left) {
    var low = 0;
    var high = left;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (_reaches(p, left, middle)) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  /// Ob der Anspielende [p] mindestens [goal] der [left] Stiche schafft.
  bool _reaches(int p, int left, int goal) {
    if (goal <= 0) return true;
    if (goal > left) return false;
    final key = _key(p);
    final known = _known[key] ?? left;
    if (known >> 4 >= goal) return true;
    if (known & 15 < goal) return false;
    nodes++;
    var result = false;
    for (final lead in _leads(p)) {
      _take(p, lead);
      var holds = true;
      for (final reply in _replies(1 - p, lead)) {
        _take(1 - p, reply);
        final ok = _codeBeats(reply, lead, _trump)
            // Der Gegner spielt an und darf nicht zu viele Stiche machen.
            ? !_reaches(1 - p, left - 1, left - goal)
            : _reaches(p, left - 1, goal - 1);
        _giveBack(1 - p, reply);
        if (!ok) {
          holds = false;
          break;
        }
      }
      _giveBack(p, lead);
      if (holds) {
        result = true;
        break;
      }
    }
    final now = _known[key] ?? left;
    _known[key] = result
        ? max(now >> 4, goal) << 4 | now & 15
        : now >> 4 << 4 | min(now & 15, goal - 1);
    return result;
  }

  /// Es zählt nur, wem die noch vorhandenen Karten jeder Farbe der Reihe nach
  /// gehören. Höchstens 26 Karten und vier Längen: 43 Bit. Weil Browser nur 32
  /// Bit verschieben können, wird multipliziert.
  int _key(int leader) {
    var owners = 0;
    var lengths = 0;
    for (var s = 0; s < 4; s++) {
      final mine = _hands[leader * 4 + s];
      final all = mine | _hands[(1 - leader) * 4 + s];
      var n = 0;
      for (var m = all; m != 0; m &= m - 1) {
        owners = owners << 1 | (mine & (m & -m) != 0 ? 1 : 0);
        n++;
      }
      lengths = lengths << 4 | n;
    }
    return owners * 65536 + lengths;
  }

  /// Eigene Karten der Farbe, von mehreren gleichwertigen nur die niedrigste.
  /// Die schon angespielte Karte [lead] trennt wie eine fremde auf der Hand.
  Iterable<int> _distinct(
    int p,
    int suit, {
    required bool fromTop,
    int lead = -1,
  }) {
    final mine = _hands[p * 4 + suit];
    final other = _hands[(1 - p) * 4 + suit] |
        (lead >= 0 && lead ~/ 13 == suit ? 1 << lead % 13 : 0);
    final result = <int>[];
    var fresh = true;
    for (var r = 0; r < 13; r++) {
      if (other >> r & 1 == 1) fresh = true;
      if (mine >> r & 1 == 1) {
        if (fresh) result.add(suit * 13 + r);
        fresh = false;
      }
    }
    return fromTop ? result.reversed : result;
  }

  List<int> _leads(int p) => [
        for (var s = 0; s < 4; s++) ..._distinct(p, s, fromTop: true),
      ];

  List<int> _replies(int p, int lead) {
    final suit = lead ~/ 13;
    if (_hands[p * 4 + suit] != 0) {
      final cards = _distinct(p, suit, fromTop: false, lead: lead).toList();
      // Zuerst der billigste Stich.
      return [
        ...cards.where((c) => c > lead),
        ...cards.where((c) => c < lead),
      ];
    }
    return [
      if (suit != _trump) ..._distinct(p, _trump, fromTop: false),
      for (var s = 0; s < 4; s++)
        if (s != _trump && s != suit) ..._distinct(p, s, fromTop: false),
    ];
  }
}
