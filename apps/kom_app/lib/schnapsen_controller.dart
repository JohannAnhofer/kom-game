import 'package:schnapsen_core/schnapsen_core.dart';

import 'card_sounds.dart' show CardSound;
import 'card_table_controller.dart';
import 'hosted_table_controller.dart';
import 'widgets/playing_card.dart' show cardName;

/// Was alle am Tisch sehen, wenn mit [card] ein Paar für [eyes] Augen angesagt
/// wird; `null` ohne Ansage.
PairMeld? pairMeld(Card card, int eyes) => switch (schnapsenMate(card)) {
  final mate? when eyes > 0 => (mate: mate, eyes: eyes),
  _ => null,
};

/// Ein Tisch mit Schnapsen zu zweit.
class SchnapsenController extends HostedTableController<SchnapsenSnapshot> {
  SchnapsenController({
    required super.first,
    required super.send,
    super.onNextRound,
    super.onRoundEnd,
    super.pace,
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
  Object handGroup(Card card) => card.suit;

  @override
  bool get canSelect => stage == TableStage.yourTurn;

  @override
  Set<Card> get playableCards => canSelect
      ? schnapsenLegal(hand, led, board.trump, strict: board.strict).toSet()
      : const {};

  /// Die angespielte Karte; `null` beim Anspielen.
  Card? get led => pile.firstOrNull?.cards.single;

  /// Die Karte, die den Stich gerade gewinnt.
  TablePlay? get winning => switch (pile) {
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

  /// Der erste Tipp wählt eine Karte, der zweite legt sie.
  @override
  void toggle(Card card) {
    if (!playableCards.contains(card)) return;
    confirmingClose = confirmingClaim = false;
    if (selected.contains(card)) {
      playSelected();
      return;
    }
    selected
      ..clear()
      ..add(card);
    notifyListeners();
  }

  /// Legt die gewählte Karte. Bei einer Ansage kommt vorher die Frage, ob damit
  /// auch 66 gemeldet wird: Danach wäre schon der Gegner dran.
  void playSelected() {
    if (selectedMeld > 0 && canClaim) {
      askToClaim(true);
    } else {
      _playSelected();
    }
  }

  /// Sagt das gewählte Paar an, ohne 66 zu melden.
  void onlyMeld() {
    confirmingClaim = false;
    _playSelected();
  }

  void _playSelected() {
    if (!canSelect || selected.isEmpty) return;
    final card = selected.single;
    selected.clear();
    submit((at) => SchnapsenMoveMessage(at, SchnapsenMove.play(card)));
  }

  /// Tauscht den Trumpfbuben gegen die offene Trumpfkarte.
  void swap() {
    if (!canSwap) return;
    selected.clear();
    submit((at) => SchnapsenMoveMessage(at, SchnapsenMove.swap));
  }

  /// Fragt nach, ob wirklich zugedreht werden soll, oder lässt es bleiben.
  void askToClose(bool ask) {
    confirmingClose = ask && canClose;
    notifyListeners();
  }

  void close() {
    if (!canClose || !confirmingClose) return;
    confirmingClose = false;
    submit((at) => SchnapsenMoveMessage(at, SchnapsenMove.close));
  }

  /// Fragt nach, ob wirklich 66 gemeldet werden sollen, oder lässt es bleiben.
  void askToClaim(bool ask) {
    confirmingClaim = ask && canClaim;
    notifyListeners();
  }

  void claim() {
    if (!canClaim || !confirmingClaim) return;
    confirmingClaim = false;
    final card = selected.firstOrNull;
    selected.clear();
    submit((at) => SchnapsenMoveMessage(at, SchnapsenMove.claim(card)));
  }

  @override
  SchnapsenSnapshot parse(Map<String, Object?> body) =>
      SchnapsenSnapshot.fromJson(body);

  @override
  List<SeatInfo> seatsOf(SchnapsenSnapshot table) => table.seats;

  @override
  int roundOf(SchnapsenSnapshot table) => table.roundNumber;

  @override
  List<SchnapsenEvent> eventsOf(SchnapsenSnapshot table) => table.events;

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
    final gives = _does(table.dealer, tr('gibst', 'deal'), tr('gibt', 'deals'));
    message = active == human
        ? tr('$gives, du spielst an', '$gives, you lead')
        : tr(
            '$gives, ${nameOf(active!)} spielt an',
            '$gives, ${nameOf(active!)} leads',
          );
  }

  /// „Du sagst“ oder „Resi sagt“.
  String _does(int player, String you, String other) =>
      player == human ? tr('Du $you', 'You $you') : '${nameOf(player)} $other';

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
              : _does(
                  p,
                  tr('sagst $meld an', 'declare $meld'),
                  tr('sagt $meld an', 'declares $meld'),
                );
          notePlay([card]);
          if (meld > 0) {
            remark(TauntOccasion.melded, [p]);
          } else if (pile.length == 2 &&
              card.suit == board.trump &&
              led!.suit != board.trump) {
            remark(TauntOccasion.trumped, [p]);
          }
        });
      case SchnapsenTrickWon():
        addStep(time - 600, () {
          board.apply(event);
          active = null;
          message = p == human
              ? tr('Dein Stich', 'Your trick')
              : tr('Stich für ${nameOf(p)}', 'Trick for ${nameOf(p)}');
          if (result == null) remark(TauntOccasion.trickWon, [p]);
          _remarkOnResult();
        });
        addStep(480, () => sweepTo = p);
        addStep(120, () {
          pile.clear();
          sweepTo = null;
          message = null;
        });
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
          message = _does(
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
          message = _does(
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
          message = _does(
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

  @override
  void settle(SchnapsenSnapshot table) {
    if (table.phase == SchnapsenPhase.playing) {
      awaitMove(table.toMove);
      if (table.events.isNotEmpty) message = null;
    } else {
      endRound(matchOver: table.phase == SchnapsenPhase.matchOver);
    }
  }
}
