import 'dart:math';

import 'package:card_core/card_core.dart';

import 'duel.dart';
import 'duel_bots.dart';
import 'duel_snapshot.dart';
import 'match.dart' show WhistPhase;
import 'rules.dart';
import 'whist_game.dart';

/// Berechnet den Zug eines Bots.
typedef DuelThinking = Future<Card> Function(DuelBot bot, DuelView view);

/// Whist zu zweit am gemeinsamen Tisch.
class DuelGame extends TableGame {
  const DuelGame({
    required this.settings,
    required this.createBot,
    this.think = _thinkNow,
    this.resume,
  });

  static const gameId = 'whist2';

  static Future<Card> _thinkNow(DuelBot bot, DuelView view) async =>
      bot.chooseCard(view);

  final WhistRules settings;
  final DuelBot Function() createBot;
  final DuelThinking think;

  /// Setzt eine gespeicherte Partie fort, statt eine neue zu beginnen.
  final DuelMatch Function(Random random)? resume;

  @override
  String get id => gameId;

  @override
  int get minSize => duelPlayers;

  @override
  int get maxSize => duelPlayers;

  @override
  Map<String, Object?> get rules => settings.toJson();

  @override
  TableMatch begin(int size, Random random) => _DuelTableMatch(
        resume?.call(random) ??
            DuelMatch(
              rules: settings,
              firstDealer: random.nextInt(duelPlayers),
              random: random,
            ),
        [for (var i = 0; i < duelPlayers; i++) createBot()],
        think,
      );
}

class _DuelTableMatch extends TableMatch {
  _DuelTableMatch(this._match, this._bots, this._think);

  final DuelMatch _match;
  final List<DuelBot> _bots;
  final DuelThinking _think;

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
  void move(int seat, MoveMessage message) =>
      _match.play(seat, playedCard(message, _match.hand(seat)));

  @override
  Duration displayTime(int from) => _match.events
      .skip(from)
      .fold(Duration.zero, (time, e) => time + duelShowTime(e));

  @override
  Future<void Function()> think(int seat) async {
    final card = await _think(_bots[seat], DuelView.of(_match, seat));
    return () => _match.play(seat, card);
  }

  @override
  Map<String, Object?> view(int seat, List<SeatInfo> seats) =>
      DuelSnapshot.of(_match, seats, seat).toJson();
}

/// So lange zeigen die Geräte ein Ereignis, bevor es weitergeht.
Duration duelShowTime(DuelEvent event) => switch (event) {
      DuelPlayed() => whistPlayTime,
      DuelTrickWon() => whistTrickTime,
      // Beide ziehen, dann wird die nächste Karte aufgedeckt.
      DuelDrew() => const Duration(milliseconds: 600),
    };
