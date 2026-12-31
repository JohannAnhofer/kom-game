import 'dart:math';

import 'package:card_core/card_core.dart';

import '../ai/bot.dart';
import '../match.dart';
import '../round.dart';
import '../settings.dart';
import 'protocol.dart';

/// Präsident am gemeinsamen Tisch.
class PraesidentGame extends CardGame<Match, Bot, PlayerView, BotMove> {
  const PraesidentGame({
    required this.settings,
    required super.createBot,
    super.think,
    super.resume,
  });

  static const gameId = 'praesident';

  final RuleSettings settings;

  @override
  String get id => gameId;

  @override
  int get minSize => 3;

  @override
  int get maxSize => 8;

  @override
  Map<String, Object?> get rules => rulesToJson(settings);

  @override
  PraesidentGame resized(int size) => PraesidentGame(
        settings: settings.copyWith(packs: RuleSettings.suggestedPacks(size)),
        createBot: createBot,
        think: think,
      );

  @override
  Match newMatch(int size, Random random) => Match(
        playerCount: size,
        settings: settings,
        firstDealer: random.nextInt(size),
        random: random,
      );

  @override
  Iterable<int> awaited(Match match) => match.phase == MatchPhase.exchange
      ? match.pendingReturns.map((e) => e.to)
      : super.awaited(match);

  @override
  PlayerView viewFor(Match match, int seat, Bot bot) =>
      PlayerView.fromRound(match.round!, seat);

  @override
  void play(Match match, int seat, BotMove move) {
    if (move.cards case final cards?) {
      match.round!.play(seat, cards);
    } else {
      match.round!.pass(seat);
    }
  }

  @override
  void receive(Match match, int seat, MoveMessage message) {
    final hand = {for (final c in match.hand(seat)) c.id: c};
    final cards = [
      for (final id in message.cards)
        hand[id] ?? (throw ArgumentError('Karte $id nicht auf der Hand')),
    ];
    switch (message.action) {
      case PlayMessage.name:
        match.round?.play(seat, cards);
      case PassMessage.name:
        match.round?.pass(seat);
      case ReturnMessage.name:
        match.returnCards(seat, cards);
    }
  }

  /// Die KI gibt beim Tausch sofort zurück.
  @override
  void settle(Match match, List<Bot> bots, bool Function(int seat) isBot) {
    if (match.phase == MatchPhase.exchange) {
      for (final ex in match.pendingReturns) {
        if (!isBot(ex.to)) continue;
        match.returnCards(
          ex.to,
          bots[ex.to].chooseReturnCards(match.hand(ex.to), ex.count),
        );
      }
    }
    match.checkRoundEnd();
  }

  @override
  Duration showTime(RoundEvent event) => Duration(
        milliseconds: switch (event) {
          PlayedEvent() => 650,
          PassedEvent(:final automatic) => automatic ? 380 : 480,
          TrickWonEvent() => 1150,
          FinishedEvent() => 500,
        },
      );

  @override
  PraesidentSnapshot snapshot(Match match, List<SeatInfo> seats, int seat) =>
      PraesidentSnapshot.of(match, seats, seat);
}
