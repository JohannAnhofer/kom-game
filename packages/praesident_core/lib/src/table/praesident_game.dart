import 'dart:math';

import 'package:card_core/card_core.dart';

import '../ai/bot.dart';
import '../match.dart';
import '../round.dart';
import '../settings.dart';
import 'protocol.dart';

/// Präsident am gemeinsamen Tisch.
class PraesidentGame extends TableGame {
  const PraesidentGame({
    required this.settings,
    required this.createBot,
    this.think = _thinkNow,
  });

  static const gameId = 'praesident';

  static Future<BotMove> _thinkNow(Bot bot, PlayerView view) async =>
      bot.chooseMove(view);

  final RuleSettings settings;
  final Bot Function() createBot;
  final Future<BotMove> Function(Bot bot, PlayerView view) think;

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
  TableMatch begin(int size, Random random) => _PraesidentMatch(
        Match(
          playerCount: size,
          settings: settings,
          firstDealer: random.nextInt(size),
          random: random,
        ),
        [for (var i = 0; i < size; i++) createBot()],
        think,
      );
}

class _PraesidentMatch extends TableMatch {
  _PraesidentMatch(this._match, this._bots, this._think);

  final Match _match;
  final List<Bot> _bots;
  final Future<BotMove> Function(Bot bot, PlayerView view) _think;

  List<RoundEvent> get _events => _match.round?.events ?? const [];

  @override
  void nextRound() => _match.startNextRound();

  @override
  bool get isRoundOver => _match.phase == MatchPhase.roundOver;

  @override
  bool get isOver => _match.phase == MatchPhase.matchOver;

  @override
  MoveTime get time => (_match.roundNumber, _events.length);

  @override
  int? get toMove =>
      _match.phase == MatchPhase.playing ? _match.round!.toMove : null;

  @override
  Iterable<int> get awaited => switch (_match.phase) {
        MatchPhase.exchange => _match.pendingReturns.map((e) => e.to),
        MatchPhase.playing => [_match.round!.toMove],
        _ => const [],
      };

  @override
  void move(int seat, MoveMessage message) {
    final hand = {for (final c in _match.hand(seat)) c.id: c};
    final cards = [
      for (final id in message.cards)
        hand[id] ?? (throw ArgumentError('Karte $id nicht auf der Hand')),
    ];
    switch (message.action) {
      case PlayMessage.name:
        _match.round?.play(seat, cards);
      case PassMessage.name:
        _match.round?.pass(seat);
      case ReturnMessage.name:
        _match.returnCards(seat, cards);
    }
  }

  @override
  void settle(bool Function(int seat) isBot) {
    if (_match.phase == MatchPhase.exchange) {
      for (final ex in _match.pendingReturns) {
        if (!isBot(ex.to)) continue;
        _match.returnCards(
          ex.to,
          _bots[ex.to].chooseReturnCards(_match.hand(ex.to), ex.count),
        );
      }
    }
    _match.checkRoundEnd();
  }

  @override
  Duration displayTime(int from) {
    var ms = 0;
    for (final e in _events.skip(from)) {
      ms += switch (e) {
        PlayedEvent() => 650,
        PassedEvent(:final automatic) => automatic ? 380 : 480,
        TrickWonEvent() => 1150,
        FinishedEvent() => 500,
      };
    }
    return Duration(milliseconds: ms);
  }

  @override
  Future<void Function()> think(int seat) async {
    final round = _match.round!;
    final move = await _think(_bots[seat], PlayerView.fromRound(round, seat));
    return () {
      if (move.isPass) {
        round.pass(seat);
      } else {
        round.play(seat, move.cards!);
      }
    };
  }

  @override
  Map<String, Object?> view(int seat, List<SeatInfo> seats) =>
      TableSnapshot.of(_match, seats, seat).toJson();
}
