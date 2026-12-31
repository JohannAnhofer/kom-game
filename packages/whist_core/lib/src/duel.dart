import 'dart:math';

import 'package:card_core/card_core.dart';

import 'rules.dart';

const int duelPlayers = 2;

/// Ein Ereignis beim Whist zu zweit.
sealed class DuelEvent {
  const DuelEvent(this.player);
  final int player;
}

class DuelPlayed extends DuelEvent {
  const DuelPlayed(super.player, this.card);
  final Card card;
}

class DuelTrickWon extends DuelEvent {
  const DuelTrickWon(super.player);
}

/// [player] hat den Stich gemacht und nimmt die offene Karte vom Stapel, der
/// andere die verdeckte darunter.
class DuelDrew extends DuelEvent {
  const DuelDrew(super.player, {required this.hidden, required this.next});

  /// Die verdeckte Karte; `null`, wenn der Betrachter sie nicht sehen darf.
  final Card? hidden;

  /// Die danach aufgedeckte Karte; `null`, wenn der Stapel leer ist.
  final Card? next;
}

/// Der offene Stand einer Runde: alles, was beide Spieler sehen. Entsteht aus
/// den Ereignissen, auf jedem Gerät gleich.
class DuelBoard {
  DuelBoard(this.trumpCard) : open = trumpCard;

  /// Der Stand nach [events].
  factory DuelBoard.after(Card trumpCard, Iterable<DuelEvent> events) =>
      events.fold(DuelBoard(trumpCard), (board, e) => board..apply(e));

  /// Die erste aufgedeckte Karte. Ihre Farbe bleibt die ganze Runde Trumpf.
  final Card trumpCard;
  Suit get trump => trumpCard.suit;

  /// Die offene Karte auf dem Stapel, um die gespielt wird.
  Card? open;

  /// Karten im Stapel samt der offenen.
  int stock = whistDeck.length - duelPlayers * whistTricks;

  /// Der laufende Stich.
  final List<DuelPlayed> trick = [];

  /// Gewertete Stiche. Solange der Stapel reicht, zählen sie nicht.
  final List<int> tricks = [0, 0];

  bool get counts => stock == 0;
  bool get isOver => tricks[0] + tricks[1] == whistTricks;

  void apply(DuelEvent event) {
    switch (event) {
      case DuelPlayed():
        trick.add(event);
      case DuelTrickWon(:final player):
        trick.clear();
        if (counts) tricks[player]++;
      case DuelDrew(:final next):
        stock -= 2;
        open = next;
    }
  }
}

/// Eine Partie Whist zu zweit (German Whist).
///
/// In den ersten 13 Stichen geht es nur um die Karten vom Stapel, gewertet
/// werden die letzten 13.
class DuelMatch implements CardMatch {
  DuelMatch({
    this.rules = const WhistRules(),
    int firstDealer = 0,
    Random? random,
  })  : _random = random ?? Random(),
        _dealer = 1 - firstDealer;

  /// Setzt eine Partie nach [completedRounds] Runden fort. Danach geht es mit
  /// [startNextRound] weiter.
  factory DuelMatch.resume({
    required WhistRules rules,
    required int completedRounds,
    required int lastDealer,
    required List<int> scores,
    Random? random,
  }) {
    if (completedRounds < 1) {
      throw ArgumentError.value(completedRounds, 'completedRounds');
    }
    if (lastDealer < 0 || lastDealer >= duelPlayers) {
      throw ArgumentError.value(lastDealer, 'lastDealer');
    }
    if (scores.length != duelPlayers ||
        scores.any((s) => s < 0 || s >= rules.target)) {
      throw ArgumentError.value(scores, 'scores');
    }
    final match = DuelMatch(rules: rules, random: random)
      .._dealer = lastDealer
      ..roundNumber = completedRounds;
    match.scores.setAll(0, scores);
    return match;
  }

  final WhistRules rules;
  final Random _random;
  final List<int> scores = [0, 0];
  @override
  int roundNumber = 0;
  @override
  MatchPhase phase = MatchPhase.roundOver;

  int _dealer;
  int get dealer => _dealer;

  late DuelBoard board;
  int _toMove = 0;
  @override
  int? get toMove => phase == MatchPhase.playing ? _toMove : null;

  List<List<Card>> _hands = const [];

  /// Der Stapel ohne die offene Karte, die nächste zuerst.
  List<Card> _stock = const [];
  final List<DuelEvent> _events = [];

  List<Card> hand(int player) => List.unmodifiable(_hands[player]);
  @override
  List<DuelEvent> get events => List.unmodifiable(_events);

  /// Die Ereignisse, wie [player] sie sehen darf. Was der andere verdeckt
  /// zieht, bleibt bis zum Ende der Runde geheim, vor Zuschauern
  /// ([duelPlayers]) alles verdeckt Gezogene.
  List<DuelEvent> eventsFor(int player) => [
        for (final e in _events)
          e is DuelDrew &&
                  (e.player == player || player == duelPlayers) &&
                  phase == MatchPhase.playing
              ? DuelDrew(e.player, hidden: null, next: e.next)
              : e,
      ];

  @override
  void startNextRound() {
    if (phase != MatchPhase.roundOver) throw StateError('Runde läuft noch');
    deal(shuffled(whistDeck, _random));
  }

  /// Wie [startNextRound], aber mit vorgegebenem Stapel [deck]: abwechselnd je
  /// 13 Karten, der andere zuerst, dann die offene Karte und der Rest.
  void deal(List<Card> deck) {
    roundNumber++;
    _dealer = 1 - _dealer;
    _hands = [[], []];
    const dealt = duelPlayers * whistTricks;
    for (var i = 0; i < dealt; i++) {
      _hands[(_dealer + 1 + i) % duelPlayers].add(deck[i]);
    }
    board = DuelBoard(deck[dealt]);
    _stock = deck.sublist(dealt + 1);
    _events.clear();
    _toMove = 1 - _dealer;
    phase = MatchPhase.playing;
  }

  List<Card> legalCards() => phase == MatchPhase.playing
      ? whistLegal(_hands[_toMove], board.trick.firstOrNull?.card.suit)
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
    final led = board.trick.firstOrNull;
    _hands[player].remove(card);
    _add(DuelPlayed(player, card));
    if (led == null) {
      _toMove = 1 - player;
      return;
    }
    final winner =
        whistBeats(card, led.card, board.trump) ? player : led.player;
    _add(DuelTrickWon(winner));
    _toMove = winner;
    if (board.stock > 0) {
      _draw(winner);
    } else if (board.isOver) {
      _endRound();
    }
  }

  void _add(DuelEvent event) {
    _events.add(event);
    board.apply(event);
  }

  void _draw(int winner) {
    final hidden = _stock.removeAt(0);
    _hands[winner].add(board.open!);
    _hands[1 - winner].add(hidden);
    final next = _stock.isEmpty ? null : _stock.removeAt(0);
    _add(DuelDrew(winner, hidden: hidden, next: next));
  }

  void _endRound() {
    for (var p = 0; p < duelPlayers; p++) {
      scores[p] += whistPoints(board.tricks[p]);
    }
    // Je Runde punktet nur einer, deshalb gibt es kein Unentschieden.
    phase = scores.any((s) => s >= rules.target)
        ? MatchPhase.matchOver
        : MatchPhase.roundOver;
  }
}
