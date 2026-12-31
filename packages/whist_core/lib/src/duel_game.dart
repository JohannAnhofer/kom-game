import 'dart:math';

import 'package:card_core/card_core.dart';

import 'duel.dart';
import 'duel_bots.dart';
import 'duel_snapshot.dart';
import 'rules.dart';
import 'whist_game.dart';

/// Whist zu zweit am gemeinsamen Tisch.
class DuelGame extends CardGame<DuelMatch, DuelBot, DuelView, Card> {
  const DuelGame({
    required this.settings,
    required super.createBot,
    super.think,
    super.resume,
  });

  static const gameId = 'whist2';

  final WhistRules settings;

  @override
  String get id => gameId;

  @override
  int get minSize => duelPlayers;

  @override
  int get maxSize => duelPlayers;

  @override
  Map<String, Object?> get rules => settings.toJson();

  @override
  DuelMatch newMatch(int size, Random random) => DuelMatch(
      rules: settings, firstDealer: random.nextInt(size), random: random);

  @override
  DuelView viewFor(DuelMatch match, int seat, DuelBot bot) =>
      DuelView.of(match, seat);

  @override
  void play(DuelMatch match, int seat, Card move) => match.play(seat, move);

  @override
  void receive(DuelMatch match, int seat, MoveMessage message) =>
      match.play(seat, playedCard(message, match.hand(seat)));

  @override
  Duration showTime(DuelEvent event) => duelShowTime(event);

  @override
  DuelSnapshot snapshot(DuelMatch match, List<SeatInfo> seats, int seat) =>
      DuelSnapshot.of(match, seats, seat);
}

/// So lange zeigen die Geräte ein Ereignis, bevor es weitergeht.
Duration duelShowTime(DuelEvent event) => switch (event) {
      DuelPlayed() => whistPlayTime,
      DuelTrickWon() => whistTrickTime,
      // Beide ziehen, dann wird die nächste Karte aufgedeckt.
      DuelDrew() => const Duration(milliseconds: 600),
    };
