import 'dart:math';

import 'package:card_core/card_core.dart';

import 'board.dart';
import 'rules.dart';

enum SchnapsenPhase { playing, roundOver, matchOver }

/// Eine Partie Schnapsen zu zweit bis [schnapsenTarget] Punkte.
///
/// Wer glaubt, 66 Augen zu haben, muss es selbst melden. Sonst läuft die Runde
/// bis zum letzten Stich. Wer König oder Dame anspielt und das Paar hat, sagt
/// es damit an.
class SchnapsenMatch {
  SchnapsenMatch({int firstDealer = 0, Random? random})
      : _random = random ?? Random(),
        _dealer = 1 - firstDealer;

  /// Setzt eine Partie nach [completedRounds] Runden fort. Danach geht es mit
  /// [startNextRound] weiter.
  factory SchnapsenMatch.resume({
    required int completedRounds,
    required int lastDealer,
    required List<int> scores,
    Random? random,
  }) {
    if (completedRounds < 1) {
      throw ArgumentError.value(completedRounds, 'completedRounds');
    }
    if (lastDealer < 0 || lastDealer >= schnapsenPlayers) {
      throw ArgumentError.value(lastDealer, 'lastDealer');
    }
    if (scores.length != schnapsenPlayers ||
        scores.any((s) => s < 0 || s >= schnapsenTarget)) {
      throw ArgumentError.value(scores, 'scores');
    }
    final match = SchnapsenMatch(random: random)
      .._dealer = lastDealer
      ..roundNumber = completedRounds;
    match.scores.setAll(0, scores);
    return match;
  }

  final Random _random;
  final List<int> scores = [0, 0];
  int roundNumber = 0;
  SchnapsenPhase phase = SchnapsenPhase.roundOver;

  int _dealer;
  int get dealer => _dealer;

  /// Die beim Austeilen aufgedeckte Trumpfkarte.
  late Card turnUp;
  late SchnapsenBoard board;

  int _toMove = 0;
  int? get toMove => phase == SchnapsenPhase.playing ? _toMove : null;

  List<List<Card>> _hands = const [];

  /// Verdeckte Karten, die nächste zuerst.
  List<Card> _talon = const [];
  final List<SchnapsenEvent> _events = [];

  List<Card> hand(int player) => List.unmodifiable(_hands[player]);
  List<SchnapsenEvent> get events => List.unmodifiable(_events);

  /// Was im Talon liegen geblieben ist, die offene Trumpfkarte zuletzt. Erst
  /// nach der Runde zu sehen, bis dahin `null`.
  List<Card>? get revealedTalon => phase == SchnapsenPhase.playing
      ? null
      : [..._talon, if (board.talon > 0) board.trumpCard];

  /// Die Ereignisse, wie [player] sie sehen darf. Was der andere zieht,
  /// bleibt bis zum Ende der Runde verdeckt, außer der offenen Trumpfkarte ganz
  /// unten.
  List<SchnapsenEvent> eventsFor(int player) {
    if (phase != SchnapsenPhase.playing) return events;
    final open =
        board.talon == 0 ? _events.lastWhere((e) => e is SchnapsenDrew) : null;
    return [
      for (final e in _events)
        e is SchnapsenDrew && e.player != player && e != open
            ? SchnapsenDrew(e.player, null)
            : e,
    ];
  }

  void startNextRound() {
    if (phase != SchnapsenPhase.roundOver) throw StateError('Runde läuft noch');
    deal(shuffled(schnapsenDeck, _random));
  }

  /// Wie [startNextRound], aber mit vorgegebenem Stapel [deck]: je 3 Karten,
  /// die Trumpfkarte, je 2 Karten, der Talon. Vorhand bekommt zuerst.
  void deal(List<Card> deck) {
    roundNumber++;
    _dealer = 1 - _dealer;
    final forehand = [...deck.take(3), ...deck.skip(7).take(2)];
    final rearhand = [...deck.skip(3).take(3), ...deck.skip(9).take(2)];
    _hands = _dealer == 1 ? [forehand, rearhand] : [rearhand, forehand];
    turnUp = deck[6];
    _talon = deck.sublist(11);
    board = SchnapsenBoard(turnUp);
    _events.clear();
    _toMove = 1 - _dealer;
    phase = SchnapsenPhase.playing;
  }

