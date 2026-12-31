import 'dart:math';

import 'package:card_core/card_core.dart';

import 'board.dart';
import 'bots.dart';
import 'contract_board.dart';
import 'match.dart';
import 'rules.dart';
import 'snapshot.dart';

/// Ein Zug: eine Karte spielen, den Trumpfbuben tauschen, zudrehen oder 66
/// melden.
class SchnapsenMoveMessage extends MoveMessage {
  SchnapsenMoveMessage(MoveTime at, SchnapsenMove move)
      : super(at, move.action.name, [if (move.card case final c?) c.id]);
}

/// Schnapsen zu zweit am gemeinsamen Tisch.
class SchnapsenGame extends CardGame<SchnapsenMatch, SchnapsenBot,
    SchnapsenView, SchnapsenMove> {
  const SchnapsenGame({
    required super.createBot,
    super.think,
    super.resume,
    this.other,
  });

  static const gameId = 'schnapsen';

  /// Das Spiel mit [size] Spielern und denselben Einstellungen; ohne es bleibt
  /// der Tisch bei zwei Plätzen.
  final TableGame Function(int size)? other;

  @override
  String get id => gameId;

  @override
  int get minSize => schnapsenPlayers;

  @override
  int get maxSize =>
      other == null ? schnapsenPlayers : ContractSeats.four.players;

  @override
  TableGame resized(int size) =>
      size == schnapsenPlayers || other == null ? this : other!(size);

  @override
  Map<String, Object?> get rules => const {};

  @override
  SchnapsenMatch newMatch(int size, Random random) =>
      SchnapsenMatch(firstDealer: random.nextInt(size), random: random);

  @override
  SchnapsenView viewFor(SchnapsenMatch match, int seat, SchnapsenBot bot) =>
      SchnapsenView.of(match, seat);

  @override
  void play(SchnapsenMatch match, int seat, SchnapsenMove move) =>
      move.applyTo(match, seat);

  @override
  void receive(SchnapsenMatch match, int seat, MoveMessage message) {
    final action = SchnapsenAction.values.asNameMap()[message.action];
    if (action == null) throw IllegalMoveException('Unbekannter Zug');
    if (action == SchnapsenAction.swap ||
        action == SchnapsenAction.close ||
        action == SchnapsenAction.claim && message.cards.isEmpty) {
      SchnapsenMove(action).applyTo(match, seat);
      return;
    }
    if (message.cards.length != 1) {
      throw IllegalMoveException('Genau eine Karte ausspielen');
    }
    final id = message.cards.single;
    final card = match.hand(seat).where((c) => c.id == id).firstOrNull;
    if (card == null) throw IllegalMoveException('Karte nicht auf der Hand');
    SchnapsenMove(action, card).applyTo(match, seat);
  }

  @override
  Duration showTime(SchnapsenEvent event) => schnapsenShowTime(event);

  @override
  SchnapsenSnapshot snapshot(
          SchnapsenMatch match, List<SeatInfo> seats, int seat) =>
      SchnapsenSnapshot.of(match, seats, seat);
}

/// So lange zeigen die Geräte ein Ereignis, bevor es weitergeht.
Duration schnapsenShowTime(SchnapsenEvent event) => Duration(
      milliseconds: switch (event) {
        // Eine Ansage muss man lesen können.
        SchnapsenPlayed(:final meld) => meld > 0 ? 1500 : 520,
        SchnapsenTrickWon() => 1400,
        SchnapsenDrew() => 260,
        SchnapsenSwapped() || SchnapsenClosed() || SchnapsenClaimed() => 1500,
      },
    );
