import 'package:praesident_core/praesident_core.dart';

import 'card_table_controller.dart';
import 'hosted_table_controller.dart';
import 'round_log.dart';

/// Ein Tisch mit Präsident. Auch [passed] und [places] zeigen immer den schon
/// abgespielten Stand.
class PraesidentController
    extends HostedTableController<PraesidentSnapshot, Card>
    with KeepsRoundLogs {
  PraesidentController({
    required super.first,
    required super.send,
    super.onNextRound,
    super.onRoundEnd,
    super.pace,
    super.quickSelect,
    super.watching,
  });

  final Set<int> passed = {};
  final Map<int, int> places = {};

  // --- Stand der Partie ----------------------------------------------------

  RuleSettings get rules => received.rules;
  List<int> get scores => shown.scores;

  /// Platzierung der letzten abgeschlossenen Runde (Platz 1 zuerst).
  List<int>? get lastFinishOrder => shown.lastFinishOrder;

  List<Title>? get titles => switch (lastFinishOrder) {
    final order? => titlesForFinishOrder(order),
    null => null,
  };

  List<int> get leaders => leadersByScore(scores);

  /// Der Tausch, an dem der Mensch in dieser Runde beteiligt ist.
  ExchangeView? get exchange => received.exchange;
  int get returnCount => exchange?.count ?? 0;

  @override
  List<Card> get hand => received.hand;

  @override
  List<Card> get sortedHand => sortedCards(hand);

  @override
  Object handGroup(Card card) => card.rank;

  /// Die zu schlagende Kombination; `null`, wenn neu angespielt wird.
  Combination? get currentCombination => received.current;

  /// Erlaubte Züge des Menschen, solange er dran ist.
  List<Combination> get legalPlays => received.legalPlays;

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

  /// Schickt einen Zug mit den gewählten Karten.
  void _submit(MoveMessage Function(MoveTime at, List<int> cards) move) {
    final cards = [for (final c in selected) c.id];
    selected.clear();
    submit((at) => move(at, cards));
  }

  void playSelected() {
    if (selectedPlay != null) _submit(PlayMessage.new);
  }

  void pass() {
    if (canPass) _submit((at, _) => PassMessage(at));
  }

  void returnSelected() {
    if (stage == TableStage.returnCards && selected.length == returnCount) {
      _submit(ReturnMessage.new);
    }
  }

  /// Schließt die Anzeige des Tauschergebnisses.
  void confirmExchange() {
    if (stage == TableStage.exchangeResult) release();
  }

  // --- Abspielen -----------------------------------------------------------

  @override
  PraesidentSnapshot parse(Map<String, Object?> body) =>
      PraesidentSnapshot.fromJson(body);

  @override
  void clearTable() {
    super.clearTable();
    passed.clear();
    places.clear();
  }

  @override
  void setUpRound(PraesidentSnapshot table) => _countCards(table);

  /// Kartenzahlen vor dem ersten Zug der Runde.
  void _countCards(PraesidentSnapshot table) {
    final sizes = List.of(table.handSizes);
    for (final e in table.events) {
      if (e is PlayedEvent) sizes[e.player] += e.combination.size;
    }
    handSizes = sizes;
    dealtHandSize = watching ? 0 : sizes[human];
  }

  /// Wer abgeben musste, sieht zuerst in Ruhe, was er dafür bekommen hat.
  @override
  bool holdsBack(PraesidentSnapshot table) {
    final ex = table.exchange;
    final returned = ex?.returned;
    if (returned == null || ex!.from != human) return false;
    _countCards(table);
    freshCards = returned.toSet();
    stage = TableStage.exchangeResult;
    message = null;
    return true;
  }

  @override
  void introduceRound(PraesidentSnapshot table) {
    freshCards = const {};
    // Durch den Tausch haben sich die Karten noch geändert.
    _countCards(table);
    final leader = table.events.firstOrNull?.player ?? table.toMove;
    active = leader;
    message = leader == null || leader == human
        ? null
        : tr('${nameOf(leader)} spielt an', '${nameOf(leader)} leads');
  }

  @override
  void enqueue(RoundEvent event) {
    final p = event.player;
    switch (event) {
      case PlayedEvent(:final combination):
        addStep(650, () {
          active = p;
          message = null;
          addToPile(p, combination.cards);
          course.play(p, combination.cards);
          // Mit der Option „Wiedereinsteigen“ hebt ein Zug das Passen auf.
          if (!rules.passIsFinal) passed.clear();
          _remarkOnPlay(p, combination);
        });
      case PassedEvent(:final automatic):
        addStep(automatic ? 380 : 480, () {
          active = p;
          passed.add(p);
          course.sitOut(p, tr('Gepasst', 'Passed'));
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
          course.win(p);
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
          course.finish(p, place);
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
  void settle(PraesidentSnapshot table) {
    if (table.phase != MatchPhase.exchange) {
      super.settle(table);
      if (stage == TableStage.yourTurn) message = null;
      return;
    }
    _countCards(table);
    if (table.returning.contains(human)) {
      stage = TableStage.returnCards;
      freshCards = table.exchange!.forced.toSet();
      message = null;
      return;
    }
    stage = TableStage.exchanging;
    freshCards = const {};
    final names = table.returning.map(nameOf).join(tr(' und ', ' and '));
    message = table.returning.length == 1
        ? tr('$names sucht noch Karten aus', '$names is still choosing cards')
        : tr(
            '$names suchen noch Karten aus',
            '$names are still choosing cards',
          );
  }

  @override
  bool get hasFinished => places.containsKey(human);

  // --- Protokoll -----------------------------------------------------------

  @override
  String get openingTitle => tr('Dein Tausch', 'Your exchange');

  @override
  RoundLog get course {
    final log = super.course;
    // Was zurückkommt, steht erst später fest.
    log.opening.clear();
    if (exchange case final ex?) {
      log.opening.addAll([
        (
          does(
            ex.from,
            tr('gibst ab', 'give away'),
            tr('gibt ab', 'gives away'),
          ),
          ex.forced,
        ),
        if (ex.returned case final returned?)
          (
            does(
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
}
