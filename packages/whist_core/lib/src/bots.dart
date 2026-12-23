import 'dart:math';

import 'package:card_core/card_core.dart';

import 'match.dart';
import 'rules.dart';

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
abstract class WhistBot {
  Card chooseCard(WhistView view);
}

/// Stufe „Leicht“: sticht, wenn es geht, achtet aber weder auf den Partner
/// noch auf schon gespielte Karten und legt oft irgendetwas.
class WhistEasyBot extends WhistBot {
  WhistEasyBot({Random? random}) : _random = random ?? Random();

  final Random _random;

  @override
  Card chooseCard(WhistView view) {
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
  Card chooseCard(WhistView view) {
    final state = _State.fromView(view)..setHand(view.seat, view.hand);
    return whistDeckByCode[state.ruleOfThumb()];
  }
}

/// Stufe „Schwer“: verteilt die unbekannten Karten immer wieder zufällig,
/// passend zu allem bisher Gesehenen, und spielt jede mögliche Karte mit den
/// Faustregeln von [WhistMediumBot] zu Ende.
class WhistHardBot extends WhistBot {
  WhistHardBot({Random? random, this.deals = WhistSearch.defaultDeals})
      : _random = random ?? Random();

  final Random _random;
  final int deals;

  @override
  Card chooseCard(WhistView view) {
    final search = WhistSearch(view, random: _random, deals: deals);
    while (!search.isDone) {
      search.step();
    }
    return search.best;
  }
}

/// Die schrittweise Suche hinter [WhistHardBot]. Lässt sich zwischen den
/// Schritten unterbrechen, damit die Oberfläche flüssig bleibt.
class WhistSearch {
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

  bool get isDone => _totals.length <= 1 || _done >= deals;

  Card get best {
    var top = _solid;
    for (final MapEntry(key: code, value: total) in _totals.entries) {
      if (total > _totals[top]!) top = code;
    }
    final gain = (_totals[top]! - _totals[_solid]!) / max(1, _done);
    return whistDeckByCode[gain > margin ? top : _solid];
  }

