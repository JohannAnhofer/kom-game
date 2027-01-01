import 'package:schnapsen_core/schnapsen_core.dart';

import 'card_sounds.dart' show CardSound;
import 'card_table_controller.dart';
import 'trick_table_controller.dart';
import 'widgets/playing_card.dart' show cardName;

/// Was alle am Tisch sehen, wenn mit [card] ein Paar für [eyes] Augen angesagt
/// wird; `null` ohne Ansage.
PairMeld? pairMeld(Card card, int eyes) => switch (schnapsenMate(card)) {
  final mate? when eyes > 0 => (mate: mate, eyes: eyes),
  _ => null,
};

/// Ein Tisch mit Schnapsen zu zweit.
class SchnapsenController
    extends TrickTableController<SchnapsenSnapshot, Card> {
  SchnapsenController({
    required super.first,
    required super.send,
    super.onNextRound,
    super.onRoundEnd,
    super.pace,
    super.quickSelect,
    super.watching,
  });

  static const int opponent = 1;

  /// Der abgespielte Stand der Runde.
  late SchnapsenBoard board;

  /// Die eigene Hand, wie sie gerade zu sehen ist. Gezogene Karten kommen
  /// erst dazu, wenn der Stich abgeräumt ist.
  List<Card> _hand = const [];

  /// Vor dem Zudrehen und dem Melden wird nachgefragt.
  bool confirmingClose = false;
  bool confirmingClaim = false;

  /// Eigene Punkte und die des Gegners.
  List<int> get scores => shown.scores;
  int get dealer => received.dealer;
  SchnapsenResult? get result => board.result;

  @override
  List<Card> get hand => _hand;

  @override
  List<Card> get sortedHand => schnapsenSorted(hand);

  @override
  bool get canSelect => stage == TableStage.yourTurn;

  @override
  Set<Card> get playableCards => canSelect
      ? schnapsenLegal(hand, led, board.trump, strict: board.strict).toSet()
      : const {};

  @override
  Suit get trump => board.trump;

  @override
  TablePlay<Card>? get winning => switch (pile) {
    [final first, final second]
        when schnapsenBeats(
          second.cards.single,
          first.cards.single,
          board.trump,
        ) =>
      second,
    _ => pile.firstOrNull,
  };

  bool get canSwap =>
      canSelect &&
      board.canSwap &&
      hand.contains(schnapsenCard(board.trump, Rank.jack));

  bool get canClose => canSelect && board.canClose;

  /// Was die gewählte Karte beim Ausspielen ansagt: 0, 20 oder 40.
  int get selectedMeld => led != null || selected.isEmpty
      ? 0
      : schnapsenMeld(selected.single, hand, board.trump);

  /// Ob 66 gemeldet werden darf, ob es stimmt oder nicht. Mit einem gewählten
  /// Paar zählt dessen Ansage schon mit.
  bool get canClaim =>
      canSelect &&
      board.canClaim(human) &&
      (selected.isEmpty || selectedMeld > 0);

  @override
  void toggle(Card card) {
    if (playableCards.contains(card)) confirmingClose = confirmingClaim = false;
    super.toggle(card);
  }

  /// Legt die gewählte Karte. Bei einer Ansage kommt vorher die Frage, ob damit
  /// auch 66 gemeldet wird: Danach wäre schon der Gegner dran.
  @override
  void playSelected() {
    if (selectedMeld > 0 && canClaim) {
      askToClaim(true);
    } else {
      super.playSelected();
    }
  }

  /// Sagt das gewählte Paar an, ohne 66 zu melden.
  void onlyMeld() {
    confirmingClaim = false;
    super.playSelected();
  }

  void _submit(SchnapsenMove move) {
    selected.clear();
    submit((at) => SchnapsenMoveMessage(at, move));
  }

  @override
  void submitCard(Card card) => _submit(SchnapsenMove.play(card));

  /// Tauscht den Trumpfbuben gegen die offene Trumpfkarte.
  void swap() {
    if (canSwap) _submit(SchnapsenMove.swap);
  }

  /// Fragt nach, ob wirklich zugedreht werden soll, oder lässt es bleiben.
  void askToClose(bool ask) {
    confirmingClose = ask && canClose;
    notifyListeners();
  }

  void close() {
    if (!canClose || !confirmingClose) return;
    confirmingClose = false;
    _submit(SchnapsenMove.close);
  }

  /// Fragt nach, ob wirklich 66 gemeldet werden sollen, oder lässt es bleiben.
  void askToClaim(bool ask) {
    confirmingClaim = ask && canClaim;
    notifyListeners();
  }

  void claim() {
    if (!canClaim || !confirmingClaim) return;
    confirmingClaim = false;
    _submit(SchnapsenMove.claim(selected.firstOrNull));
  }

  @override
  SchnapsenSnapshot parse(Map<String, Object?> body) =>
      SchnapsenSnapshot.fromJson(body);

  @override
  void setUpRound(SchnapsenSnapshot table) {
    board = SchnapsenBoard(table.turnUp);
    _hand = watching ? const [] : table.dealtHand;
    confirmingClose = confirmingClaim = false;
    dealtHandSize = schnapsenHand;
    handSizes = List.filled(schnapsenPlayers, schnapsenHand);
  }

  @override
  void introduceRound(SchnapsenSnapshot table) {
    active = 1 - table.dealer;
    final gives = does(table.dealer, tr('gibst', 'deal'), tr('gibt', 'deals'));
    message = active == human
        ? tr('$gives, du spielst an', '$gives, you lead')
        : tr(
            '$gives, ${nameOf(active!)} spielt an',
            '$gives, ${nameOf(active!)} leads',
          );
  }

  @override
  void enqueue(SchnapsenEvent event) {
    final p = event.player;
    final time = schnapsenShowTime(event).inMilliseconds;
    switch (event) {
      case SchnapsenPlayed(:final card, :final meld):
        addStep(time, () {
          board.apply(event);
          active = p;
          if (p == human) {
            freshCards = const {};
            _hand = [..._hand]..remove(card);
          }
          addToPile(p, [card], meld: pairMeld(card, meld));
          message = meld == 0
              ? null
              : does(
                  p,
                  tr('sagst $meld an', 'declare $meld'),
                  tr('sagt $meld an', 'declares $meld'),
                );
          notePlay([card]);
          if (meld > 0) {
            remark(TauntOccasion.melded, [p]);
          } else {
            remarkOnTrump(p, card, led: led);
          }
        });
      case SchnapsenTrickWon():
        addStep(time - TrickTableController.trickSweepTime, () {
          board.apply(event);
          active = null;
          message = trickMessage(p);
          if (result == null) remark(TauntOccasion.trickWon, [p]);
          _remarkOnResult();
        });
        addSweepSteps(p);
      case SchnapsenDrew(:final card):
        addStep(time, () {
          board.apply(event);
          handSizes[p]++;
          makeSound(CardSound.draw);
          if (p == human) {
            _hand = [..._hand, card!];
            freshCards = {card};
          }
        });
      case SchnapsenSwapped():
        addStep(time, () {
          final won = board.trumpCard;
          board.apply(event);
          makeSound(CardSound.draw);
          if (p == human) {
            _hand = [..._hand, won]..remove(board.trumpCard);
            freshCards = {won};
          }
          message = does(
            p,
            tr(
              'tauschst den Buben gegen ${cardName(won)}',
              'swap the jack for ${cardName(won)}',
            ),
            tr(
              'tauscht den Buben gegen ${cardName(won)}',
              'swaps the jack for ${cardName(won)}',
            ),
          );
        });
      case SchnapsenClaimed():
        addStep(time, () {
          board.apply(event);
          active = p;
          message = does(
            p,
            tr('meldest 66', 'claim 66'),
            tr('meldet 66', 'claims 66'),
          );
          _remarkOnResult();
        });
      case SchnapsenClosed():
        addStep(time, () {
          board.apply(event);
          makeSound(CardSound.play);
          message = does(
            p,
            tr('drehst zu', 'close the talon'),
            tr('dreht zu', 'closes the talon'),
          );
          remark(TauntOccasion.talonClosed, [p]);
          remark(TauntOccasion.othersClosed, [1 - p]);
        });
    }
  }

  void _remarkOnResult() {
    final winner = result?.winner;
    if (winner == null) return;
    remark(TauntOccasion.duelWon, [winner]);
    remark(TauntOccasion.duelLost, [1 - winner]);
  }
}
