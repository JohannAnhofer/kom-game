import 'dart:math';

import 'package:card_core/card_core.dart';

import 'match.dart' show WhistPhase;
import 'rules.dart';
import 'solo.dart';
import 'solo_bots.dart';
import 'solo_snapshot.dart';
import 'whist_game.dart';

/// Berechnet den Zug eines Bots.
typedef SoloThinking = Future<SoloMove> Function(SoloBot bot, SoloView view);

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
class SoloGame extends TableGame {
  const SoloGame({
    required this.settings,
    required this.createBot,
    this.think = _thinkNow,
    this.resume,
  });

  static const gameId = 'whistsolo';

  static Future<SoloMove> _thinkNow(SoloBot bot, SoloView view) async =>
      bot.chooseMove(view);

  final SoloRules settings;
  final SoloBot Function() createBot;
  final SoloThinking think;

  /// Setzt eine gespeicherte Partie fort, statt eine neue zu beginnen.
  final SoloMatch Function(Random random)? resume;

  @override
  String get id => gameId;

  @override
  int get minSize => whistPlayers;

  @override
  int get maxSize => whistPlayers;

  @override
  Map<String, Object?> get rules => settings.toJson();

  @override
  TableMatch begin(int size, Random random) => _SoloTableMatch(
        resume?.call(random) ??
            SoloMatch(
              rules: settings,
              firstDealer: random.nextInt(whistPlayers),
              random: random,
            ),
        [for (var i = 0; i < whistPlayers; i++) createBot()],
        think,
      );
}

class _SoloTableMatch extends TableMatch {
  _SoloTableMatch(this._match, this._bots, this._think);

  final SoloMatch _match;
  final List<SoloBot> _bots;
  final SoloThinking _think;

  @override
  void nextRound() => _match.startNextRound();

  @override
  bool get isRoundOver => _match.phase == WhistPhase.roundOver;

  @override
  bool get isOver => _match.phase == WhistPhase.matchOver;

  @override
  MoveTime get time => (_match.deals, _match.events.length);

  @override
  int? get toMove => _match.toMove;

  @override
  Iterable<int> get awaited => [if (_match.toMove case final p?) p];

  @override
  void move(int seat, MoveMessage message) {
    T pick<T>(List<T> values) {
      final index = message.cards.singleOrNull ?? -1;
      if (index < 0 || index >= values.length) {
        throw IllegalMoveException('Unbekannte Wahl: ${message.cards}');
      }
      return values[index];
    }

    switch (message.action) {
      case SoloMoveMessage.callName:
        _match.call(seat, pick(SoloCall.values));
      case SoloMoveMessage.trumpName:
        _match.nameTrump(seat, pick(Suit.values));
      default:
        _match.play(seat, playedCard(message, _match.hand(seat)));
    }
  }

  @override
  Duration displayTime(int from) => _match.events
      .skip(from)
      .fold(Duration.zero, (time, e) => time + soloShowTime(e));

  @override
  Future<void Function()> think(int seat) async {
    final move = await _think(_bots[seat], SoloView.of(_match, seat));
    return () => move.applyTo(_match, seat);
  }

  @override
  Map<String, Object?> view(int seat, List<SeatInfo> seats) =>
      SoloSnapshot.of(_match, seats, seat).toJson();
}

/// So lange zeigen die Geräte ein Ereignis, bevor es weitergeht.
Duration soloShowTime(SoloEvent event) => switch (event) {
      SoloCalled() => const Duration(milliseconds: 900),
      SoloTrumpNamed() => const Duration(milliseconds: 1500),
      SoloPlayed() => whistPlayTime,
      SoloTrickWon() => whistTrickTime,
    };
