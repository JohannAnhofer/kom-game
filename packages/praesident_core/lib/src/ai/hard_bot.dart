import 'dart:math';

import 'package:card_core/card_core.dart';

import '../combination.dart';
import '../match.dart';
import 'bot.dart';

/// Stufe „Schwer“: Monte-Carlo-Simulation.
///
/// Verteilt die unbekannten Karten immer wieder zufällig auf die Gegner,
/// spielt jeden möglichen Zug mit einfachen Faustregeln zu Ende
/// und wählt den Zug mit der besten durchschnittlichen Platzierung. Der Bot
/// kennt dabei nur, was in [PlayerView] steht: seine Hand, die gelegten
/// Karten und die Kartenzahl der Gegner.
class HardBot extends Bot with SearchingBot<PlayerView, BotMove> {
  HardBot({Random? random, this.deals = MonteCarloSearch.defaultDeals})
      : _random = random ?? Random();

  final Random _random;

  /// Wie viele Kartenverteilungen je Zug höchstens durchgespielt werden.
  final int deals;

  @override
  String get name => 'Schwer';

  @override
  MonteCarloSearch search(PlayerView view, {Random? random}) =>
      MonteCarloSearch(view, random: random ?? _random, deals: deals);

  @override
  List<Card> chooseReturnCards(List<Card> hand, int count) =>
      weakestReturnCards(hand, count);
}

/// Die schrittweise Suche hinter [HardBot].
///
/// Jeder [step] spielt eine zufällige Kartenverteilung mit allen noch
/// aussichtsreichen Zügen durch. So kann die Oberfläche zwischendurch
/// zeichnen oder die Suche nach einer Zeitgrenze mit [best] beenden.
class MonteCarloSearch implements MoveSearch<BotMove> {
  MonteCarloSearch(this.view, {Random? random, this.deals = defaultDeals})
      : _random = random ?? Random() {
    _candidates = [
      for (final play in view.sensiblePlays) _Candidate(play),
      if (view.canPass || view.legalPlays.isEmpty) _Candidate(null),
    ];
    final own = _countRanks(view.hand);
    final played = _countRanks(view.playedCards);
    for (var r = 0; r < _ranks; r++) {
      final total = view.settings.packs * (r == _joker ? jokersPerPack : 4);
      for (var i = own[r] + played[r]; i < total; i++) {
        _unseen.add(r);
      }
    }
    _own = own;
    _solid = _solidCandidate();
    final titles = titlesForPlayerCount(view.handSizes.length);
    // Punkte der Wertung, dazu ein kleiner Anreiz für jeden besseren Platz:
    // auch zwischen den beiden letzten Plätzen lohnt sich der Unterschied.
    _placeValue = [
      for (var i = 0; i < titles.length; i++)
        titles[i].points + (titles.length - 1 - i) / titles.length,
    ];
  }

  static const int defaultDeals = 400;

  /// Ab welchem Vorteil (in Punkten je Runde) die Suche von der Faustregel
  /// abweicht.
  static const double margin = 0.2;

  final PlayerView view;
  final int deals;
  final Random _random;
  late List<_Candidate> _candidates;
  late final _Candidate _solid;
  late final List<int> _own;
  late final List<double> _placeValue;
  final List<int> _unseen = [];
  int _dealsDone = 0;

  @override
  bool get isDone => _candidates.length <= 1 || _dealsDone >= deals;

  /// Der bisher beste Zug.
  ///
  /// Weicht nur vom soliden Zug der Faustregeln ab, wenn die Simulation einen
  /// deutlichen Vorteil zeigt. Sonst jagen mehrere „Schwer“-Gegner an einem
  /// Tisch demselben kleinen Vorteil nach und schwächen sich gegenseitig.
  @override
  BotMove get best {
    final top = _ranked().first;
    final gain = (top.total - _solid.total) / max(1, _dealsDone);
    final play = (gain >= margin ? top : _solid).play;
    return play == null ? const BotMove.pass() : BotMove.play(play.cards);
  }

  List<_Candidate> _ranked() =>
      [..._candidates]..sort((a, b) => b.total.compareTo(a.total));

