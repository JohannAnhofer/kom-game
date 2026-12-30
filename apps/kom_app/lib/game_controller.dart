import 'dart:async';
import 'dart:math';

import 'package:kom_games/kom_games.dart';
import 'package:praesident_core/praesident_core.dart';

import 'table_controller.dart';

/// Eine Partie auf diesem Gerät: Alle Plätze außer dem des Menschen spielt
/// die KI.
class GameController extends TableController {
  GameController(
    this.setup, {
    SavedGame? resumeFrom,
    Random? random,
    super.pace = CardTableController.normalPace,
    super.quickSelect = TableController.always,
    this.think = thinkInBackground,
    this.onRoundSaved,
    String? ownPicture,
  }) : _random = random ?? Random() {
    match =
        resumeFrom?.toMatch(_random) ??
        Match(
          playerCount: setup.players,
          settings: setup.settings,
          random: _random,
        );
    bots = [
      for (var p = 0; p < setup.players; p++) setup.level.create(_random),
    ];
    _faces = drawFaces(setup.players, Random(), taken: {?ownPicture});
    _startRound();
  }

  static List<String> get _names => [
    tr('Du', 'You'),
    'Resi',
    'Franz',
    'Lisl',
    'Toni',
    'Vroni',
    'Sepp',
    'Gretl',
  ];

  final GameSetup setup;
  final Random _random;
  final BotThinking think;

  /// Wird nach jeder Runde aufgerufen; `null`, wenn die Partie vorbei ist.
  final void Function(SavedGame?)? onRoundSaved;

  late final Match match;
  late final List<Bot> bots;
  late final List<String> _faces;

  Timer? _botTimer;
  Timer? _replyTimer;
  int _seenEvents = 0;

  @override
  ExchangeView? exchange;

  RoundState? get round => match.round;

  @override
  RuleSettings get rules => setup.settings;

  @override
  int get playerCount => match.playerCount;

  @override
  int get roundNumber => match.roundNumber;

  @override
  List<int> get scores => match.scores;

  @override
  List<int>? get lastFinishOrder => match.lastFinishOrder;

  @override
  List<Card> get hand => match.hand(human);

  @override
  Combination? get currentCombination => round?.currentCombination;

  @override
  List<Combination> get legalPlays => round?.legalPlays() ?? const [];

  @override
  String nameOf(int player) => _names[player];

  @override
  String? pictureOf(int player) => player == human ? null : _faces[player];

  @override
  void submitPlay(List<Card> cards) {
    round!.play(human, cards);
    _follow();
  }

  @override
  void submitPass() {
    round!.pass(human);
    _follow();
  }

  @override
  void submitReturn(List<Card> cards) {
    match.returnCards(human, cards);
    final ExchangeView(:from, :to, :forced) = exchange!;
    exchange = ExchangeView(
      from: from,
      to: to,
      forced: forced,
      returned: cards,
    );
    _beginPlay();
  }

  @override
  void confirmExchange() {
    if (stage == TableStage.exchangeResult) _beginPlay();
  }

  @override
  void nextRound() {
    if (stage == TableStage.roundOver) _startRound();
  }

  @override
  bool isBot(int player) => player != human;

  @override
  void taunt(Taunt taunt) {
    taunts.say(human, taunt);
    final reply = replyToTaunt(taunt, [...othersThan(human)], _random);
    if (reply == null) return;
    _replyTimer?.cancel();
    _replyTimer = Timer(
      tauntReplyTime,
      () => taunts.say(reply.seat, reply.taunt),
    );
  }

  void _startRound() {
    match.startNextRound();
    _seenEvents = 0;
    beginTalk(match.roundNumber);
    clearTable();
    exchange = null;

    for (final ex in match.exchanges) {
      if (ex.to != human) {
        match.returnCards(
          ex.to,
          bots[ex.to].chooseReturnCards(match.hand(ex.to), ex.count),
        );
      }
      if (ex.from == human || ex.to == human) {
        exchange = ExchangeView(
          from: ex.from,
          to: ex.to,
          forced: ex.forcedCards,
          returned: ex.returnedCards,
        );
      }
    }
    _syncHandSizes();
    final ex = exchange;
    if (ex == null) {
      _beginPlay();
      return;
    }
    if (ex.to == human) {
      freshCards = ex.forced.toSet();
      stage = TableStage.returnCards;
    } else {
      freshCards = ex.returned!.toSet();
      stage = TableStage.exchangeResult;
    }
    notifyListeners();
  }

  void _syncHandSizes() {
    dealtHandSize = hand.length;
    handSizes = [
      for (var p = 0; p < match.playerCount; p++) match.hand(p).length,
    ];
  }

  void _beginPlay() {
    freshCards = const {};
    _syncHandSizes();
    announceLeader(round!.toMove);
    _follow();
  }

  /// Spielt neue Ereignisse des Spielkerns ab.
  void _follow() {
    final events = round!.events;
    final fresh = events.skip(_seenEvents).toList();
    _seenEvents = events.length;
    playBack(fresh);
  }

  /// Rundenende, Zug des Menschen oder Zug der KI.
  @override
  void onPlayedOut() {
    if (match.checkRoundEnd()) {
      final over = match.phase == MatchPhase.matchOver;
      stage = over ? TableStage.matchOver : TableStage.roundOver;
      active = null;
      message = null;
      onRoundSaved?.call(
        over
            ? null
            : SavedGame(
                setup: setup,
                completedRounds: match.roundNumber,
                scores: List.of(match.scores),
                lastFinishOrder: match.lastFinishOrder!,
              ),
      );
      notifyListeners();
      return;
    }
    active = round!.toMove;
    if (active == human) {
      stage = TableStage.yourTurn;
      message = null;
      notifyListeners();
    } else {
      notifyListeners();
      unawaited(_botTurn(round!, active!));
    }
  }

  Future<void> _botTurn(RoundState r, int seat) async {
    final started = Stopwatch()..start();
    final move = await think(bots[seat], PlayerView.fromRound(r, seat));
    if (disposed) return;
    // Auch schnelle Züge brauchen einen Moment, damit man mitkommt.
    final rest = scaled(const Duration(milliseconds: 350)) - started.elapsed;
    _botTimer = Timer(rest.isNegative ? Duration.zero : rest, () {
      if (disposed) return;
      if (move.isPass) {
        r.pass(seat);
      } else {
        r.play(seat, move.cards!);
      }
      _follow();
    });
  }

  @override
  void dispose() {
    _botTimer?.cancel();
    _replyTimer?.cancel();
    super.dispose();
  }
}
