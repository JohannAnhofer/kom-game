import 'dart:math';

import 'package:card_core/card_core.dart';

import 'bits.dart';
import 'bots.dart' show whistCode, whistDeckByCode;
import 'rules.dart';
import 'solo.dart';

/// Ein Zug: ansagen, den Trumpf bestimmen oder eine Karte spielen.
sealed class SoloMove {
  const SoloMove();
  void applyTo(SoloMatch match, int seat);
}

class SoloCallMove extends SoloMove {
  const SoloCallMove(this.call);
  final SoloCall call;

  @override
  void applyTo(SoloMatch match, int seat) => match.call(seat, call);
}

class SoloTrumpMove extends SoloMove {
  const SoloTrumpMove(this.suit);
  final Suit suit;

  @override
  void applyTo(SoloMatch match, int seat) => match.nameTrump(seat, suit);
}

class SoloPlayMove extends SoloMove {
  const SoloPlayMove(this.card);
  final Card card;

  @override
  void applyTo(SoloMatch match, int seat) => match.play(seat, card);
}

/// Was ein Spieler am Tisch sehen darf. Die KI bekommt nie fremde Karten,
/// außer der offenen Hand bei der offenen Misère.
class SoloView {
  SoloView({
    required this.seat,
    required this.dealer,
    required this.turnUp,
    required this.hand,
    required this.openHand,
    required this.events,
  });

  SoloView.of(SoloMatch match, this.seat)
      : dealer = match.dealer,
        turnUp = match.board.turnUp,
        hand = match.hand(seat),
        openHand = match.openHand,
        events = match.events;

  final int seat;
  final int dealer;
  final Card turnUp;
  final List<Card> hand;
  final List<Card>? openHand;

  /// Alle Ereignisse der laufenden Runde.
  final List<SoloEvent> events;

  late final SoloBoard board =
      SoloBoard.after(dealer: dealer, turnUp: turnUp, events: events);
  late final List<Card> legal = whistLegal(hand, board.led);
}

/// Gemeinsame Schnittstelle aller KI-Stufen.
typedef SoloBot = TableBot<SoloView, SoloMove>;

/// Stufe „Leicht“: verschätzt sich beim Ansagen, sticht, wenn es geht, und
/// legt oft irgendetwas.
class SoloEasyBot extends SoloBot {
  SoloEasyBot({Random? random}) : _random = random ?? Random();

  final Random _random;

  @override
  SoloMove chooseMove(SoloView view) {
    final board = view.board;
    switch (board.step) {
      case SoloStep.call:
        return SoloCallMove(_callByHand(view, _random.nextDouble() * 3 - 1.5));
      case SoloStep.nameTrump:
        return SoloTrumpMove(_bestOwnTrump(view));
      case SoloStep.play || SoloStep.done:
        break;
    }
    if (_random.nextDouble() < 0.7) {
      return _toMove(_State.fromView(view).ruleOfThumb());
    }
    return SoloPlayMove(view.legal[_random.nextInt(view.legal.length)]);
  }
}

/// Stufe „Mittel“: zählt beim Ansagen die erwarteten Stiche und spielt nach
/// Faustregeln.
class SoloMediumBot extends SoloBot {
  @override
  SoloMove chooseMove(SoloView view) => switch (view.board.step) {
        SoloStep.call => SoloCallMove(_callByHand(view, 0)),
        SoloStep.nameTrump => SoloTrumpMove(_bestOwnTrump(view)),
        _ => _toMove(_State.fromView(view).ruleOfThumb()),
      };
}

/// Stufe „Schwer“: verteilt die unbekannten Karten immer wieder zufällig und
/// spielt jede Ansage oder Karte mit Faustregeln zu Ende.
class SoloHardBot extends SoloBot with SearchingBot<SoloView, SoloMove> {
  SoloHardBot({Random? random, this.deals = SoloSearch.defaultDeals})
      : _random = random ?? Random();

  final Random _random;
  final int deals;

  @override
  SoloSearch search(SoloView view, {Random? random}) =>
      SoloSearch(view, random: random ?? _random, deals: deals);
}

SoloMove _toMove(int code) => SoloPlayMove(whistDeckByCode[code]);

List<int> _masks(List<Card> hand) {
  final masks = List.filled(4, 0);
  for (final c in hand) {
    masks[c.suit.index] |= 1 << whistStrength(c.rank);
  }
  return masks;
}