  /// Spielt eine zufällige Kartenverteilung mit jeder Karte durch.
  void step() {
    if (isDone) return;
    final dealt = _deal();
    for (final code in _totals.keys) {
      final state = _State.copy(dealt)..play(code);
      _totals[code] = _totals[code]! + state.finish(view.seat % 2);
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

  /// Verteilt zuerst Farben, die nur wenige haben können; `null`, wenn es
  /// nicht aufgeht.
  _State? _tryDeal({required bool respectVoids}) {
    final state = _State.copy(_start);
    final needed = List.of(_needed);
    bool mayHold(int p, int suit) =>
        p != view.seat && !(respectVoids && _void[p][suit]);
    final holders = [
      for (var s = 0; s < 4; s++)
        [for (var p = 0; p < whistPlayers; p++) p]
            .where((p) => mayHold(p, s))
            .length,
    ];
    _unseen.shuffle(_random);
    for (var count = 0; count <= whistPlayers; count++) {
      for (final code in _unseen) {
        final suit = code ~/ 13;
        if (holders[suit] != count) continue;
        var room = 0;
        for (var p = 0; p < whistPlayers; p++) {
          if (mayHold(p, suit)) room += needed[p];
        }
        if (room == 0) return null;
        var pick = _random.nextInt(room);
        for (var p = 0; p < whistPlayers; p++) {
          if (!mayHold(p, suit)) continue;
          pick -= needed[p];
          if (pick < 0) {
            state.give(p, code);
            needed[p]--;
            break;
          }
        }
      }
    }
    return state;
  }
}

/// Karte als Zahl: Farbe mal 13 plus Stärke.
int whistCode(Card c) => c.suit.index * 13 + whistStrength(c.rank);

final List<Card> whistDeckByCode = List.unmodifiable(
  [...whistDeck]..sort((a, b) => whistCode(a) - whistCode(b)),
);

const int _allRanks = (1 << 13) - 1;

int _lowest(int mask) => (mask & -mask).bitLength - 1;
int _highest(int mask) => mask.bitLength - 1;

int _countBits(int mask) {
  var n = 0;
  for (var m = mask; m != 0; m &= m - 1) {
    n++;
  }
  return n;
}

/// Kompakter Spielstand für schnelle Simulationen: je Spieler und Farbe eine
/// Bitmaske der Stärken.
class _State {
  _State.fromView(WhistView view)
      : trump = view.trumpCard.suit.index,
        toMove = view.seat {
    for (final e in view.events) {
      switch (e) {
        case WhistPlayed(:final card):
          final code = whistCode(card);
          gone[code ~/ 13] |= 1 << code % 13;
        case WhistTrickWon(:final player):
          tricks[player % 2]++;
      }
    }
    for (final p in view.trick) {
      _addToTrick(p.player, whistCode(p.card));
    }
  }

  _State.copy(_State o)
      : trump = o.trump,
        toMove = o.toMove,
        played = o.played,
        led = o.led,
        best = o.best,
        winner = o.winner {
    hands.setAll(0, o.hands);
    gone.setAll(0, o.gone);
    tricks.setAll(0, o.tricks);
  }

  final int trump;
  int toMove;

  /// Hand von Spieler p in Farbe s an Stelle `p * 4 + s`.
  final List<int> hands = List.filled(16, 0);

  /// Schon ausgespielte Karten je Farbe.
  final List<int> gone = List.filled(4, 0);
  final List<int> tricks = List.filled(2, 0);

  /// Karten im laufenden Stich.
  int played = 0;
  int led = -1;
  int best = -1;
  int winner = -1;

  void give(int player, int code) =>
      hands[player * 4 + code ~/ 13] |= 1 << code % 13;

  void setHand(int player, List<Card> cards) {
    for (final c in cards) {
      give(player, whistCode(c));
    }
  }

  void _addToTrick(int player, int code) {
    if (played == 0) led = code ~/ 13;
    if (played == 0 || _beats(code)) {
      best = code;
      winner = player;
    }
    played++;
  }

  bool _beats(int code) =>
      code ~/ 13 == best ~/ 13 ? code > best : code ~/ 13 == trump;

  void play(int code) {
    final suit = code ~/ 13;
    final bit = 1 << code % 13;
    hands[toMove * 4 + suit] &= ~bit;
    gone[suit] |= bit;
    _addToTrick(toMove, code);
    if (played < whistPlayers) {
      toMove = (toMove + 1) % whistPlayers;
      return;
    }
    tricks[winner % 2]++;
    toMove = winner;
    played = 0;
    led = best = winner = -1;
  }

  /// Spielt die Runde zu Ende und liefert die Stiche von Paar [team].
  int finish(int team) {
    while (tricks[0] + tricks[1] < whistTricks) {
      play(ruleOfThumb());
    }
    return tricks[team];
  }

  int _hand(int suit) => hands[toMove * 4 + suit];

  /// Karten der Farbe, die weder gespielt noch auf der eigenen Hand sind.
  int _others(int suit) => _allRanks & ~gone[suit] & ~_hand(suit);

  /// Niemand hat in dieser Farbe eine höhere Karte.
  bool _isMaster(int suit, int rank) => _others(suit) >> rank == 0;

  int ruleOfThumb() {
    if (played == 0) return _lead();
    final partnerWins = winner == (toMove + 2) % whistPlayers;
    final last = played == whistPlayers - 1;
    final mine = _hand(led);
    if (mine == 0) return _cannotFollow(partnerWins, last);

    final low = led * 13 + _lowest(mine);
    // Eine andere Farbe hat schon getrumpft.
    if (best ~/ 13 != led) return low;
    final higher = mine & ~((1 << best % 13 + 1) - 1);
    if (higher == 0) return low;
    final cheapest = led * 13 + _lowest(higher);
    if (last) return partnerWins ? low : cheapest;
    final top = _highest(higher);
    if (partnerWins) {
      // Nur überbieten, wenn der Partner noch zu schlagen ist und es sich
      // lohnt.
      final gap = _others(led) & ((1 << top) - 1) >> best % 13 << best % 13;
      return _isMaster(led, best % 13) || gap & ~(1 << best % 13) == 0
          ? low
          : led * 13 + _lowestEqual(led, top);
    }
    if (_isMaster(led, top)) return led * 13 + _lowestEqual(led, top);
    // Zweite Hand niedrig, dritte Hand hoch.
    return played == 1 ? low : led * 13 + _lowestEqual(led, top);
  }

  /// Die niedrigste eigene Karte, die genauso viel wert ist wie [rank]:
  /// Dazwischen hat niemand sonst eine Karte.
  int _lowestEqual(int suit, int rank) {
    final mine = _hand(suit);
    final others = _others(suit);
    final beatsFrom = played > 0 && best ~/ 13 == suit ? best % 13 + 1 : 0;
    var result = rank;
    for (var r = rank - 1; r >= beatsFrom; r--) {
      if (others >> r & 1 == 1) break;
      if (mine >> r & 1 == 1) result = r;
    }
    return result;
  }

  int _cannotFollow(bool partnerWins, bool last) {
    final trumps = _hand(trump);
    if (led != trump && trumps != 0) {
      final safe = partnerWins &&
          (last || best ~/ 13 == trump || _isMaster(best ~/ 13, best % 13));
      if (!safe) {
        final usable =
            best ~/ 13 == trump ? trumps & ~((1 << best % 13 + 1) - 1) : trumps;
        if (usable != 0) return trump * 13 + _lowest(usable);
      }
    }
    return _discard();
  }

  /// Wirft die wertloseste Karte ab, am liebsten aus einer kurzen Farbe.
  int _discard() {
    var bestCost = 1 << 20;
    var result = -1;
    for (var s = 0; s < 4; s++) {
      final mine = _hand(s);
      if (mine == 0) continue;
      final rank = _lowest(mine);
      final cost = rank * 10 +
          _countBits(mine) +
          (s == trump ? 1000 : 0) +
          (_isMaster(s, rank) ? 200 : 0);
      if (cost < bestCost) {
        bestCost = cost;
        result = s * 13 + rank;
      }
    }
    return result;
  }

  int _lead() {
    final trumps = _hand(trump);
    final trumpCount = _countBits(trumps);
    final trumpsOut = _countBits(_others(trump));
    // Mit langem Trumpf den Gegnern die Trümpfe ziehen.
    if (trumpsOut > 0 && trumpCount >= 4 && trumpCount * 2 >= trumpsOut) {
      final top = _highest(trumps);
      return trump * 13 +
          (_isMaster(trump, top) ? _lowestEqual(trump, top) : _lowest(trumps));
    }
    // Sichere Stiche mitnehmen, kurze Farben zuerst.
    var result = -1;
    var shortest = 14;
    var longest = 0;
    var longSuit = -1;
    for (var s = 0; s < 4; s++) {
      final mine = _hand(s);
      if (s == trump || mine == 0) continue;
      final length = _countBits(mine);
      final top = _highest(mine);
      if (_isMaster(s, top) && length < shortest) {
        shortest = length;
        result = s * 13 + top;
      }
      if (length > longest) {
        longest = length;
        longSuit = s;
      }
    }
    if (result >= 0) return result;
    if (longSuit < 0) {
      final top = _highest(trumps);
      return trump * 13 + (_isMaster(trump, top) ? top : _lowest(trumps));
    }
    final mine = _hand(longSuit);
    final top = _highest(mine);
    // Von König und Dame (oder Dame und Bube) die höchste anspielen.
    final sequence = top >= 10 && _lowestEqual(longSuit, top) != top;
    return longSuit * 13 + (sequence ? top : _lowest(mine));
  }
}
