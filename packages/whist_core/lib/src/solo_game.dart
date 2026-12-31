import 'dart:math';

import 'package:card_core/card_core.dart';

import 'rules.dart';
import 'solo.dart';
import 'solo_bots.dart';
import 'solo_snapshot.dart';
import 'whist_game.dart';

/// Ein Zug als Nachricht. Bei Ansage und Trumpf steht statt einer Karte die
/// Nummer der Ansage oder der Farbe.
class SoloMoveMessage extends MoveMessage {
  SoloMoveMessage(MoveTime at, SoloMove move)
      : super(
          at,
          switch (move) {
            SoloPlayMove() => WhistPlayMessage.name,
            SoloCallMove() => callName,
            SoloTrumpMove() => trumpName,
          },
          [
            switch (move) {
              SoloPlayMove(:final card) => card.id,
              SoloCallMove(:final call) => call.index,
              SoloTrumpMove(:final suit) => suit.index,
            },
          ],
        );

  static const callName = 'call';
  static const trumpName = 'trump';
}

/// Solo-Whist am gemeinsamen Tisch.
class SoloGame extends CardGame<SoloMatch, SoloBot, SoloView, SoloMove> {
  const SoloGame({
    required this.settings,
    required super.createBot,
    super.think,
    super.resume,
  });

  static const gameId = 'whistsolo';

  final SoloRules settings;

  @override
  String get id => gameId;

  @override
  int get minSize => whistPlayers;

  @override
  int get maxSize => whistPlayers;

  @override
  Map<String, Object?> get rules => settings.toJson();

  @override
  SoloMatch newMatch(int size, Random random) => SoloMatch(
      rules: settings, firstDealer: random.nextInt(size), random: random);

  @override
  SoloView viewFor(SoloMatch match, int seat, SoloBot bot) =>
      SoloView.of(match, seat);

  @override
  void play(SoloMatch match, int seat, SoloMove move) =>
      move.applyTo(match, seat);

  @override
  void receive(SoloMatch match, int seat, MoveMessage message) {
    T pick<T>(List<T> values) {
      final index = message.cards.singleOrNull ?? -1;
      if (index < 0 || index >= values.length) {
        throw IllegalMoveException('Unbekannte Wahl: ${message.cards}');
      }
      return values[index];
    }

    switch (message.action) {
      case SoloMoveMessage.callName:
        match.call(seat, pick(SoloCall.values));
      case SoloMoveMessage.trumpName:
        match.nameTrump(seat, pick(Suit.values));
      default:
        match.play(seat, playedCard(message, match.hand(seat)));
    }
  }

  @override
  Duration showTime(SoloEvent event) => soloShowTime(event);

  @override
  SoloSnapshot snapshot(SoloMatch match, List<SeatInfo> seats, int seat) =>
      SoloSnapshot.of(match, seats, seat);
}

/// So lange zeigen die Geräte ein Ereignis, bevor es weitergeht.
Duration soloShowTime(SoloEvent event) => switch (event) {
      SoloCalled() => const Duration(milliseconds: 900),
      SoloTrumpNamed() => const Duration(milliseconds: 1500),
      SoloPlayed() => whistPlayTime,
      SoloTrickWon() => whistTrickTime,
    };
