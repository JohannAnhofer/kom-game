import 'dart:math';

import 'bot.dart';
import 'card_match.dart';
import 'protocol.dart';
import 'table_game.dart';

/// Ein Spiel, dessen Regeln in einer Partie [M] stecken. Die KI [B] wählt aus
/// dem Blick [V] eines Spielers einen Zug [P].
///
/// Ein neues Spiel beschreibt hier nur, was es besonders macht. Runden, Plätze
/// und KI-Züge führt diese Klasse für alle gleich.
abstract class CardGame<M extends CardMatch, B extends TableBot<V, P>, V, P>
    extends TableGame {
  const CardGame({
    required this.createBot,
    this.think = thinkNow,
    this.resume,
  });

  final B Function() createBot;
  final BotThinking think;

  /// Setzt eine gespeicherte Partie fort, statt eine neue zu beginnen.
  final M Function(Random random)? resume;

  /// Eine neue Partie.
  M newMatch(int size, Random random);

  /// Was [bot] auf dem Platz [seat] sehen darf.
  V viewFor(M match, int seat, B bot);

  /// Führt den Zug [move] einer KI aus.
  void play(M match, int seat, P move);

  /// Führt den Zug eines Geräts aus, siehe [TableMatch.move].
  void receive(M match, int seat, MoveMessage message);

  /// So lange zeigen die Geräte [event], bevor es weitergeht.
  Duration showTime(covariant Object event);

  MatchSnapshot snapshot(M match, List<SeatInfo> seats, int seat);

  /// Auf wen der Tisch gerade wartet.
  Iterable<int> awaited(M match) => [if (match.toMove case final p?) p];

  /// Siehe [TableMatch.settle].
  void settle(M match, List<B> bots, bool Function(int seat) isBot) {}

  /// Siehe [TableMatch.hesitation].
  Duration hesitation(M match, bool Function(int seat) isBot) => Duration.zero;

  @override
  TableMatch begin(int size, Random random) => _HostedMatch(
        this,
        resume?.call(random) ?? newMatch(size, random),
        [for (var i = 0; i < size; i++) createBot()],
      );
}

class _HostedMatch<M extends CardMatch, B extends TableBot<V, P>, V, P>
    extends TableMatch {
  _HostedMatch(this._game, this._match, this._bots);

  final CardGame<M, B, V, P> _game;
  final M _match;
  final List<B> _bots;

  @override
  void nextRound() => _match.startNextRound();

  @override
  bool get isRoundOver => _match.phase == MatchPhase.roundOver;

  @override
  bool get isOver => _match.phase == MatchPhase.matchOver;

  @override
  MoveTime get time => (_match.roundNumber, _match.events.length);

  @override
  int? get toMove => _match.toMove;

  @override
  Iterable<int> get awaited => _game.awaited(_match);

  @override
  void move(int seat, MoveMessage message) =>
      _game.receive(_match, seat, message);

  @override
  void settle(bool Function(int seat) isBot) =>
      _game.settle(_match, _bots, isBot);

  @override
  Duration displayTime(int from) => _match.events
      .skip(from)
      .fold(Duration.zero, (time, event) => time + _game.showTime(event));

  @override
  Duration hesitation(bool Function(int seat) isBot) =>
      _game.hesitation(_match, isBot);

  @override
  Future<void Function()> think(int seat) async {
    final bot = _bots[seat];
    final move = await _game.think(bot, _game.viewFor(_match, seat, bot));
    return () => _game.play(_match, seat, move);
  }

  @override
  Map<String, Object?> view(int seat, List<SeatInfo> seats) =>
      _game.snapshot(_match, seats, seat).toJson();
}