  /// Spielt eine zufällige Kartenverteilung mit jedem Zug durch.
  @override
  void step() {
    if (isDone) return;
    _unseen.shuffle(_random);
    final hands = <List<int>>[];
    var next = 0;
    for (var p = 0; p < view.handSizes.length; p++) {
      if (p == view.seat) {
        hands.add(_own);
        continue;
      }
      final hand = List.filled(_ranks, 0);
      for (var i = 0; i < view.handSizes[p]; i++) {
        hand[_unseen[next++]]++;
      }
      hands.add(hand);
    }
    // Menschen spielen verschieden mutig, deshalb bekommt jeder Spieler pro
    // Verteilung eine eigene, zufällig gewählte Spielweise.
    final styles = [
      for (var p = 0; p < hands.length; p++) _Style.random(_random),
    ];
    for (final c in _candidates) {
      final playout = _Playout(view, hands, styles, _random)..apply(c.play);
      c.total += _placeValue[playout.placeOf(view.seat)];
    }
    _dealsDone++;
    // Schwache Züge früh aussortieren, damit die Rechenzeit in die
    // Entscheidung zwischen den guten fließt.
    if (_dealsDone == deals ~/ 10) _keepBest((_candidates.length + 1) ~/ 2);
    if (_dealsDone == deals ~/ 3) _keepBest(4);
  }

  void _keepBest(int count) {
    if (_candidates.length <= count) return;
    _candidates = _ranked().take(count).toList();
    if (!_candidates.contains(_solid)) _candidates.add(_solid);
  }

  /// Der Zug nach Faustregel: die niedrigste Kombination, die keine Gruppe
  /// aufbricht. Joker und Gruppen spart er bis zur Endphase auf.
  _Candidate _solidCandidate() {
    final endgame =
        view.hand.length <= _endgame || view.smallestOpponentHand <= _endgame;
    var best = _candidates.last;
    var bestCost = view.canPass ? (endgame ? 1000 : 125) : 1000;
    for (final c in _candidates) {
      final play = c.play;
      if (play == null) continue;
      if (play.size == view.hand.length) return c;
      final rank = play.rank.index;
      final intact = play.size == _own[rank] && play.jokerCount == 0;
      final joker = play.rank == Rank.joker;
      final cost = rank * 10 +
          (intact ? 0 : 150) +
          (joker || play.jokerCount > 0 ? 150 : 0);
      if (cost < bestCost) {
        bestCost = cost;
        best = c;
      }
    }
    return best;
  }
}

final int _ranks = Rank.values.length;
final int _joker = Rank.joker.index;
final int _two = Rank.two.index;

/// Ab dieser Kartenzahl gilt das Spiel als Endphase (wie bei „Mittel“).
const int _endgame = 5;

List<int> _countRanks(Iterable<Card> cards) {
  final counts = List.filled(_ranks, 0);
  for (final c in cards) {
    counts[c.rank.index]++;
  }
  return counts;
}

/// Wie bereitwillig ein simulierter Spieler vor der Endphase Karten legt,
/// die ein vorsichtiger Spieler aufsparen würde (0 = nie, 1 = immer).
///
/// Die Bereiche liegen um eine Spielweise, die sich im Turnier vieler
/// Varianten gegeneinander als schwer auszunutzen erwiesen hat.
class _Style {
  _Style.random(Random random)
      : breaksGroup = random.nextDouble() * 0.3,
        playsTwo = 0.5 + random.nextDouble() * 0.5,
        playsJoker = random.nextDouble() * 0.7;

  final double breaksGroup;
  final double playsTwo;
  final double playsJoker;
}

class _Candidate {
  _Candidate(this.play);

  /// `null` steht für Passen.
  final Combination? play;
  double total = 0;
}

/// Schnelle Simulation einer Runde. Zählt nur Karten je Rang, weil Farben
/// keine Rolle spielen; der Ablauf entspricht `RoundState`.
class _Playout {
  _Playout(PlayerView view, List<List<int>> hands, this._styles, this._random)
      : _hands = [for (final h in hands) List.of(h)],
        _sizes = List.of(view.handSizes),
        _passed = List.of(view.passed),
        _acted = List.of(view.acted),
        _oneTurn = view.settings.oneTurnPerTrick,
        _passIsFinal = view.settings.passIsFinal,
        _wild = view.settings.jokersAreWild,
        _toMove = view.seat,
        _rank = view.current?.rank.index ?? -1,
        _size = view.current?.size ?? 0,
        _last = view.lastPlayer ?? -1,
        _passes = view.consecutivePasses {
    for (final s in _sizes) {
      if (s > 0) _active++;
    }
    _finished = _sizes.length - _active;
  }

  final List<_Style> _styles;
  final Random _random;
  final List<List<int>> _hands;
  final List<int> _sizes;
  final List<bool> _passed;
  final List<bool> _acted;
  final bool _oneTurn;
  final bool _passIsFinal;
  final bool _wild;
  int _toMove;
  int _rank;

