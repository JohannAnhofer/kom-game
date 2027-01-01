import 'package:whist_core/whist_core.dart';

import 'card_table_controller.dart';
import 'trick_table_controller.dart';
import 'widgets/playing_card.dart' show suitName;

/// Ein Tisch mit Knock-out-Whist.
class KnockoutController extends TrickTableController<KnockoutSnapshot, Card>
    with WhistTricks {
  KnockoutController({
    required super.first,
    required super.send,
    super.onNextRound,
    super.onRoundEnd,
    super.pace,
    super.quickSelect,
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

  bool get _yours => stage == TableStage.yourTurn;

  /// Der Mensch bestimmt gerade den Trumpf.
  bool get canNameTrump => _yours && board.trump == null;

  /// Der Mensch darf seine Gnadenkarte aufheben.
  bool get canHold => _yours && board.mayHold(human);

  @override
  bool get canSelect => _yours && board.trump != null;

  @override
  Suit? get trump => board.trump;

  void _submit(KnockoutMove move) {
    selected.clear();
    submit((at) => KnockoutMoveMessage(at, move));
  }

  @override
  void submitCard(Card card) => _submit(KnockoutPlay(card));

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
                '${does(active!, 'spielst an', 'spielt an', first: false)}',
            '${suitName(board.trump!)} are trumps, '
                '${does(active!, 'lead', 'leads', first: false)}',
          );
  }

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
              ? does(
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
          board.apply(event);
          active = p;
          message = null;
          addToPile(p, [card]);
          notePlay([card]);
          remarkOnTrump(p, card, led: led);
        });
      case KnockoutHeld():
        addStep(time, () {
          board.apply(event);
          active = p;
          message = does(
            p,
            tr('hebst die Gnadenkarte auf', "save the dog's life card"),
            tr('hebt die Gnadenkarte auf', "saves the dog's life card"),
          );
        });
      case KnockoutTrickWon():
        addStep(time - TrickTableController.trickSweepTime, () {
          board.apply(event);
          active = null;
          message = trickMessage(p);
          _remarkOnTrick(p);
        });
        addSweepSteps(p);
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

  /// Ausgeschieden.
  @override
  bool get hasFinished => !watching && !isIn(human);
}
