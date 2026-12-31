import 'dart:math';

import 'package:card_core/card_core.dart';

import 'knockout.dart';
import 'knockout_bots.dart';
import 'knockout_snapshot.dart';
import 'whist_game.dart';

/// Ein Zug als Nachricht. Beim Trumpf steht statt einer Karte die Farbe.
class KnockoutMoveMessage extends MoveMessage {
  KnockoutMoveMessage(MoveTime at, KnockoutMove move)
      : super(
          at,
          switch (move) {
            KnockoutPlay() => WhistPlayMessage.name,
            KnockoutHold() => holdName,
            KnockoutTrump() => trumpName,
          },
          switch (move) {
            KnockoutPlay(:final card) => [card.id],
            KnockoutHold() => const [],
            KnockoutTrump(:final suit) => [suit.index],
          },
        );

  static const holdName = 'hold';
  static const trumpName = 'trump';
}

/// Knock-out-Whist am gemeinsamen Tisch.
class KnockoutGame
    extends CardGame<KnockoutMatch, KnockoutBot, KnockoutView, KnockoutMove> {
  const KnockoutGame({
    required super.createBot,
    super.think,
    super.resume,
  });

  static const gameId = 'whistko';

  @override
  String get id => gameId;

  @override
  int get minSize => knockoutMinPlayers;

  @override
  int get maxSize => knockoutMaxPlayers;

  @override
  Map<String, Object?> get rules => const {};

  @override
  KnockoutMatch newMatch(int size, Random random) => KnockoutMatch(
      players: size, firstDealer: random.nextInt(size), random: random);

  @override
  KnockoutView viewFor(KnockoutMatch match, int seat, KnockoutBot bot) =>
      KnockoutView.of(match, seat);

  @override
  void play(KnockoutMatch match, int seat, KnockoutMove move) =>
      move.applyTo(match, seat);

  @override
  void receive(KnockoutMatch match, int seat, MoveMessage message) {
    switch (message.action) {
      case KnockoutMoveMessage.holdName:
        match.hold(seat);
      case KnockoutMoveMessage.trumpName:
        final index = message.cards.singleOrNull ?? -1;
        if (index < 0 || index > 3) {
          throw IllegalMoveException('Genau eine Farbe bestimmen');
        }
        match.nameTrump(seat, Suit.values[index]);
      default:
        match.play(seat, playedCard(message, match.hand(seat)));
    }
  }

  @override
  Duration showTime(KnockoutEvent event) => knockoutShowTime(event);

  @override
  KnockoutSnapshot snapshot(
          KnockoutMatch match, List<SeatInfo> seats, int seat) =>
      KnockoutSnapshot.of(match, seats, seat);
}

/// So lange zeigen die Geräte ein Ereignis, bevor es weitergeht.
Duration knockoutShowTime(KnockoutEvent event) => switch (event) {
      KnockoutTrumpNamed() => const Duration(milliseconds: 1500),
      KnockoutPlayed() => whistPlayTime,
      KnockoutHeld() => const Duration(milliseconds: 900),
      KnockoutTrickWon() => whistTrickTime,
    };
