import 'dart:math';

import 'package:card_core/card_core.dart';

import 'bots.dart';
import 'events.dart';
import 'match.dart';
import 'moves.dart';
import 'rules.dart';
import 'snapshot.dart';

/// Ein Zug als Nachricht. Beim Legen stehen vor den Karten die Höhe, die
/// Anzahl und die Gestalt (oder -1), bei Almosen nur die Höhe, bei einer
/// Antwort die Nummern.
class KroneMoveMessage extends MoveMessage {
  KroneMoveMessage(MoveTime at, KroneMove move)
      : super(
          at,
          switch (move) {
            KronePlay() => playName,
            KronePass() => passName,
            KroneGiveAlms() => almsName,
            KroneAnswer() => answerName,
          },
          switch (move) {
            KronePlay(:final cards, :final rank, :final size, :final copied) =>
              [
                rank.index,
                size,
                copied?.id ?? -1,
                for (final c in cards) c.id,
              ],
            KronePass() => const [],
            KroneGiveAlms(:final rank) => [rank.index],
            KroneAnswer(:final choices) => choices,
          },
        );

  static const playName = 'play';
  static const passName = 'pass';
  static const almsName = 'alms';
  static const answerName = 'answer';
}

/// Kronenkampf am gemeinsamen Tisch.
class KroneGame extends TableGame {
  const KroneGame({
    required this.settings,
    required this.createBot,
    this.resume,
  });

  /// Die Zahl steigt, wenn sich die Nachrichten ändern: Ältere Apps erkennen
  /// das Spiel dann nicht, statt am Tisch zu scheitern.
  static const gameId = 'krone3';

  final KroneRules settings;
  final KroneBot Function() createBot;

  /// Setzt eine gespeicherte Partie fort, statt eine neue zu beginnen.
  final KroneMatch Function(Random random)? resume;

  @override
  String get id => gameId;

  @override
  int get minSize => kroneMinPlayers;

  @override
  int get maxSize => kroneMaxPlayers;

  @override
  Map<String, Object?> get rules => settings.toJson();

  @override
  TableMatch begin(int size, Random random) => _KroneTableMatch(
        resume?.call(random) ??
            KroneMatch(players: size, rules: settings, random: random),
        [for (var i = 0; i < size; i++) createBot()],
      );
}

class _KroneTableMatch extends TableMatch {
  _KroneTableMatch(this._match, this._bots);

  final KroneMatch _match;
  final List<KroneBot> _bots;

  @override
  void nextRound() => _match.startNextRound();

  @override
  bool get isRoundOver => _match.phase == KronePhase.roundOver;

  @override
  bool get isOver => _match.phase == KronePhase.matchOver;

  @override
  MoveTime get time => (_match.roundNumber, _match.round.events.length);

  @override
  int? get toMove => _match.toMove;

  @override
  Iterable<int> get awaited => [if (_match.toMove case final p?) p];

  @override
  void move(int seat, MoveMessage message) {
    switch (message.action) {
      case KroneMoveMessage.passName:
        _match.pass(seat);
      case KroneMoveMessage.answerName:
        _match.answer(seat, message.cards);
      case KroneMoveMessage.almsName:
        _match.giveAlms(seat, _rank(message.cards.singleOrNull ?? -1));
      case KroneMoveMessage.playName:
        final [rank, size, copied, ...ids] = _playNumbers(message.cards);
        final hand = {for (final c in _match.round.hand(seat)) c.id: c};
        _match.play(
          seat,
          KronePlay(
            [
              for (final id in ids)
                hand[id] ??
                    (throw IllegalMoveException(
                        'Karte $id nicht auf der Hand')),
            ],
            rank: _rank(rank),
            size: size,
            copied: copied < 0 || copied >= kroneDeck.length
                ? null
                : kroneDeck[copied],
          ),
        );
      default:
        throw IllegalMoveException('unbekannter Zug: ${message.action}');
    }
  }

  static List<int> _playNumbers(List<int> numbers) => numbers.length > 3
      ? numbers
      : throw IllegalMoveException('unvollständiger Zug: $numbers');

  static Rank _rank(int index) => index >= 0 && index < Rank.values.length
      ? Rank.values[index]
      : throw IllegalMoveException('unbekannte Höhe: $index');

  @override
  Duration displayTime(int from) => _match.round.events
      .skip(from)
      .fold(Duration.zero, (time, e) => time + kroneShowTime(e));

  @override
  Future<void Function()> think(int seat) async {
    final move = _bots[seat].chooseMove(KroneView.of(_match, seat));
    return () => move.applyTo(_match, seat);
  }

  @override
  Map<String, Object?> view(int seat, List<SeatInfo> seats) =>
      KroneSnapshot.of(_match, seats, seat).toJson();
}

/// So lange zeigen die Geräte ein Ereignis, bevor es weitergeht.
Duration kroneShowTime(KroneEvent event) => Duration(
      milliseconds: switch (event) {
        // Tribut kommt immer doppelt und ist zu sehen, bis die Almosen da sind.
        KroneTribute() => 300,
        KroneAlms() => 2600,
        KroneRolled() => 2800,
        KroneStartCard() => 1700,
        KronePlayed(:final copied) => copied == null ? 650 : 1100,
        KronePassed(:final automatic) => automatic ? 380 : 480,
        KroneSatOut() => 700,
        KroneIdle() => 1500,
        KroneDeclined() => 100,
        KroneSkipped() => 1700,
        KroneJailed() || KroneBanned() => 3200,
        KroneShattered() => 1700,
        KroneTaken() => 1700,
        KroneDemanded() => 2600,
        KroneTrickWon() => 1150,
        KroneFinished() => 500,
      },
    );
