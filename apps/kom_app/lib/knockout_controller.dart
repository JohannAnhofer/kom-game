import 'package:whist_core/whist_core.dart';

import 'card_table_controller.dart';
import 'hosted_table_controller.dart';
import 'widgets/playing_card.dart' show suitName;

/// Ein Tisch mit Knock-out-Whist.
class KnockoutController extends HostedTableController<KnockoutSnapshot> {
  KnockoutController({
    required super.first,
    required super.send,
    super.onNextRound,
    super.onRoundEnd,
    super.pace,
    super.watching,
  });

  /// Der abgespielte Stand der Runde.
  late KnockoutBoard board;

  KnockoutStart get start => board.start;

  /// Wie es nach der Runde für jeden weitergeht. Während der Runde nicht
  /// anzeigen, es verrät ihren Ausgang.
  List<KnockoutStanding> get standing => received.standing;

  /// Ob [player] in dieser Runde mitspielt.
  bool isIn(int player) => player >= 0 && start.isIn(player);

  @override
  List<Card> get hand => received.hand;

  @override
  List<Card> get sortedHand => whistSorted(hand);

  @override
  Object handGroup(Card card) => card.suit;

  bool get _yours => stage == TableStage.yourTurn;

  /// Der Mensch bestimmt gerade den Trumpf.
  bool get canNameTrump => _yours && board.trump == null;

  /// Der Mensch darf seine Gnadenkarte aufheben.
  bool get canHold => _yours && board.mayHold(human);

  @override
  bool get canSelect => _yours && board.trump != null;

  @override
  Set<Card> get playableCards =>
      canSelect ? whistLegal(hand, board.led).toSet() : const {};

  /// Die Karte, die den Stich gerade gewinnt.
  TablePlay? get winning => pile.isEmpty
      ? null
      : pile[whistWinner([for (final p in pile) p.cards.single], board.trump!)];

  /// Der erste Tipp wählt eine Karte, der zweite legt sie.
  @override
  void toggle(Card card) {
    if (!playableCards.contains(card)) return;
    if (selected.contains(card)) {
      playSelected();
      return;
    }
    selected
      ..clear()
      ..add(card);
    notifyListeners();
  }

  void _submit(KnockoutMove move) {
    selected.clear();
    submit((at) => KnockoutMoveMessage(at, move));
  }

  void playSelected() {
    if (canSelect && selected.isNotEmpty) {
      _submit(KnockoutPlay(selected.single));
    }
  }

  void hold() {
    if (canHold) _submit(const KnockoutHold());
  }

  void nameTrump(Suit suit) {
    if (canNameTrump) _submit(KnockoutTrump(suit));
  }

  @override
  KnockoutSnapshot parse(Map<String, Object?> body) =>
      KnockoutSnapshot.fromJson(body);

  @override
  List<SeatInfo> seatsOf(KnockoutSnapshot table) => table.seats;

  @override
  int roundOf(KnockoutSnapshot table) => table.roundNumber;

  @override
  List<KnockoutEvent> eventsOf(KnockoutSnapshot table) => table.events;

  @override
  void setUpRound(KnockoutSnapshot table) {
    board = KnockoutBoard(table.start);
    // Der Platz für die Hand bleibt die ganze Partie gleich.
    dealtHandSize = knockoutFirstHand;
    handSizes = List.of(table.start.handSizes);
  }

  @override
  void introduceRound(KnockoutSnapshot table) {
    active = board.toMove;
    message = board.trump == null
        ? null
        : tr(
            '${suitName(board.trump!)} ist Trumpf, '
                '${_does(active!, 'spielst an', 'spielt an', first: false)}',
            '${suitName(board.trump!)} are trumps, '
                '${_does(active!, 'lead', 'leads', first: false)}',
          );
  }

  /// „Du spielst an“ oder „Resi spielt an“.
  String _does(int p, String you, String other, {bool first = true}) =>
      p == human
      ? '${first ? tr('Du', 'You') : tr('du', 'you')} $you'
      : '${nameOf(p)} $other';

  @override
  void enqueue(KnockoutEvent event) {
    final p = event.player;
    final time = knockoutShowTime(event).inMilliseconds;
    switch (event) {
      case KnockoutTrumpNamed(:final suit):
        addStep(time, () {
          board.apply(event);
          active = p;
          final name = suitName(suit);
          message = start.tied.isEmpty
              ? _does(
                  p,
                  tr('bestimmst $name als Trumpf', 'choose $name as trumps'),
                  tr('wählt $name als Trumpf', 'chooses $name as trumps'),
                )
              : tr(
                  'Gleichstand, das Los fiel auf '
                      '${p == human ? 'dich' : nameOf(p)}: $name ist Trumpf',
                  'Tie, the draw picked ${p == human ? 'you' : nameOf(p)}: $name are '
                      'trumps',
                );
        });
      case KnockoutPlayed(:final card):
        addStep(time, () {
          final led = board.led;
          board.apply(event);
          active = p;
          message = null;
          addToPile(p, [card]);
          notePlay([card]);
          if (led != null &&
              led != board.trump &&
              card.suit == board.trump &&
              winning!.player == p) {
            remark(TauntOccasion.trumped, [p]);
          }
        });
      case KnockoutHeld():
        addStep(time, () {
          board.apply(event);
          active = p;
          message = _does(
            p,
            tr('hebst die Gnadenkarte auf', "save the dog's life card"),
            tr('hebt die Gnadenkarte auf', "saves the dog's life card"),
          );
        });
      case KnockoutTrickWon():
        addStep(time - 600, () {
          board.apply(event);
          active = null;
          message = p == human
              ? tr('Dein Stich', 'Your trick')
              : tr('Stich für ${nameOf(p)}', 'Trick for ${nameOf(p)}');
          _remarkOnTrick(p);
        });
        addStep(480, () => sweepTo = p);
        addStep(120, () {
          pile.clear();
          sweepTo = null;
          message = null;
        });
    }
  }

  void _remarkOnTrick(int p) {
    final without = [
      for (var o = 0; o < playerCount; o++)
        if (isIn(o) && board.tricks[o] == 0) o,
    ];
    if (board.isOver && without.isNotEmpty) {
      remark(TauntOccasion.finishedLast, without);
      remark(TauntOccasion.othersLast, [
        for (var o = 0; o < playerCount; o++)
          if (board.tricks[o] > 0) o,
      ]);
    } else {
      remark(TauntOccasion.trickWon, [p]);
    }
  }

  @override
  void settle(KnockoutSnapshot table) {
    if (table.phase == WhistPhase.playing) {
      awaitMove(table.toMove);
      if (table.events.isNotEmpty) message = null;
    } else {
      endRound(matchOver: table.phase == WhistPhase.matchOver);
    }
  }

  @override
  Duration scaled(Duration d) =>
      // Ist der Mensch schon draußen, läuft der Rest der Partie schneller.
      super.scaled(d) * (watching || isIn(human) ? 1 : 0.4);
}
