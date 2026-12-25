import 'dart:math';

import 'package:card_core/card_core.dart';

import 'bots.dart';
import 'events.dart';
import 'match.dart';
import 'rules.dart';
import 'snapshot.dart';

/// Ein Zug als Nachricht. Bei Almosen steht statt der Karten die Höhe.
class KroneMoveMessage extends MoveMessage {
  KroneMoveMessage(MoveTime at, KroneMove move)
      : super(
          at,
          switch (move) {
            KronePlay() => playName,
            KronePass() => passName,
            KroneGiveAlms() => almsName,
          },
          switch (move) {
            KronePlay(:final cards) => [for (final c in cards) c.id],
            KronePass() => const [],
            KroneGiveAlms(:final rank) => [rank.index],
          },
        );

  static const playName = 'play';
  static const passName = 'pass';
  static const almsName = 'alms';
}

/// Kronenkampf am gemeinsamen Tisch.
class KroneGame extends TableGame {
  const KroneGame({
    required this.settings,
    required this.createBot,
    this.resume,
  });

  static const gameId = 'krone';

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
      case KroneMoveMessage.almsName:
        final index = message.cards.singleOrNull ?? -1;
        if (index < 0 || index >= Rank.values.length) {
          throw IllegalMoveException('Genau eine Höhe nennen');
        }
        _match.giveAlms(seat, Rank.values[index]);
      case KroneMoveMessage.playName:
        final hand = {for (final c in _match.round.hand(seat)) c.id: c};
        _match.play(seat, [
          for (final id in message.cards)
            hand[id] ??
                (throw IllegalMoveException('Karte $id nicht auf der Hand')),
        ]);
      default:
        throw IllegalMoveException('unbekannter Zug: ${message.action}');
    }
  }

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
        KronePlayed() => 650,
        KronePassed(:final automatic) => automatic ? 380 : 480,
        KroneTrickWon() => 1150,
        KroneFinished() => 500,
      },
    );
