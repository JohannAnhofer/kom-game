import 'dart:math';

import 'package:card_core/card_core.dart';

import 'board.dart';
import 'match.dart';
import 'moves.dart';
import 'rules.dart';
import 'snapshot.dart';
import 'view.dart';

typedef TarockBot = TableBot<TarockView, TarockMove>;

/// Königrufen am gemeinsamen Tisch.
class TarockGame
    extends CardGame<TarockMatch, TarockBot, TarockView, TarockMove> {
  const TarockGame({
    required this.settings,
    required super.createBot,
    super.think,
    super.resume,
  });

  static const gameId = 'tarock4';

  final TarockRules settings;

  @override
  String get id => gameId;

  @override
  int get minSize => tarockPlayers;

  @override
  int get maxSize => tarockPlayers;

  @override
  Map<String, Object?> get rules => settings.toJson();

  @override
  TarockMatch newMatch(int size, Random random) => TarockMatch(
      rules: settings, firstDealer: random.nextInt(size), random: random);

  @override
  TarockView viewFor(TarockMatch match, int seat, TarockBot bot) =>
      TarockView.of(match, seat);

  @override
  void play(TarockMatch match, int seat, TarockMove move) =>
      move.applyTo(match, seat);

  @override
  void receive(TarockMatch match, int seat, MoveMessage message) =>
      TarockMove(message.action, message.cards).applyTo(match, seat);

  @override
  Duration showTime(TarockEvent event) => tarockShowTime(event);

  @override
  TarockSnapshot snapshot(TarockMatch match, List<SeatInfo> seats, int seat) =>
      TarockSnapshot.of(match, seats, seat);
}

/// So lange zeigen die Geräte ein Ereignis, bevor es weitergeht.
Duration tarockShowTime(TarockEvent event) => Duration(
      milliseconds: switch (event) {
        TarockBid() => 900,
        TarockCalled() => 1500,
        TarockTalonShown() => 1500,
        TarockTaken() => 1500,
        TarockGaveUp() => 1500,
        TarockDiscarded(:final cards) => cards.isEmpty ? 400 : 1800,
        TarockAnnounced(:final says) => says.isEmpty ? 400 : 1800,
        TarockPlayed() => 520,
        TarockOpened() => 1500,
        TarockTrickWon() => 1500,
        TarockCounted() => 0,
      },
    );
