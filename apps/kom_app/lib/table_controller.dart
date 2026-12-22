import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:praesident_core/praesident_core.dart';

/// Eine Kombination, die im laufenden Stich auf dem Tisch liegt.
class TablePlay {
  const TablePlay(this.id, this.player, this.cards);
  final int id;
  final int player;
  final List<Card> cards;
}

/// Was der Spieler gerade tun kann.
enum TableStage {
  /// Andere spielen oder eine Animation läuft.
  watching,
  yourTurn,

  /// Die anderen tauschen noch Karten.
  exchanging,

  /// Als Präsident oder Vize Karten zurückgeben.
  returnCards,

  /// Als Letzter oder Vorletzter sehen, was getauscht wurde.
  exchangeResult,
  roundOver,
  matchOver,
}

/// Was die Oberfläche über einen Tisch wissen muss, egal ob die Partie auf
/// diesem Gerät läuft oder bei einem Gastgeber im WLAN. Der Mensch vor dem
/// Gerät sitzt immer auf Platz 0.
///
/// Züge stehen sofort fest. Damit man ihnen folgen kann, werden die
/// Ereignisse nacheinander abgespielt; [pile], [handSizes], [passed] und
/// [places] zeigen immer den schon abgespielten Stand.
abstract class TableController extends ChangeNotifier {
  TableController({required this.pace, required this.quickSelect});

  static double normalPace() => 1;
  static bool always() => true;

  static const int human = 0;

  /// Faktor für alle Wartezeiten, 0 = ohne Wartezeit.
  final double Function() pace;
  final bool Function() quickSelect;

  TableStage stage = TableStage.watching;

  // Abgespielter Stand des Tisches.
  final List<TablePlay> pile = [];
  final Set<int> passed = {};
  List<int> handSizes = const [];
  final Map<int, int> places = {};

  /// Wer gerade am Zug ist (hervorgehoben), sonst `null`.
  int? active;

  /// Der Stich wandert gerade zu diesem Spieler.
  int? sweepTo;

  /// Kurzer Hinweis über der Hand.
  String? message;

  /// Karten, die durch den Tausch neu auf die Hand gekommen sind.
  Set<Card> freshCards = const {};

  /// Eigene Handkarten vor dem ersten Zug, bestimmt den Platz für die Hand.
  int dealtHandSize = 0;

  /// Vom Menschen ausgewählte Karten.
  final Set<Card> selected = {};

  final Queue<(Duration, VoidCallback)> _steps = Queue();
  Timer? _timer;
  int _nextPlayId = 0;

  @protected
  bool disposed = false;

  // --- Stand der Partie ----------------------------------------------------

  RuleSettings get rules;
  int get playerCount;
  int get roundNumber;
  List<int> get scores;

  /// Platzierung der letzten abgeschlossenen Runde (Platz 1 zuerst).
  List<int>? get lastFinishOrder;
  List<Card> get hand;

  /// Der Tausch, an dem der Mensch in dieser Runde beteiligt ist.
  ExchangeView? get exchange;

  /// Die zu schlagende Kombination; `null`, wenn neu angespielt wird.
  Combination? get currentCombination;

  /// Erlaubte Züge des Menschen, solange er dran ist.
  List<Combination> get legalPlays;

  String nameOf(int player);

  /// Zusatz unter dem Namen, z. B. wenn die Verbindung weg ist.
  String? noteOf(int player) => null;

  List<Title>? get titles {
    final order = lastFinishOrder;
    return order == null ? null : titlesForFinishOrder(order);
  }

  List<int> get leaders => leadersByScore(scores);

  int get returnCount => exchange?.count ?? 0;

  /// Ränge, die gerade in einem erlaubten Zug vorkommen.
  Set<Rank> get playableRanks {
    if (stage != TableStage.yourTurn) return const {};
    return {
      for (final play in legalPlays)
        for (final c in play.cards) c.rank,
    };
  }

  /// Die Auswahl ergibt eine Kombination, die gerade gelegt werden darf.
  Combination? get selectedPlay {
    if (stage != TableStage.yourTurn || selected.isEmpty) return null;
    final combo = Combination.tryCreate(selected.toList(), rules);
    if (combo == null) return null;
    final current = currentCombination;
    if (current != null && !combo.beats(current)) return null;
    return combo;
  }

  bool get canPass =>
      stage == TableStage.yourTurn && currentCombination != null;

  // --- Was der Mensch tut --------------------------------------------------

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
    final needed = currentCombination?.size;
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
    final wild = rules.jokersAreWild;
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
    submitPlay(combo.cards);
  }

  void pass() {
    if (!canPass) return;
    selected.clear();
    submitPass();
  }

  void returnSelected() {
    if (stage != TableStage.returnCards || selected.length != returnCount) {
      return;
    }
    final cards = selected.toList();
    selected.clear();
    submitReturn(cards);
  }

  @protected
  void submitPlay(List<Card> cards);

  @protected
  void submitPass();

  @protected
  void submitReturn(List<Card> cards);

  /// Schließt die Anzeige des Tauschergebnisses.
  void confirmExchange();

  void nextRound();

  // --- Abspielen -----------------------------------------------------------

  /// Räumt den Tisch für eine neue Runde ab.
  @protected
  void clearTable() {
    pile.clear();
    passed.clear();
    places.clear();
    selected.clear();
    sweepTo = null;
    active = null;
    message = null;
    freshCards = const {};
  }

  /// Zeit zum Austeilen und Umschauen, bevor [leader] anspielt.
  @protected
  void announceLeader(int leader) {
    stage = TableStage.watching;
    active = leader;
    message = leader == human ? null : '${nameOf(leader)} spielt an';
    _steps.add((const Duration(milliseconds: 700), () {}));
  }

  /// Spielt [events] ab und ruft danach [onPlayedOut] auf.
  @protected
  void playBack(Iterable<RoundEvent> events) {
    stage = TableStage.watching;
    events.forEach(_enqueue);
    notifyListeners();
    _runSteps();
  }

  /// Übernimmt [events] ohne Animation, z. B. nach einer Neuverbindung.
  @protected
  void skipThrough(Iterable<RoundEvent> events) {
    events.forEach(_enqueue);
    while (_steps.isNotEmpty) {
      _steps.removeFirst().$2();
    }
    message = null;
  }

  /// Alles ist abgespielt: Wie geht es weiter?
  @protected
  void onPlayedOut();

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
          if (!rules.passIsFinal) passed.clear();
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

  @protected
  Duration scaled(Duration d) {
    // Ist der Mensch schon fertig, läuft der Rest der Runde schneller.
    final factor = pace() * (places.containsKey(human) ? 0.4 : 1);
    return d * factor;
  }

  void _runSteps() {
    if (disposed) return;
    if (_steps.isEmpty) {
      onPlayedOut();
      return;
    }
    final (wait, show) = _steps.removeFirst();
    show();
    notifyListeners();
    _timer = Timer(scaled(wait), _runSteps);
  }

  @override
  void dispose() {
    disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
