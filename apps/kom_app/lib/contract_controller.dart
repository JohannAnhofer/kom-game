import 'package:schnapsen_core/schnapsen_core.dart';

import 'card_table_controller.dart';
import 'hosted_table_controller.dart';
import 'widgets/playing_card.dart' show suitName;

/// Ein Tisch mit Schnapsen zu dritt, mit Ansagen.
class ContractController extends HostedTableController<ContractSnapshot> {
  ContractController({
    required super.first,
    required super.send,
    super.onNextRound,
    super.onRoundEnd,
    super.pace,
  });

  static const int human = CardTableController.human;

  /// Der abgespielte Stand der Runde.
  late ContractBoard board;

  /// Die eigene Hand, wie sie gerade zu sehen ist.
  List<Card> _hand = const [];

  /// Das Spiel, das der Mensch gleich ansagen will.
  Contract? chosen;

  List<int> get scores => shown.scores;
  int get dealer => received.dealer;

  /// Die eigene Seite: 0 als Alleinspieler, sonst 1.
  int get ownSide => board.sideOf(human);

  bool get _yours => stage == TableStage.yourTurn;

  /// Was der Mensch gerade zu tun hat, sonst `null`.
  ContractStep? get task => _yours ? board.step : null;

  @override
  List<Card> get hand => _hand;

  @override
  List<Card> get sortedHand => schnapsenSorted(hand);

  @override
  Object handGroup(Card card) => card.suit;

  @override
  bool get canSelect => _yours && task != ContractStep.bid;

  @override
  Set<Card> get playableCards => switch (task) {
    ContractStep.play =>
      board.contract.legal(hand, board.trickCards, board.trump).toSet(),
    ContractStep.discard => contractDiscardable(board, hand).toSet(),
    ContractStep.nameTrump || ContractStep.bid => hand.toSet(),
    ContractStep.done || null => const {},
  };

  List<Contract> get biddable => task == ContractStep.bid
      ? contractBiddable(board, human, hand)
      : const [];

  /// Die Karte, die den Stich gerade gewinnt.
  TablePlay? get winning => pile.isEmpty
      ? null
      : pile[board.contract.winner([
          for (final p in pile) p.cards.single,
        ], board.trump)];

  /// Was die gewählte Karte beim Ausspielen ansagt: 0, 20 oder 40.
  int get selectedMeld => task != ContractStep.play || selected.isEmpty
      ? 0
      : contractMeld(board, selected.single, hand);

  /// Ob die Auswahl für den nächsten Zug reicht.
  bool get canConfirm => switch (task) {
    ContractStep.discard => selected.length == ContractBoard.talonSize,
    ContractStep.nameTrump || ContractStep.play => selected.length == 1,
    _ => false,
  };

  @override
  void toggle(Card card) {
    if (!canSelect || !playableCards.contains(card)) return;
    if (task == ContractStep.discard) {
      if (!selected.remove(card)) {
        if (canConfirm) selected.remove(selected.first);
        selected.add(card);
      }
    } else if (selected.contains(card)) {
      // Der zweite Tipp auf eine Karte legt sie.
      if (task == ContractStep.play) {
        confirm();
        return;
      }
      selected.clear();
    } else {
      selected
        ..clear()
        ..add(card);
    }
    notifyListeners();
  }

  /// Führt den Zug mit den gewählten Karten aus.
  void confirm() {
    if (!canConfirm) return;
    final cards = selected.toList();
    _submit(switch (task!) {
      ContractStep.nameTrump => ContractMove.trump(cards.single),
      ContractStep.discard => ContractMove.discard(cards),
      _ => ContractMove.play(cards.single),
    });
  }

  /// Lässt die vierte Karte den Trumpf bestimmen.
  void turnUp() {
    if (task == ContractStep.nameTrump) _submit(ContractMove.trump());
  }

  void choose(Contract contract) {
    if (!biddable.contains(contract)) return;
    chosen = chosen == contract ? null : contract;
    notifyListeners();
  }

  /// Sagt das gewählte Spiel an, ohne Wahl „weiter“.
  void bid() {
    if (task == ContractStep.bid) _submit(ContractMove.bid(chosen));
  }

  void _submit(ContractMove move) {
    selected.clear();
    chosen = null;
    submit((at) => ContractMoveMessage(at, move));
  }