/// Wie viele Stiche eine Hand mit [trump] ungefähr allein macht.
double _expectedTricks(List<int> masks, int trump) {
  var sum = 0.0;
  for (var s = 0; s < 4; s++) {
    final mask = masks[s];
    final length = countBits(mask);
    bool has(int rank) => mask >> rank & 1 == 1;
    if (s == trump) {
      // Ab der vierten Trumpfkarte ist fast jede ein Stich.
      sum += max(0, length - 3) * 0.95;
      if (has(12)) sum += 1;
      if (has(11)) sum += length > 1 ? 0.9 : 0.4;
      if (has(10)) sum += length > 2 ? 0.7 : 0.2;
      if (has(9) && length > 3) sum += 0.3;
    } else {
      if (has(12)) sum += 0.95;
      if (has(11)) sum += has(12) ? 0.85 : (length > 1 ? 0.6 : 0.2);
      if (has(10) && length > 2) sum += has(12) || has(11) ? 0.5 : 0.2;
      // Lange Nebenfarben bringen erst nach den Trümpfen etwas.
      if (length > 4) sum += (length - 4) * 0.5;
      if (trump >= 0) {
        final ruffs = length == 0 ? 0.8 : (length == 1 ? 0.4 : 0.0);
        if (countBits(masks[trump]) > 2) sum += ruffs;
      }
    }
  }
  return sum;
}

/// Wie gefährlich eine Hand für Misère ist: 0 heißt, dass jede Farbe unten
/// gedeckt ist.
double _danger(List<int> masks) {
  var sum = 0.0;
  for (final mask in masks) {
    // Die n-te Karte von unten sollte nicht viel höher als 2n sein.
    var allowed = 1;
    var worst = 0;
    for (var m = mask; m != 0; m &= m - 1) {
      worst = max(worst, lowestBit(m) - allowed);
      allowed += 2;
    }
    final length = countBits(mask);
    // Aus einer sehr langen Farbe kann niemand mehr übernehmen.
    sum += worst * (length == 1 ? 0.5 : 1) + max(0, length - 6) * 3;
  }
  return sum;
}

/// Der Trumpf außer dem aufgedeckten, der am meisten verspricht.
Suit _bestOwnTrump(SoloView view) {
  final masks = _masks(view.hand);
  var best = -1;
  for (var s = 0; s < 4; s++) {
    if (s == view.turnUp.suit.index) continue;
    if (best < 0 || _expectedTricks(masks, s) > _expectedTricks(masks, best)) {
      best = s;
    }
  }
  return Suit.values[best];
}

/// Die Ansage nach Faustregeln. [courage] verschiebt die Einschätzung der
/// eigenen Hand.
SoloCall _callByHand(SoloView view, double courage) {
  final masks = _masks(view.hand);
  final options = view.board.options;
  final tricks = _expectedTricks(masks, view.turnUp.suit.index) + courage;
  final own = _expectedTricks(masks, _bestOwnTrump(view).index) + courage;
  final danger = _danger(masks) - courage;
  bool fits(SoloCall call) => switch (call) {
        SoloCall.slam => _expectedTricks(masks, -1) + courage >= 12,
        SoloCall.openMisere => danger <= 0,
        SoloCall.abundanceTurned => tricks >= 8.4,
        SoloCall.abundance => own >= 8.4,
        SoloCall.misere => danger <= 4,
        SoloCall.solo => tricks >= 4.5,
        SoloCall.cop => tricks >= 2.8,
        SoloCall.prop => tricks >= 3.5,
        SoloCall.pass => true,
      };
  return options.reversed.firstWhere(fits);
}

