import 'dart:async';
import 'dart:collection';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:praesident_core/praesident_core.dart';

import 'bot_thinking.dart';
import 'game_setup.dart';

/// Eine Kombination, die im laufenden Stich auf dem Tisch liegt.
class TablePlay {
  const TablePlay(this.id, this.player, this.cards);
  final int id;
  final int player;
  final List<Card> cards;
}

/// Was der Spieler gerade tun kann.
enum TableStage {
  /// Die KI spielt oder eine Animation läuft.
  watching,
  yourTurn,

  /// Als Präsident oder Vize Karten zurückgeben.
  returnCards,

  /// Als Letzter oder Vorletzter sehen, was getauscht wurde.
  exchangeResult,
  roundOver,
  matchOver,
}

/// Verbindet den Spielkern mit der Oberfläche: der Mensch sitzt auf
/// Platz 0, alle anderen Plätze spielt die KI.
///
/// Der Spielkern rechnet Züge sofort. Damit man ihnen folgen kann, spielt
/// der Controller die Ereignisse nacheinander ab; [pile], [handSizes],
/// [passed] und [places] zeigen immer den schon abgespielten Stand.
class GameController extends ChangeNotifier {
  GameController(
    this.setup, {
    SavedGame? resumeFrom,
    Random? random,
    this.pace = _normalPace,
    this.quickSelect = _always,
    this.think = thinkInBackground,
    this.onRoundSaved,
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
    _startRound();
  }

  static double _normalPace() => 1;
  static bool _always() => true;

  static const int human = 0;
  static const _names = [
    'Du',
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

  /// Faktor für alle Wartezeiten, 0 = ohne Wartezeit.
  final double Function() pace;
  final bool Function() quickSelect;
  final BotThinking think;

  /// Wird nach jeder Runde aufgerufen; `null`, wenn die Partie vorbei ist.
  final void Function(SavedGame?)? onRoundSaved;

  late final Match match;
  late final List<Bot> bots;

  TableStage stage = TableStage.watching;

  // Abgespielter Stand des Tisches.
  final List<TablePlay> pile = [];
  final Set<int> passed = {};
  late List<int> handSizes;
  final Map<int, int> places = {};

  /// Wer gerade am Zug ist (hervorgehoben), sonst `null`.
  int? active;

  /// Der Stich wandert gerade zu diesem Spieler.
  int? sweepTo;

  /// Kurzer Hinweis über der Hand.
  String? message;

  /// Der Tausch, an dem der Mensch in dieser Runde beteiligt ist.
  Exchange? exchange;

  /// Karten, die durch den Tausch neu auf die Hand gekommen sind.
  Set<Card> freshCards = const {};

  /// Eigene Handkarten vor dem ersten Zug, bestimmt den Platz für die Hand.
  int dealtHandSize = 0;

  /// Vom Menschen ausgewählte Karten.
  final Set<Card> selected = {};

  final Queue<(Duration, VoidCallback)> _steps = Queue();
  Timer? _timer;
  int _seenEvents = 0;
  int _nextPlayId = 0;
  bool _disposed = false;

  RoundState? get round => match.round;

  String nameOf(int player) => _names[player];

  List<Card> get hand => match.hand(human);

  int get returnCount => exchange?.count ?? 0;

  /// Ränge, die gerade in einem erlaubten Zug vorkommen.
  Set<Rank> get playableRanks {
    if (stage != TableStage.yourTurn) return const {};
    return {
      for (final play in round!.legalPlays())
        for (final c in play.cards) c.rank,
    };
  }

  /// Die Auswahl ergibt eine Kombination, die gerade gelegt werden darf.
  Combination? get selectedPlay {
    if (stage != TableStage.yourTurn || selected.isEmpty) return null;
    final combo = Combination.tryCreate(selected.toList(), setup.settings);
    if (combo == null) return null;
    final current = round!.currentCombination;
    if (current != null && !combo.beats(current)) return null;
    return combo;
  }

  bool get canPass => stage == TableStage.yourTurn && round!.canPass;

  void toggle(Card card) {
    switch (stage) {
      case TableStage.returnCards:
        if (!selected.remove(card)) {
          selected.add(card);
          if (selected.length > returnCount) selected.remove(selected.first);
        }
      case TableStage.yourTurn:
        _toggleForPlay(card);
      default:
        return;
    }
    notifyListeners();
  }

  void _toggleForPlay(Card card) {
    final needed = round!.currentCombination?.size;
    final quick = quickSelect();
    if (selected.contains(card)) {
      if (quick && needed != null && !card.isJoker) {
        // Beim Bedienen zählt nur die ganze Kombination.
        selected.clear();
      } else {
        selected.remove(card);
      }
      return;
    }
    // Karten eines anderen Rangs passen nie dazu, außer Joker als Platzhalter.
    final wild = setup.settings.jokersAreWild;
    bool fits(Card c) =>
        c.rank == card.rank || (wild && (c.isJoker || card.isJoker));
    selected.removeWhere((c) => !fits(c));

    final joinsOthers = selected.isNotEmpty;
    if (!quick || joinsOthers) {
      selected.add(card);
      return;
    }
    final group = hand.where((c) => c.rank == card.rank && c != card);
    selected
      ..add(card)
      ..addAll(needed == null ? group : group.take(needed - 1));
  }

  void playSelected() {
    final combo = selectedPlay;
    if (combo == null) return;
    selected.clear();
    round!.play(human, combo.cards);
    _follow();
  }

  void pass() {
    if (!canPass) return;
    selected.clear();
    round!.pass(human);
    _follow();
  }

  void returnSelected() {
    if (stage != TableStage.returnCards || selected.length != returnCount) {
      return;
    }
    match.returnCards(human, selected.toList());
    selected.clear();
    _beginPlay();
  }

  /// Schließt die Anzeige des Tauschergebnisses.
  void confirmExchange() {
    if (stage == TableStage.exchangeResult) _beginPlay();
  }

  void nextRound() {
    if (stage == TableStage.roundOver) _startRound();
  }

  void _startRound() {
    match.startNextRound();
    _seenEvents = 0;
    pile.clear();
    passed.clear();
    places.clear();
    selected.clear();
    sweepTo = null;
    active = null;
    message = null;
    exchange = null;
    freshCards = const {};

    for (final ex in match.exchanges) {
      if (ex.from == human || ex.to == human) exchange = ex;
      if (ex.to != human) {
        match.returnCards(
          ex.to,
          bots[ex.to].chooseReturnCards(match.hand(ex.to), ex.count),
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
      freshCards = ex.forcedCards.toSet();
      stage = TableStage.returnCards;
    } else {
      freshCards = ex.returnedCards!.toSet();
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
    active = round!.toMove;
    message = active == human ? null : '${nameOf(active!)} spielt an';
    // Zeit zum Austeilen und Umschauen.
    stage = TableStage.watching;
    _steps.add((const Duration(milliseconds: 700), () {}));
    _follow();
  }

  /// Reiht neue Ereignisse des Spielkerns ein und spielt sie ab.
  void _follow() {
    stage = TableStage.watching;
    final events = round!.events;
    for (final e in events.skip(_seenEvents)) {
      _enqueue(e);
    }
    _seenEvents = events.length;
    notifyListeners();
    _runSteps();
  }

  void _enqueue(RoundEvent event) {
    void step(int ms, VoidCallback show) =>
        _steps.add((Duration(milliseconds: ms), show));
    final p = event.player;
    switch (event) {
      case PlayedEvent(:final combination):
        step(650, () {
          active = p;
          message = null;
          pile.add(TablePlay(_nextPlayId++, p, combination.cards));
          handSizes[p] -= combination.size;
          // Mit der Option „Wiedereinsteigen“ hebt ein Zug das Passen auf.
          if (!setup.settings.passIsFinal) passed.clear();
        });
      case PassedEvent(:final automatic):
        step(automatic ? 380 : 480, () {
          active = p;
          passed.add(p);
          if (p == human && automatic) message = 'Du hast nichts Höheres';
        });
      case TrickWonEvent():
        step(550, () => active = null);
        step(480, () {
          sweepTo = p;
          message = p == human
              ? 'Der Stich gehört dir'
              : 'Stich für ${nameOf(p)}';
        });
        step(120, () {
          pile.clear();
          passed.clear();
          sweepTo = null;
          message = null;
        });
      case FinishedEvent(:final place):
        step(500, () {
          places[p] = place;
          if (p == human) message = 'Du bist fertig: Platz ${place + 1}';
        });
    }
  }

  Duration _scaled(Duration d) {
    // Ist der Mensch schon fertig, läuft der Rest der Runde schneller.
    final factor = pace() * (places.containsKey(human) ? 0.4 : 1);
    return d * factor;
  }

  void _runSteps() {
    if (_disposed) return;
    if (_steps.isEmpty) {
      _proceed();
      return;
    }
    final (wait, show) = _steps.removeFirst();
    show();
    notifyListeners();
    _timer = Timer(_scaled(wait), _runSteps);
  }

  /// Alles ist abgespielt: Rundenende, Zug des Menschen oder Zug der KI.
  void _proceed() {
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
    if (_disposed) return;
    // Auch schnelle Züge brauchen einen Moment, damit man mitkommt.
    final rest = _scaled(const Duration(milliseconds: 350)) - started.elapsed;
    _timer = Timer(rest.isNegative ? Duration.zero : rest, () {
      if (_disposed) return;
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
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
