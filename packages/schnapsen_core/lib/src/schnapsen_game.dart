import 'dart:math';

import 'package:card_core/card_core.dart';

import 'board.dart';
import 'bots.dart';
import 'contract_board.dart';
import 'match.dart';
import 'rules.dart';
import 'snapshot.dart';

/// Berechnet den Zug eines Bots.
typedef SchnapsenThinking = Future<SchnapsenMove> Function(
  SchnapsenBot bot,
  SchnapsenView view,
);

/// Ein Zug: eine Karte spielen, den Trumpfbuben tauschen, zudrehen oder 66
/// melden.
class SchnapsenMoveMessage extends MoveMessage {
  SchnapsenMoveMessage(MoveTime at, SchnapsenMove move)
      : super(at, move.action.name, [if (move.card case final c?) c.id]);
}

/// Schnapsen zu zweit am gemeinsamen Tisch.
class SchnapsenGame extends TableGame {
  const SchnapsenGame({
    required this.createBot,
    this.think = _thinkNow,
    this.resume,
    this.other,
  });

  static const gameId = 'schnapsen';

  static Future<SchnapsenMove> _thinkNow(
    SchnapsenBot bot,
    SchnapsenView view,
  ) async =>
      bot.chooseMove(view);

  final SchnapsenBot Function() createBot;
  final SchnapsenThinking think;

  /// Setzt eine gespeicherte Partie fort, statt eine neue zu beginnen.
  final SchnapsenMatch Function(Random random)? resume;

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
  TableMatch begin(int size, Random random) => _SchnapsenTableMatch(
        resume?.call(random) ??
            SchnapsenMatch(
              firstDealer: random.nextInt(schnapsenPlayers),
              random: random,
            ),
        [for (var i = 0; i < schnapsenPlayers; i++) createBot()],
        think,
      );
}

class _SchnapsenTableMatch extends TableMatch {
  _SchnapsenTableMatch(this._match, this._bots, this._think);

  final SchnapsenMatch _match;
  final List<SchnapsenBot> _bots;
  final SchnapsenThinking _think;

  @override
  void nextRound() => _match.startNextRound();

  @override
  bool get isRoundOver => _match.phase == SchnapsenPhase.roundOver;

  @override
  bool get isOver => _match.phase == SchnapsenPhase.matchOver;

  @override
  MoveTime get time => (_match.roundNumber, _match.events.length);

  @override
  int? get toMove => _match.toMove;

  @override
  Iterable<int> get awaited => [if (_match.toMove case final p?) p];

  @override
  void move(int seat, MoveMessage message) {
    final action = SchnapsenAction.values.asNameMap()[message.action];
    if (action == null) throw IllegalMoveException('Unbekannter Zug');
    if (action == SchnapsenAction.swap ||
        action == SchnapsenAction.close ||
        action == SchnapsenAction.claim && message.cards.isEmpty) {
      _do(seat, SchnapsenMove(action));
      return;
    }
    if (message.cards.length != 1) {
      throw IllegalMoveException('Genau eine Karte ausspielen');
    }
    final id = message.cards.single;
    final card = _match.hand(seat).where((c) => c.id == id).firstOrNull;
    if (card == null) throw IllegalMoveException('Karte nicht auf der Hand');
    _do(seat, SchnapsenMove(action, card));
  }

  void _do(int seat, SchnapsenMove move) => move.applyTo(_match, seat);

  @override
  Duration displayTime(int from) => _match.events
      .skip(from)
      .fold(Duration.zero, (time, e) => time + schnapsenShowTime(e));

  @override
  Future<void Function()> think(int seat) async {
    final move = await _think(_bots[seat], SchnapsenView.of(_match, seat));
    return () => _do(seat, move);
  }

  @override
  Map<String, Object?> view(int seat, List<SeatInfo> seats) =>
      SchnapsenSnapshot.of(_match, seats, seat).toJson();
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