/// Die schrittweise Suche hinter [SoloHardBot]. Lässt sich zwischen den
/// Schritten unterbrechen, damit die Oberfläche flüssig bleibt.
class SoloSearch implements MoveSearch<SoloMove> {
  SoloSearch(this.view, {Random? random, this.deals = defaultDeals})
      : _random = random ?? Random(),
        _start = _State.fromView(view) {
    final board = view.board;
    switch (board.step) {
      case SoloStep.call:
        for (final call in board.options) {
          if (call != SoloCall.pass) _totals[call.index] = 0;
        }
      case SoloStep.nameTrump:
        for (var s = 0; s < 4; s++) {
          if (s != view.turnUp.suit.index) _totals[s] = 0;
        }
      case SoloStep.play || SoloStep.done:
        for (final c in view.legal) {
          _totals[whistCode(c)] = 0;
        }
        _solid = _start.ruleOfThumb();
    }
    final known = {...view.hand, ...?view.openHand};
    Suit? led;
    for (final e in view.events) {
      switch (e) {
        case SoloPlayed(:final player, :final card):
          known.add(card);
          _needed[player]--;
          led ??= card.suit;
          if (card.suit != led) _void[player][led.index] = true;
        case SoloTrickWon():
          led = null;
        case SoloCalled() || SoloTrumpNamed():
          break;
      }
    }
    _needed[view.seat] = 0;
    if (view.openHand case final cards? when board.bidder != view.seat) {
      _needed[board.bidder!] = 0;
      for (final c in cards) {
        _start.give(board.bidder!, whistCode(c));
      }
    }
    // Die aufgedeckte Karte steckt beim Geber.
    if (known.add(view.turnUp)) {
      _needed[view.dealer]--;
      _start.give(view.dealer, whistCode(view.turnUp));
    }
    for (final c in whistDeck) {
      if (!known.contains(c)) _unseen.add(whistCode(c));
    }
  }

  static const int defaultDeals = 160;

  /// Ab welchem Vorteil die Suche von der Faustregel abweicht.
  static const double margin = 0.03;

  /// So viele Punkte muss eine Ansage im Schnitt bringen.
  static const double callMargin = 0.15;

  final SoloView view;
  final int deals;
  final Random _random;
  final _State _start;
  int _solid = -1;

  /// Summe der Bewertungen je Zug: Karten wie bei [whistCode], beim Trumpf
  /// die Farbe, beim Ansagen der Index von [SoloCall].
  final Map<int, double> _totals = {};
  final List<int> _unseen = [];
  final List<int> _needed = List.filled(whistPlayers, whistTricks);

  /// Wer welche Farbe nachweislich nicht mehr hat.
  final List<List<bool>> _void =
      List.generate(whistPlayers, (_) => List.filled(4, false));
  int _done = 0;

  @override
  bool get isDone =>
      _done >= deals ||
      _totals.isEmpty ||
      (_totals.length == 1 && view.board.step != SoloStep.call);

  /// Der beste Zug nach allen bisherigen Schritten.
  @override
  SoloMove get best {
    final step = view.board.step;
    var top = _solid;
    for (final MapEntry(key: code, value: total) in _totals.entries) {
      if (top < 0 || total > _totals[top]!) top = code;
    }
    final n = max(1, _done);
    switch (step) {
      case SoloStep.call:
        return SoloCallMove(
          top >= 0 && _totals[top]! / n > callMargin
              ? SoloCall.values[top]
              : SoloCall.pass,
        );
      case SoloStep.nameTrump:
        return SoloTrumpMove(Suit.values[top]);
      case SoloStep.play || SoloStep.done:
        final gain = (_totals[top]! - _totals[_solid]!) / n;
        return _toMove(gain > margin ? top : _solid);
    }
  }

  /// Spielt eine zufällige Verteilung mit jedem Zug durch.
  @override
  void step() {
    if (isDone) return;
    final board = view.board;
    final me = view.seat;
    final dealt = _likelyDeal();
    for (final code in _totals.keys) {
      final state = _State.copy(dealt);
      if (board.step == SoloStep.play) {
        state.act(code);
        final value = state.finish();
        _totals[code] = _totals[code]! + (board.attacks(me) ? value : -value);
        continue;
      }
      final double units;
      if (board.step == SoloStep.nameTrump) {
        state.begin(board, SoloCall.abundance, me, null, code);
        units = 1;
      } else {
        final call = SoloCall.values[code];
        final (bidder, partner) = switch (call) {
          SoloCall.cop => (board.bidder!, me),
          SoloCall.prop => (me, _likelyPartner(state)),
          _ => (me, null),
        };
        final trump = call == SoloCall.abundance
            ? _bestOwnTrump(view).index
            : call.usesTurnUp || call == SoloCall.cop
                ? view.turnUp.suit.index
                : -1;
        state.begin(board, call, bidder, partner, trump);
        units = call.units * (partner == null ? 3.0 : 1.0);
      }
      // Echte Gegner spielen gegen Misère besser als die Faustregeln, erst
      // recht, wenn sie die Hand sehen.
      final handicap = !state.misere
          ? 0.0
          : code == SoloCall.openMisere.index
              ? 0.8
              : 0.3;
      _totals[code] = _totals[code]! + units * (state.finish() - handicap);
    }
    _done++;
  }