  /// Größe der zu schlagenden Kombination, 0 beim Anspielen.
  int _size;
  int _last;
  int _passes;
  int _active = 0;
  late int _finished;

  /// Spielt den ersten Zug.
  void apply(Combination? play) {
    if (play == null) {
      _pass();
    } else {
      _play(play.rank.index, play.size,
          play.rank.index == _joker ? 0 : play.jokerCount);
    }
  }

  /// Spielt weiter, bis [seat] fertig ist, und liefert dessen Platz.
  int placeOf(int seat) {
    while (_sizes[seat] > 0) {
      if (_active == 1) return _finished;
      _move();
    }
    return _seatPlace(seat);
  }

  int _seatPlace(int seat) => _places[seat]!;
  final Map<int, int> _places = {};

  void _move() {
    final hand = _hands[_toMove];
    final left = _sizes[_toMove];

    // Alles auf einmal loswerden, auch mit Jokern als Platzhalter.
    if (_size == 0 || _size == left) {
      var top = _joker;
      for (var r = 0; r < _joker; r++) {
        if (hand[r] > 0) {
          top = r;
          break;
        }
      }
      final jokers = top == _joker ? 0 : hand[_joker];
      if (hand[top] + jokers == left && top > _rank && (jokers == 0 || _wild)) {
        _play(top, left, jokers);
        return;
      }
      // Erst die Joker, dann als neuer Anspieler die letzte Gruppe.
      if (_size == 0 && jokers > 0 && hand[top] + jokers == left) {
        _play(_joker, jokers, 0);
        return;
      }
    }

    if (_size == 0) {
      for (var r = 0; r < _ranks; r++) {
        if (hand[r] > 0) {
          _play(r, hand[r], 0);
          return;
        }
      }
    }

    var bestRank = -1;
    var bestCost = 1 << 30;
    var breaksGroup = false;
    final endgame = left <= _endgame || _opponentNearlyDone();
    for (var r = _rank + 1; r < _ranks; r++) {
      if (hand[r] < _size) continue;
      final breaks = hand[r] != _size;
      final strong = r >= _two;
      final cost =
          r * 10 + (breaks ? 60 : 0) + (strong ? (endgame ? 40 : 400) : 0);
      if (cost < bestCost) {
        bestCost = cost;
        bestRank = r;
        breaksGroup = breaks;
      }
    }
    final style = _styles[_toMove];
    final willingness = bestRank == _joker
        ? style.playsJoker
        : bestRank == _two
            ? style.playsTwo
            : breaksGroup
                ? style.breaksGroup
                : 1.0;
    if (bestRank < 0 || (!endgame && _random.nextDouble() >= willingness)) {
      _pass();
    } else {
      _play(bestRank, _size, 0);
    }
  }

  bool _opponentNearlyDone() {
    for (var p = 0; p < _sizes.length; p++) {
      if (p != _toMove && _sizes[p] > 0 && _sizes[p] <= _endgame) return true;
    }
    return false;
  }

  void _play(int rank, int size, int jokers) {
    final p = _toMove;
    _hands[p][rank] -= size - jokers;
    _hands[p][_joker] -= jokers;
    _sizes[p] -= size;
    _rank = rank;
    _size = size;
    _last = p;
    _acted[p] = true;
    _passes = 0;
    if (_sizes[p] == 0) {
      _places[p] = _finished++;
      _active--;
      if (_active <= 1) return;
    }
    _advance();
  }

  void _pass() {
    _passed[_toMove] = true;
    _acted[_toMove] = true;
    _passes++;
    _advance();
  }

  void _advance() {
    if (_trickIsOver()) {
      _rank = -1;
      _size = 0;
      _passes = 0;
      _passed.fillRange(0, _passed.length, false);
      _acted.fillRange(0, _acted.length, false);
      _toMove = _last;
      if (_sizes[_last] > 0) return;
    }
    do {
      _toMove = (_toMove + 1) % _sizes.length;
    } while (_sizes[_toMove] == 0 || (_passIsFinal && _passed[_toMove]));
  }

  bool _trickIsOver() {
    if (_rank == _joker) return true;
    if (_oneTurn) {
      for (var p = 0; p < _sizes.length; p++) {
        if (_sizes[p] > 0 && !_acted[p]) return false;
      }
      return true;
    }
    if (!_passIsFinal) {
      return _passes >= _active - (_sizes[_last] > 0 ? 1 : 0);
    }
    for (var p = 0; p < _sizes.length; p++) {
      if (p != _last && _sizes[p] > 0 && !_passed[p]) return false;
    }
    return true;
  }
}