  @override
  ContractSnapshot parse(Map<String, Object?> body) =>
      ContractSnapshot.fromJson(body);

  @override
  List<SeatInfo> seatsOf(ContractSnapshot table) => table.seats;

  @override
  int roundOf(ContractSnapshot table) => table.roundNumber;

  @override
  List<ContractEvent> eventsOf(ContractSnapshot table) => table.events;

  @override
  void setUpRound(ContractSnapshot table) {
    board = ContractBoard(caller: table.caller);
    _hand = [...table.dealt.take(ContractBoard.firstCards)];
    chosen = null;
    dealtHandSize = ContractBoard.handSize + ContractBoard.talonSize;
    handSizes = List.filled(ContractBoard.players, ContractBoard.handSize);
  }

  @override
  void introduceRound(ContractSnapshot table) {
    active = table.caller;
    message = _does(
      table.caller,
      'bestimmst den Trumpf',
      'bestimmt den Trumpf',
    );
  }

  /// „Du sagst“ oder „Resi sagt“.
  String _does(int player, String you, String other) =>
      player == human ? 'Du $you' : '${nameOf(player)} $other';

  @override
  void enqueue(ContractEvent event) {
    final p = event.player;
    final time = contractShowTime(event).inMilliseconds;
    switch (event) {
      case ContractTrumpNamed(:final suit, :final turned):
        addStep(time, () {
          board.apply(event);
          active = p;
          _hand = [...received.dealt];
          final name = suitName(suit);
          message = turned == null
              ? _does(p, 'rufst $name', 'ruft $name')
              : _does(p, 'schlägst auf: $name', 'schlägt auf: $name');
        });
      case ContractBid(:final contract):
        addStep(time, () {
          board.apply(event);
          active = p;
          message = '${nameOf(p)}: ${contract?.label ?? 'weiter'}';
        });
      case ContractTalonTaken(:final cards):
        addStep(time, () {
          board.apply(event);
          active = p;
          if (cards != null) {
            _hand = [..._hand, ...cards];
            freshCards = cards.toSet();
          }
          final what = board.contract == Contract.normal
              ? 'allein'
              : board.contract.label;
          message = _does(p, 'spielst $what', 'spielt $what');
        });
      case ContractDiscarded(:final cards):
        addStep(time, () {
          board.apply(event);
          freshCards = const {};
          message = null;
          if (cards == null) return;
          _hand = [
            for (final c in _hand)
              if (!cards.contains(c)) c,
          ];
        });
      case ContractPlayed(:final card, :final meld):
        addStep(time, () {
          final led = board.trick.firstOrNull?.card;
          board.apply(event);
          active = p;
          if (p == human) _hand = [..._hand]..remove(card);
          addToPile(p, [card]);
          message = meld == 0
              ? null
              : _does(p, 'sagst $meld an', 'sagt $meld an');
          notePlay([card]);
          if (meld > 0) {
            remark(TauntOccasion.melded, [p]);
          } else if (led != null &&
              led.suit != board.trump &&
              card.suit == board.trump &&
              winning!.player == p) {
            remark(TauntOccasion.trumped, [p]);
          }
          _remarkOnResult();
        });
      case ContractTrickWon():
        addStep(time - 600, () {
          board.apply(event);
          active = null;
          message = p == human ? 'Dein Stich' : 'Stich für ${nameOf(p)}';
          if (board.result == null) remark(TauntOccasion.trickWon, [p]);
          _remarkOnResult();
        });
        addStep(480, () => sweepTo = p);
        addStep(120, () {
          pile.clear();
          sweepTo = null;
          message = null;
        });
    }
  }

  void _remarkOnResult() {
    final result = board.result;
    if (result == null) return;
    bool won(int p) => (p == board.declarer) == result.declarerWon;
    remark(TauntOccasion.duelWon, _players.where(won));
    remark(TauntOccasion.duelLost, _players.where((p) => !won(p)));
  }

  static const _players = [0, 1, 2];

  @override
  void settle(ContractSnapshot table) {
    if (table.phase == SchnapsenPhase.playing) {
      awaitMove(board.toMove);
      if (table.events.isNotEmpty) message = null;
    } else {
      endRound(matchOver: table.phase == SchnapsenPhase.matchOver);
    }
  }
}