  /// Beim Vorschlag geht am ehesten mit, wer die meisten Stiche erwartet.
  int _likelyPartner(_State state) {
    var best = -1;
    var most = -1.0;
    for (var p = 0; p < whistPlayers; p++) {
      if (p == view.seat) continue;
      if (view.board.calls[p] == SoloCall.pass && p != view.board.eldest) {
        continue;
      }
      final tricks = _expectedTricks(
        state.hands.sublist(p * 4, p * 4 + 4),
        view.turnUp.suit.index,
      );
      if (tricks > most) {
        most = tricks;
        best = p;
      }
    }
    return best;
  }

  /// Von mehreren Verteilungen die, die am besten zur Ansage passt: Wer ein
  /// Spiel ansagt, hat auch die Karten dafür.
  _State _likelyDeal() {
    final board = view.board;
    final contract = board.contract;
    if (contract == null) return _deal();
    final hidden = [
      for (var p = 0; p < whistPlayers; p++)
        if (board.attacks(p) &&
            p != view.seat &&
            !(board.isOpen && p == board.bidder))
          p,
    ];
    if (hidden.isEmpty) return _deal();
    final played = List.filled(16, 0);
    for (final e in view.events) {
      if (e is! SoloPlayed) continue;
      final code = whistCode(e.card);
      played[e.player * 4 + code ~/ 13] |= 1 << code % 13;
    }
    final trump = (board.trump ?? view.turnUp.suit).index;
    _State? best;
    var most = double.negativeInfinity;
    for (var i = 0; i < 4; i++) {
      final state = _deal();
      var fit = 0.0;
      for (final p in hidden) {
        final hand = [
          for (var s = 0; s < 4; s++)
            state.hands[p * 4 + s] | played[p * 4 + s],
        ];
        fit += contract.isMisere
            ? -_danger(hand)
            : _expectedTricks(hand, trump > 3 ? -1 : trump);
      }
      if (fit > most) {
        most = fit;
        best = state;
      }
    }
    return best!;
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
        needed[p] > 0 && !(respectVoids && _void[p][suit]);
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

/// Kompakter Spielstand für schnelle Simulationen: je Spieler und Farbe eine
/// Bitmaske der Stärken.
class _State {
  _State.fromView(SoloView view) : toMove = view.board.toMove ?? view.seat {
    final board = view.board;
    for (final c in view.hand) {
      give(view.seat, whistCode(c));
    }
    if (board.contract case final contract?) {
      misere = contract.isMisere;
      goal = contract.goal;
      _attackers = _sideOf(board.bidder, board.partner);
    }
    final suit = board.trump;
    trump = suit == null || suit == Suit.none ? -1 : suit.index;
    done = board.tricksDone;
    taken = board.attackTricks;
    for (final e in view.events) {
      if (e is SoloPlayed) _markGone(whistCode(e.card));
    }
    for (final p in board.trick) {
      _addToTrick(p.player, whistCode(p.card));
    }
  }

  _State.copy(_State o)
      : toMove = o.toMove,
        trump = o.trump,
        misere = o.misere,
        goal = o.goal,
        done = o.done,
        taken = o.taken,
        played = o.played,
        led = o.led,
        best = o.best,
        winner = o.winner,
        _attackers = o._attackers {
    hands.setAll(0, o.hands);
    gone.setAll(0, o.gone);
  }

  int toMove;

  /// −1 heißt ohne Trumpf.
  int trump = -1;
  bool misere = false;
  int goal = 0;

  /// Bitmaske der Spieler, die das Spiel gewinnen wollen.
  int _attackers = 0;

  /// Fertige Stiche und davon die der Spielerseite.
  int done = 0;
  int taken = 0;

  /// Hand von Spieler p in Farbe s an Stelle `p * 4 + s`.
  final List<int> hands = List.filled(16, 0);

  /// Schon ausgespielte Karten je Farbe.
  final List<int> gone = List.filled(4, 0);

  /// Karten im laufenden Stich.
  int played = 0;
  int led = -1;
  int best = -1;
  int winner = -1;

  static int _sideOf(int? bidder, int? partner) =>
      (bidder == null ? 0 : 1 << bidder) | (partner == null ? 0 : 1 << partner);

  /// Beginnt das Spiel [call], als wäre die Ansage schon vorbei.
  void begin(
    SoloBoard board,
    SoloCall call,
    int bidder,
    int? partner,
    int trump,
  ) {
    this.trump = trump;
    misere = call.isMisere;
    goal = call.goal;
    _attackers = _sideOf(bidder, partner);
    toMove = call == SoloCall.slam ? bidder : board.eldest;
  }

  void give(int player, int code) =>
      hands[player * 4 + code ~/ 13] |= 1 << code % 13;

  void _markGone(int code) => gone[code ~/ 13] |= 1 << code % 13;

  bool _attacks(int player) => _attackers >> player & 1 == 1;

  bool _beats(int code) =>
      code ~/ 13 == best ~/ 13 ? code > best : code ~/ 13 == trump;

  void _addToTrick(int player, int code) {
    if (played == 0) led = code ~/ 13;
    if (played == 0 || _beats(code)) {
      best = code;
      winner = player;
    }
    played++;
  }

  void act(int code) {
    hands[toMove * 4 + code ~/ 13] &= ~(1 << code % 13);
    _markGone(code);
    _addToTrick(toMove, code);
    if (played < whistPlayers) {
      toMove = (toMove + 1) % whistPlayers;
      return;
    }
    if (_attacks(winner)) taken++;
    done++;
    toMove = winner;
    played = 0;
    led = best = winner = -1;
  }

  /// Spielt bis zur Entscheidung und bewertet sie aus Sicht der Spielerseite:
  /// 1 für gewonnen, −1 für verloren. Ein kleiner Zuschlag belohnt es, wenn
  /// die Entscheidung früh fällt oder spät gegen einen.
  double finish() {
    while (true) {
      final left = whistTricks - done;
      if (misere) {
        if (taken > 0) return -1 - 0.01 * left;
        if (left == 0) return 1;
      } else {
        if (taken >= goal) return 1 + 0.01 * left;
        if (taken + left < goal) return -1 - 0.01 * left;
      }
      act(ruleOfThumb());
    }
  }

  int _hand(int suit) => hands[toMove * 4 + suit];

  /// Karten der Farbe, die weder gespielt noch auf der eigenen Hand sind.
  int _others(int suit) => allRanks & ~gone[suit] & ~_hand(suit);

  /// Niemand sonst hat in dieser Farbe eine höhere Karte.
  bool _isMaster(int suit, int rank) => _others(suit) >> rank == 0;

  /// Ob nach dem Spieler am Zug noch ein Gegner legt.
  bool get _enemyFollows {
    final side = _attacks(toMove);
    for (var i = 1; i < whistPlayers - played; i++) {
      if (_attacks((toMove + i) % whistPlayers) != side) return true;
    }
    return false;
  }

  int ruleOfThumb() {
    if (misere) return _attacks(toMove) ? _avoid() : _force();
    if (played == 0) return _lead();
    final friendWins = _attacks(winner) == _attacks(toMove);
    final mine = _hand(led);
    if (mine == 0) return _cannotFollow(friendWins);

    final low = led * 13 + lowestBit(mine);
    // Eine andere Farbe hat schon getrumpft.
    if (best ~/ 13 != led) return low;
    final higher = mine & ~((1 << best % 13 + 1) - 1);
    if (higher == 0) return low;
    if (!_enemyFollows) {
      return friendWins ? low : led * 13 + lowestBit(higher);
    }
    final top = highestBit(higher);
    if (friendWins) {
      // Einen guten Stich der eigenen Seite nicht überbieten.
      return best % 13 >= 9 || top < 9
          ? low
          : led * 13 + _lowestEqual(led, top);
    }
    if (_isMaster(led, top)) return led * 13 + _lowestEqual(led, top);
    // Zweite Hand niedrig, dritte Hand hoch.
    return played == 1 ? low : led * 13 + _lowestEqual(led, top);
  }

  /// Die niedrigste eigene Karte, die genauso viel wert ist wie [rank].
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

  int _cannotFollow(bool friendWins) {
    final trumps = trump < 0 ? 0 : _hand(trump);
    if (led != trump && trumps != 0) {
      final safe = friendWins &&
          (!_enemyFollows ||
              best ~/ 13 == trump ||
              _isMaster(best ~/ 13, best % 13));
      if (!safe) {
        final usable =
            best ~/ 13 == trump ? trumps & ~((1 << best % 13 + 1) - 1) : trumps;
        if (usable != 0) return trump * 13 + lowestBit(usable);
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
      final rank = lowestBit(mine);
      final cost = rank * 10 +
          countBits(mine) +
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
    if (trump >= 0 && _attacks(toMove)) {
      final trumps = _hand(trump);
      final count = countBits(trumps);
      final out = countBits(_others(trump));
      // Mit langem Trumpf den Gegnern die Trümpfe ziehen.
      if (out > 0 && count >= 4 && count * 2 >= out) {
        final top = highestBit(trumps);
        return trump * 13 +
            (_isMaster(trump, top) || top >= 9
                ? _lowestEqual(trump, top)
                : lowestBit(trumps));
      }
    }
    // Sichere Stiche mitnehmen, kurze Farben zuerst.
    var result = -1;
    var shortest = 14;
    var longest = 0;
    var longSuit = -1;
    for (var s = 0; s < 4; s++) {
      final mine = _hand(s);
      if (s == trump || mine == 0) continue;
      final length = countBits(mine);
      final top = highestBit(mine);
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
      final trumps = _hand(trump);
      final top = highestBit(trumps);
      return trump * 13 + (_isMaster(trump, top) ? top : lowestBit(trumps));
    }
    final mine = _hand(longSuit);
    final top = highestBit(mine);
    // Von König und Dame (oder Dame und Bube) die höchste anspielen.
    final sequence = top >= 10 && _lowestEqual(longSuit, top) != top;
    return longSuit * 13 + (sequence ? top : lowestBit(mine));
  }

  /// Misère: möglichst hoch unter dem Stich bleiben.
  int _avoid() {
    if (played == 0) {
      var result = -1;
      var least = 1 << 20;
      for (var s = 0; s < 4; s++) {
        final mine = _hand(s);
        if (mine == 0) continue;
        final rank = lowestBit(mine);
        // Je mehr andere darüber liegen, desto sicherer.
        final risk = 20 - countBits(_others(s) >> rank);
        if (risk < least) {
          least = risk;
          result = s * 13 + rank;
        }
      }
      return result;
    }
    final mine = _hand(led);
    if (mine != 0) {
      if (best ~/ 13 != led) return led * 13 + highestBit(mine);
      final below = mine & ((1 << best % 13) - 1);
      return led * 13 + (below != 0 ? highestBit(below) : lowestBit(mine));
    }
    // Die gefährlichste Karte abwerfen: hoch und ohne Deckung darunter.
    var result = -1;
    var most = -1;
    for (var s = 0; s < 4; s++) {
      final own = _hand(s);
      if (own == 0 || _others(s) == 0) continue;
      final danger =
          highestBit(own) * 4 + lowestBit(own) * 3 - countBits(own) * 2 + 20;
      if (danger > most) {
        most = danger;
        result = s * 13 + highestBit(own);
      }
    }
    return result >= 0 ? result : _discard();
  }

  /// Gegen Misère: dem Spieler den Stich lassen.
  int _force() {
    if (played == 0) {
      // Niedrig anspielen, am liebsten eine Farbe, in der noch viel höhere
      // Karten draußen sind, aber wenige niedrigere.
      var result = -1;
      var least = 1 << 20;
      for (var s = 0; s < 4; s++) {
        final mine = _hand(s);
        if (mine == 0) continue;
        final rank = lowestBit(mine);
        final others = _others(s);
        final cost = countBits(others & ((1 << rank) - 1)) * 10 +
            (others == 0 ? 500 : 0) +
            countBits(mine);
        if (cost < least) {
          least = cost;
          result = s * 13 + rank;
        }
      }
      return result;
    }
    final bidderPlayed = _bidderHasPlayed;
    final mine = _hand(led);
    if (mine == 0) {
      // Hohe Karten kurzer Farben loswerden.
      var result = -1;
      var most = -1;
      for (var s = 0; s < 4; s++) {
        final own = _hand(s);
        if (own == 0) continue;
        final value = highestBit(own) * 4 - countBits(own) * 3 + 40;
        if (value > most) {
          most = value;
          result = s * 13 + highestBit(own);
        }
      }
      return result;
    }
    final below = mine & ((1 << best % 13) - 1);
    if (bidderPlayed && _attacks(winner)) {
      return led * 13 + (below != 0 ? highestBit(below) : highestBit(mine));
    }
    if (bidderPlayed) return led * 13 + highestBit(mine);
    // Der Spieler kommt noch: unter dem Stich bleiben, damit er drüber muss.
    return led * 13 + (below != 0 ? highestBit(below) : lowestBit(mine));
  }

  bool get _bidderHasPlayed {
    for (var i = 1; i <= played; i++) {
      if (_attacks((toMove - i) % whistPlayers)) return true;
    }
    return false;
  }
}
