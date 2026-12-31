import 'dart:math';

import 'package:card_core/card_core.dart';

import 'rules.dart';

/// Ein Ereignis im Verlauf einer Runde.
sealed class WhistEvent {
  const WhistEvent(this.player);
  final int player;
}

class WhistPlayed extends WhistEvent {
  const WhistPlayed(super.player, this.card);
  final Card card;
}

class WhistTrickWon extends WhistEvent {
  const WhistTrickWon(super.player);
}

/// Die Karten des laufenden Stichs in [events].
List<WhistPlayed> whistCurrentTrick(List<WhistEvent> events) {
  final start = events.lastIndexWhere((e) => e is WhistTrickWon) + 1;
  return events.skip(start).cast<WhistPlayed>().toList();
}

/// Eine Partie Whist über mehrere Runden, mit [WhistRules.rubber] auch mehrere
/// Partien nacheinander.
///
/// Plätze sind 0 bis 3 im Uhrzeigersinn. 0 und 2 bilden Paar 0, 1 und 3
/// Paar 1.
class WhistMatch implements CardMatch {
  WhistMatch({
    this.rules = const WhistRules(),
    int firstDealer = 0,
    Random? random,
  })  : _random = random ?? Random(),
        _dealer = (firstDealer + whistPlayers - 1) % whistPlayers;

  /// Setzt eine Partie nach [completedRounds] Runden fort. Danach geht es mit
  /// [startNextRound] weiter.
  factory WhistMatch.resume({
    required WhistRules rules,
    required int completedRounds,
    required int lastDealer,
    required List<int> scores,
    List<int> games = const [0, 0],
    Random? random,
  }) {
    if (completedRounds < 1) {
      throw ArgumentError.value(completedRounds, 'completedRounds');
    }
    if (lastDealer < 0 || lastDealer >= whistPlayers) {
      throw ArgumentError.value(lastDealer, 'lastDealer');
    }
    if (scores.length != 2 || scores.any((s) => s < 0 || s >= rules.target)) {
      throw ArgumentError.value(scores, 'scores');
    }
    final mostGames = rules.rubber ? whistRubberGames - 1 : 0;
    if (games.length != 2 || games.any((g) => g < 0 || g > mostGames)) {
      throw ArgumentError.value(games, 'games');
    }
    final match = WhistMatch(rules: rules, random: random)
      .._dealer = lastDealer
      ..roundNumber = completedRounds;
    match.scores.setAll(0, scores);
    match.games.setAll(0, games);
    return match;
  }

  final WhistRules rules;
  final Random _random;

  /// Punkte je Paar in der laufenden Partie. Nach einer gewonnenen Partie
  /// bleiben sie bis zum nächsten Austeilen stehen.
  final List<int> scores = [0, 0];

  /// Gewonnene Partien je Paar.
  final List<int> games = [0, 0];

  /// Stiche je Paar in dieser Runde.
  final List<int> tricks = [0, 0];

  /// Punkte für Honneurs je Paar in der letzten abgeschlossenen Runde.
  final List<int> honourPoints = [0, 0];

  /// Ausgeteilte Honneurs je Paar.
  final List<int> _honours = [0, 0];

  @override
  int roundNumber = 0;
  @override
  MatchPhase phase = MatchPhase.roundOver;

  int _dealer;
  int get dealer => _dealer;

  /// Die letzte ausgeteilte Karte. Sie gehört dem Geber.
  late Card trumpCard;
  Suit get trump => trumpCard.suit;

  int _toMove = 0;
  @override
  int? get toMove => phase == MatchPhase.playing ? _toMove : null;

  List<List<Card>> _hands = const [];
  final List<WhistEvent> _events = [];

  List<Card> hand(int player) => List.unmodifiable(_hands[player]);
  @override
  List<WhistEvent> get events => List.unmodifiable(_events);
  List<WhistPlayed> get trick => whistCurrentTrick(_events);

  /// Teilt reihum aus, links vom Geber beginnend. Der nächste Geber sitzt
  /// links vom letzten.
  @override
  void startNextRound() {
    if (phase != MatchPhase.roundOver) throw StateError('Runde läuft noch');
    deal(shuffled(whistDeck, _random));
  }

  /// Wie [startNextRound], aber mit vorgegebenem Stapel [deck].
  void deal(List<Card> deck) {
    if (_isWon) scores.fillRange(0, 2, 0);
    roundNumber++;
    _dealer = (_dealer + 1) % whistPlayers;
    _hands = List.generate(whistPlayers, (_) => []);
    for (final (i, c) in deck.indexed) {
      _hands[(_dealer + 1 + i) % whistPlayers].add(c);
    }
    trumpCard = deck.last;
    tricks.fillRange(0, 2, 0);
    honourPoints.fillRange(0, 2, 0);
    for (var team = 0; team < 2; team++) {
      _honours[team] = [..._hands[team], ..._hands[team + 2]]
          .where((c) => isWhistHonour(c, trump))
          .length;
    }
    _events.clear();
    _toMove = (_dealer + 1) % whistPlayers;
    phase = MatchPhase.playing;
  }

  List<Card> legalCards() => phase == MatchPhase.playing
      ? whistLegal(_hands[_toMove], trick.firstOrNull?.card.suit)
      : const [];

  void play(int player, Card card) {
    if (phase != MatchPhase.playing) {
      throw IllegalMoveException('Die Runde ist vorbei');
    }
    if (player != _toMove) {
      throw IllegalMoveException('Spieler $player ist nicht am Zug');
    }
    if (!_hands[player].contains(card)) {
      throw IllegalMoveException('Karte $card ist nicht auf der Hand');
    }
    if (!legalCards().contains(card)) {
      throw IllegalMoveException('$card bedient die Farbe nicht');
    }
    _hands[player].remove(card);
    _events.add(WhistPlayed(player, card));
    final cards = trick;
    if (cards.length < whistPlayers) {
      _toMove = (player + 1) % whistPlayers;
      return;
    }
    final best = whistWinner([for (final p in cards) p.card], trump);
    final winner = cards[best].player;
    _events.add(WhistTrickWon(winner));
    tricks[winner % 2]++;
    _toMove = winner;
    if (_hands[winner].isEmpty) _endRound();
  }

  bool get _isWon => scores.any((s) => s >= rules.target);

  void _endRound() {
    // Wem nur noch ein Punkt fehlt, der muss ihn mit Stichen holen.
    final mayScoreHonours = [for (final s in scores) s < rules.target - 1];
    for (var team = 0; team < 2; team++) {
      scores[team] += whistPoints(tricks[team]);
    }
    // Stiche zählen vor Honneurs: Ist die Partie damit schon gewonnen, gehen
    // die Gegner leer aus. Honneurs hat nur ein Paar, deshalb gibt es kein
    // Unentschieden.
    if (rules.honours && !_isWon) {
      for (var team = 0; team < 2; team++) {
        if (!mayScoreHonours[team]) continue;
        honourPoints[team] = whistHonourPoints(_honours[team]);
        scores[team] += honourPoints[team];
      }
    }
    phase = MatchPhase.roundOver;
    if (!_isWon) return;
    final winner = scores[0] >= rules.target ? 0 : 1;
    games[winner]++;
    if (!rules.rubber || games[winner] == whistRubberGames) {
      phase = MatchPhase.matchOver;
    }
  }
}
