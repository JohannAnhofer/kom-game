import 'dart:math';

import 'package:card_core/card_core.dart';

import 'knockout.dart';
import 'knockout_bots.dart';
import 'knockout_snapshot.dart';
import 'match.dart' show WhistPhase;
import 'whist_game.dart';

/// Berechnet den Zug eines Bots.
typedef KnockoutThinking = Future<KnockoutMove> Function(
  KnockoutBot bot,
  KnockoutView view,
);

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
class KnockoutGame extends TableGame {
  const KnockoutGame({
    required this.createBot,
    this.think = _thinkNow,
    this.resume,
  });

  static const gameId = 'whistko';

  static Future<KnockoutMove> _thinkNow(
    KnockoutBot bot,
    KnockoutView view,
  ) async =>
      bot.chooseMove(view);

  final KnockoutBot Function() createBot;
  final KnockoutThinking think;

  /// Setzt eine gespeicherte Partie fort, statt eine neue zu beginnen.
  final KnockoutMatch Function(Random random)? resume;

  @override
  String get id => gameId;

  @override
  int get minSize => knockoutMinPlayers;

  @override
  int get maxSize => knockoutMaxPlayers;

  @override
  Map<String, Object?> get rules => const {};

  @override
  TableMatch begin(int size, Random random) => _KnockoutTableMatch(
        resume?.call(random) ??
            KnockoutMatch(
              players: size,
              firstDealer: random.nextInt(size),
              random: random,
            ),
        [for (var i = 0; i < size; i++) createBot()],
        think,
      );
}

class _KnockoutTableMatch extends TableMatch {
  _KnockoutTableMatch(this._match, this._bots, this._think);

  final KnockoutMatch _match;
  final List<KnockoutBot> _bots;
  final KnockoutThinking _think;

  @override
  void nextRound() => _match.startNextRound();

  @override
  bool get isRoundOver => _match.phase == WhistPhase.roundOver;

  @override
  bool get isOver => _match.phase == WhistPhase.matchOver;

  @override
  MoveTime get time => (_match.roundNumber, _match.events.length);

  @override
  int? get toMove => _match.toMove;

  @override
  Iterable<int> get awaited => [if (_match.toMove case final p?) p];

  @override
  void move(int seat, MoveMessage message) {
    switch (message.action) {
      case KnockoutMoveMessage.holdName:
        _match.hold(seat);
      case KnockoutMoveMessage.trumpName:
        final index = message.cards.singleOrNull ?? -1;
        if (index < 0 || index > 3) {
          throw IllegalMoveException('Genau eine Farbe bestimmen');
        }
        _match.nameTrump(seat, Suit.values[index]);
      default:
        _match.play(seat, playedCard(message, _match.hand(seat)));
    }
  }

  @override
  Duration displayTime(int from) => _match.events
      .skip(from)
      .fold(Duration.zero, (time, e) => time + knockoutShowTime(e));

  @override
  Future<void Function()> think(int seat) async {
    final move = await _think(_bots[seat], KnockoutView.of(_match, seat));
    return () => move.applyTo(_match, seat);
  }

  @override
  Map<String, Object?> view(int seat, List<SeatInfo> seats) =>
      KnockoutSnapshot.of(_match, seats, seat).toJson();
}

/// So lange zeigen die Geräte ein Ereignis, bevor es weitergeht.
Duration knockoutShowTime(KnockoutEvent event) => switch (event) {
      KnockoutTrumpNamed() => const Duration(milliseconds: 1500),
      KnockoutPlayed() => whistPlayTime,
      KnockoutHeld() => const Duration(milliseconds: 900),
      KnockoutTrickWon() => whistTrickTime,
    };
