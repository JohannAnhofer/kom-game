import 'package:flutter/foundation.dart';
import 'package:praesident_core/praesident_core.dart';

import 'card_table_controller.dart';
import 'round_log.dart';

export 'card_table_controller.dart';

/// Ein Tisch mit Präsident, egal ob die Partie auf diesem Gerät läuft oder bei
/// einem Gastgeber im WLAN. Auch [passed] und [places] zeigen immer den schon
/// abgespielten Stand.
abstract class TableController extends CardTableController {
  TableController({
    required super.pace,
    required this.quickSelect,
    super.watching,
  });

  static bool always() => true;

  final bool Function() quickSelect;

  final Set<int> passed = {};
  final Map<int, int> places = {};

  // --- Stand der Partie ----------------------------------------------------

  RuleSettings get rules;
  List<int> get scores;

  /// Platzierung der letzten abgeschlossenen Runde (Platz 1 zuerst).
  List<int>? get lastFinishOrder;

  /// Der Tausch, an dem der Mensch in dieser Runde beteiligt ist.
  ExchangeView? get exchange;

  /// Die zu schlagende Kombination; `null`, wenn neu angespielt wird.
  Combination? get currentCombination;

  /// Erlaubte Züge des Menschen, solange er dran ist.
  List<Combination> get legalPlays;

  List<Title>? get titles {
    final order = lastFinishOrder;
    return order == null ? null : titlesForFinishOrder(order);
  }

  List<int> get leaders => leadersByScore(scores);

  int get returnCount => exchange?.count ?? 0;

  @override
  List<Card> get sortedHand => sortedCards(hand);

  @override
  Object handGroup(Card card) => card.rank;

  @override
  Set<Card> get playableCards {
    if (stage != TableStage.yourTurn) return const {};
    final ranks = {
      for (final play in legalPlays)
        for (final c in play.cards) c.rank,
    };
    return hand.where((c) => ranks.contains(c.rank)).toSet();
  }

  @override
  bool get canSelect =>
      stage == TableStage.yourTurn || stage == TableStage.returnCards;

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

  @override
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

  // --- Abspielen -----------------------------------------------------------

  @override
  void clearTable() {
    super.clearTable();
    passed.clear();
    places.clear();
  }

  final Map<int, RoundLog> _logs = {};

  /// Das Protokoll der laufenden Runde. Es wächst beim Abspielen mit und
  /// verrät deshalb nichts im Voraus.
  RoundLog get _course {
    final log = _logs.putIfAbsent(
      roundNumber,
      () => RoundLog(
        roundNumber,
        nameOf,
        human: human,
        openingTitle: tr('Dein Tausch', 'Your exchange'),
        onlyLastTrick: true,
      ),
    );
    // Was zurückkommt, steht erst später fest.
    log.opening.clear();
    if (exchange case final ex?) {
      log.opening.addAll([
        (
          log.does(
            ex.from,
            tr('gibst ab', 'give away'),
            tr('gibt ab', 'gives away'),
          ),
          ex.forced,
        ),
        if (ex.returned case final returned?)
          (
            log.does(
              ex.to,
              tr('gibst zurück', 'give back'),
              tr('gibt zurück', 'gives back'),
            ),
            returned,
          ),
      ]);
    }
    return log;
  }

  /// Alle bisher miterlebten Runden, die laufende zuletzt.
  List<RoundLog> get roundLogs {
    final current = _course;
    for (final log in _logs.values) {
      log.isOver =
          log != current ||
          stage == TableStage.roundOver ||
          stage == TableStage.matchOver;
    }
    return [..._logs.values];
  }

  /// Zeit zum Austeilen und Umschauen, bevor [leader] anspielt.
  @protected
  void announceLeader(int leader) {
    // Nach dem Tausch sind die Karten längst ausgeteilt.
    final exchanged = switch (stage) {
      TableStage.exchanging ||
      TableStage.returnCards ||
      TableStage.exchangeResult => true,
      _ => false,
    };
    stage = TableStage.watching;
    active = leader;
    message = leader == human
        ? null
        : tr('${nameOf(leader)} spielt an', '${nameOf(leader)} leads');
    addDealSteps(shuffle: !exchanged);
  }

  /// Spielt [events] ab und ruft danach [onPlayedOut] auf.
  @protected
  void playBack(Iterable<RoundEvent> events) {
    events.forEach(_enqueue);
    runSteps();
  }

  /// Übernimmt [events] ohne Animation, z. B. nach einer Neuverbindung.
  @protected
  void skipThrough(Iterable<RoundEvent> events) {
    events.forEach(_enqueue);
    skipSteps();
  }

  void _enqueue(RoundEvent event) {
    final p = event.player;
    switch (event) {
      case PlayedEvent(:final combination):
        addStep(650, () {
          active = p;
          message = null;
          addToPile(p, combination.cards);
          _course.play(p, combination.cards);
          // Mit der Option „Wiedereinsteigen“ hebt ein Zug das Passen auf.
          if (!rules.passIsFinal) passed.clear();
          _remarkOnPlay(p, combination);
        });
      case PassedEvent(:final automatic):
        addStep(automatic ? 380 : 480, () {
          active = p;
          passed.add(p);
          _course.sitOut(p, tr('Gepasst', 'Passed'));
          if (p == human && automatic) {
            message = tr('Du hast nichts Höheres', 'You have nothing higher');
          }
          if (!automatic) {
            remark(TauntOccasion.scaredOff, [pile.last.player]);
          }
        });
      case TrickWonEvent():
        addStep(550, () => active = null);
        addStep(480, () {
          sweepTo = p;
          message = p == human
              ? tr('Der Stich gehört dir', 'The trick is yours')
              : tr('Stich für ${nameOf(p)}', 'Trick for ${nameOf(p)}');
          _course.win(p);
          remark(TauntOccasion.trickWon, [p]);
        });
        addStep(120, () {
          pile.clear();
          passed.clear();
          sweepTo = null;
          message = null;
        });
      case FinishedEvent(:final place):
        addStep(500, () {
          places[p] = place;
          _course.finish(p, place);
          if (p == human) {
            message = tr(
              'Du bist fertig: Platz ${place + 1}',
              'You are finished: place ${place + 1}',
            );
          }
          _remarkOnFinish(p, place);
        });
    }
  }

  void _remarkOnPlay(int p, Combination combination) {
    notePlay(combination.cards);
    if (combination.endsTrick) {
      remark(TauntOccasion.joker, [p]);
      remark(TauntOccasion.othersJoker, othersThan(p));
    } else if (combination.size >= 3) {
      remark(TauntOccasion.bigPlay, [p]);
    } else if (combination.rank == Rank.two) {
      remark(TauntOccasion.highPlay, [p]);
    }
    if (handSizes[p] == 1 || handSizes[p] == 2) {
      remark(TauntOccasion.almostDone, [p]);
    }
  }

  void _remarkOnFinish(int p, int place) {
    if (place == 0) {
      remark(TauntOccasion.finishedFirst, [p]);
      remark(TauntOccasion.othersFirst, othersThan(p));
    } else if (place == playerCount - 1) {
      remark(TauntOccasion.finishedLast, [p]);
      remark(TauntOccasion.othersLast, othersThan(p));
    } else {
      remark(TauntOccasion.finished, [p]);
    }
  }

  @override
  Duration scaled(Duration d) =>
      // Ist der Mensch schon fertig, läuft der Rest der Runde schneller.
      super.scaled(d) * (places.containsKey(human) ? 0.4 : 1);
}
