import 'dart:math';

import 'package:card_core/card_core.dart';

import 'bots.dart';
import 'match.dart';
import 'rules.dart';
import 'snapshot.dart';

/// Berechnet den Zug eines Bots.
typedef WhistThinking = Future<Card> Function(WhistBot bot, WhistView view);

/// Eine Karte ausspielen.
class WhistPlayMessage extends MoveMessage {
  WhistPlayMessage(MoveTime at, Card card) : super(at, name, [card.id]);
  static const name = 'play';
}

/// Die Karte aus [hand], die mit [message] gespielt wird. Wirft
/// [IllegalMoveException], wenn es keine ist.
Card playedCard(MoveMessage message, List<Card> hand) {
  if (message.action != WhistPlayMessage.name || message.cards.length != 1) {
    throw IllegalMoveException('Genau eine Karte ausspielen');
  }
  final id = message.cards.single;
  return hand.where((c) => c.id == id).firstOrNull ??
      (throw IllegalMoveException('Karte nicht auf der Hand'));
}

/// Klassisches Whist am gemeinsamen Tisch.
class WhistGame extends TableGame {
  const WhistGame({
    required this.settings,
    required this.createBot,
    this.think = _thinkNow,
    this.resume,
  });

  static const gameId = 'whist';

  static Future<Card> _thinkNow(WhistBot bot, WhistView view) async =>
      bot.chooseCard(view);

  final WhistRules settings;
  final WhistBot Function() createBot;
  final WhistThinking think;

  /// Setzt eine gespeicherte Partie fort, statt eine neue zu beginnen.
  final WhistMatch Function(Random random)? resume;

  @override
  String get id => gameId;

  @override
  int get minSize => whistPlayers;

  @override
  int get maxSize => whistPlayers;

  @override
  bool get hasPartners => true;

  @override
  Map<String, Object?> get rules => settings.toJson();

  @override
  TableMatch begin(int size, Random random) => _WhistTableMatch(
        resume?.call(random) ??
            WhistMatch(
              rules: settings,
              firstDealer: random.nextInt(whistPlayers),
              random: random,
            ),
        [for (var i = 0; i < whistPlayers; i++) createBot()],
        think,
      );
}

class _WhistTableMatch extends TableMatch {
  _WhistTableMatch(this._match, this._bots, this._think);

  final WhistMatch _match;
  final List<WhistBot> _bots;
  final WhistThinking _think;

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
  Duration displayTime(int from) {
    var time = Duration.zero;
    for (final e in _match.events.skip(from)) {
      time += switch (e) {
        WhistPlayed() => whistPlayTime,
        WhistTrickWon() => whistTrickTime,
      };
    }
    return time;
  }

  @override
  Future<void Function()> think(int seat) async {
    final card = await _think(_bots[seat], WhistView.of(_match, seat));
    return () => _match.play(seat, card);
  }

  @override
  Map<String, Object?> view(int seat, List<SeatInfo> seats) =>
      WhistSnapshot.of(_match, seats, seat).toJson();
}

/// So lange zeigen die Geräte eine gelegte Karte, bevor es weitergeht.
const whistPlayTime = Duration(milliseconds: 520);

/// So lange dauert es, bis ein fertiger Stich abgeräumt ist.
const whistTrickTime = Duration(milliseconds: 1500);