  List<Card> legalCards() => phase == SchnapsenPhase.playing
      ? schnapsenLegal(
          _hands[_toMove],
          board.trick.firstOrNull?.card,
          board.trump,
          strict: board.strict,
        )
      : const [];

  void _checkTurn(int player) {
    if (phase != SchnapsenPhase.playing) {
      throw IllegalMoveException('Die Runde ist vorbei');
    }
    if (player != _toMove) {
      throw IllegalMoveException('Spieler $player ist nicht am Zug');
    }
  }

  void _add(SchnapsenEvent event) {
    _events.add(event);
    board.apply(event);
  }

  /// Tauscht den Trumpfbuben gegen die offene Trumpfkarte.
  void swap(int player) {
    _checkTurn(player);
    final jack = schnapsenCard(board.trump, Rank.jack);
    if (!board.canSwap || !_hands[player].contains(jack)) {
      throw IllegalMoveException('Tauschen geht jetzt nicht');
    }
    _hands[player]
      ..remove(jack)
      ..add(board.trumpCard);
    _add(SchnapsenSwapped(player));
  }

  /// Dreht den Talon zu.
  void close(int player) {
    _checkTurn(player);
    if (!board.canClose) {
      throw IllegalMoveException('Zudrehen geht jetzt nicht');
    }
    _add(SchnapsenClosed(player));
  }

  /// Meldet 66 Augen und beendet damit die Runde. Mit [card] wird zugleich ein
  /// Paar angesagt, dessen Augen schon mitzählen.
  void claim(int player, [Card? card]) {
    _checkTurn(player);
    if (!board.canClaim(player)) {
      throw IllegalMoveException('66 melden geht erst mit einem Stich');
    }
    if (card != null) {
      if (!_hands[player].contains(card) ||
          schnapsenMeld(card, _hands[player], board.trump) == 0) {
        throw IllegalMoveException('$card gehört zu keinem Paar');
      }
      play(player, card);
    }
    _add(SchnapsenClaimed(player));
    _endRoundIfDecided();
  }

  void play(int player, Card card) {
    _checkTurn(player);
    if (!_hands[player].contains(card)) {
      throw IllegalMoveException('Karte $card ist nicht auf der Hand');
    }
    if (!legalCards().contains(card)) {
      throw IllegalMoveException('$card ist gerade nicht erlaubt');
    }
    final leads = board.trick.isEmpty;
    _hands[player].remove(card);
    _add(
      SchnapsenPlayed(
        player,
        card,
        meld: leads ? schnapsenMeld(card, _hands[player], board.trump) : 0,
      ),
    );
    if (leads) {
      _toMove = 1 - player;
      return;
    }
    final led = board.trick.first;
    final winner =
        schnapsenBeats(card, led.card, board.trump) ? player : led.player;
    _add(SchnapsenTrickWon(winner));
    _toMove = winner;
    _endRoundIfDecided();
    if (phase == SchnapsenPhase.playing && !board.strict) {
      _draw(winner);
      _draw(1 - winner);
    }
  }

  void _draw(int player) {
    final card = _talon.isEmpty ? board.trumpCard : _talon.removeAt(0);
    _hands[player].add(card);
    _add(SchnapsenDrew(player, card));
  }

  void _endRoundIfDecided() {
    final result = board.result;
    if (result == null) return;
    scores[result.winner] += result.points;
    phase = scores[result.winner] >= schnapsenTarget
        ? SchnapsenPhase.matchOver
        : SchnapsenPhase.roundOver;
  }
}
