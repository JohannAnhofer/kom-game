import 'dart:math';

import 'package:card_core/card_core.dart';

import 'events.dart';
import 'moves.dart';
import 'round.dart';
import 'rules.dart';

/// Eine Partie über mehrere Runden mit Austeilen und Wertung.
class KroneMatch implements CardMatch {
  KroneMatch({
    required this.players,
    required this.rules,
    int? firstDealer,
    Random? random,
  })  : _random = random ?? Random(),
        scores = List.filled(players, 0) {
    if (players < kroneMinPlayers || players > kroneMaxPlayers) {
      throw ArgumentError.value(players, 'players');
    }
    _dealer = ((firstDealer ?? _random.nextInt(players)) - 1) % players;
  }

  /// Setzt eine Partie nach [completedRounds] Runden fort. Danach geht es mit
  /// [startNextRound] weiter.
  factory KroneMatch.resume({
    required KroneRules rules,
    required int completedRounds,
    required int lastDealer,
    required List<int> scores,
    required List<int> lastFinishOrder,
    Random? random,
  }) {
    final n = scores.length;
    if (completedRounds < 1 || completedRounds >= rules.rounds) {
      throw ArgumentError.value(completedRounds, 'completedRounds');
    }
    if (lastDealer < 0 || lastDealer >= n) {
      throw ArgumentError.value(lastDealer, 'lastDealer');
    }
    if (lastFinishOrder.length != n ||
        lastFinishOrder.toSet().length != n ||
        lastFinishOrder.any((p) => p < 0 || p >= n)) {
      throw ArgumentError.value(lastFinishOrder, 'lastFinishOrder');
    }
    return KroneMatch(
      players: n,
      rules: rules,
      firstDealer: lastDealer + 1,
      random: random,
    )
      ..roundNumber = completedRounds
      ..lastFinishOrder = List.unmodifiable(lastFinishOrder)
      ..scores.setAll(0, scores);
  }

  final int players;
  final KroneRules rules;
  final Random _random;

  /// Punktestand je Spieler.
  final List<int> scores;

  @override
  int roundNumber = 0;
  @override
  MatchPhase phase = MatchPhase.roundOver;

  /// Platzierung der letzten abgeschlossenen Runde (Platz 1 zuerst).
  List<int>? lastFinishOrder;

  late int _dealer;
  int get dealer => _dealer;

  late KroneRound round;

  /// Handkarten jedes Spielers gleich nach dem Austeilen.
  late List<int> dealtSizes;

  @override
  List<KroneEvent> get events => round.events;

  @override
  int? get toMove => phase == MatchPhase.playing ? round.toMove : null;

  @override
  void startNextRound() => deal(shuffled(rules.deck, _random));

  /// Teilt [deck] reihum aus, beginnend links vom Geber. Bleiben Karten übrig,
  /// bekommen die Ersten eine mehr.
  void deal(List<Card> deck) {
    if (phase != MatchPhase.roundOver) throw StateError('Runde läuft noch');
    roundNumber++;
    _dealer = (_dealer + 1) % players;
    final hands = List.generate(players, (_) => <Card>[]);
    for (final (i, card) in deck.indexed) {
      hands[(_dealer + 1 + i) % players].add(card);
    }
    dealtSizes = [for (final h in hands) h.length];
    round = KroneRound(
      hands: hands,
      lastFinishOrder: lastFinishOrder,
      random: _random,
    );
    phase = MatchPhase.playing;
  }

  void giveAlms(int player, Rank rank) {
    round.giveAlms(player, rank);
    _score();
  }

  void play(int player, KronePlay play) {
    round.play(player, play);
    _score();
  }

  void pass(int player) {
    round.pass(player);
    _score();
  }

  void answer(int player, List<int> choices) {
    round.answer(player, choices);
    _score();
  }

  /// Wertet die Runde, wenn sie vorbei ist. Durch Fähigkeiten kann das nach
  /// jedem Zug sein.
  void _score() {
    if (!round.isOver) return;
    final order = lastFinishOrder = round.finishOrder;
    for (final (p, title) in kroneTitles(order).indexed) {
      scores[p] += title.points;
    }
    phase = roundNumber < rules.rounds
        ? MatchPhase.roundOver
        : MatchPhase.matchOver;
  }
}
