import 'package:whist_core/whist_core.dart';

import 'card_sounds.dart' show CardSound;
import 'trick_table_controller.dart';

/// Ein Tisch mit Whist zu zweit.
class DuelController extends TrickTableController<DuelSnapshot, Card>
    with WhistTricks {
  DuelController({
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
  late DuelBoard board;

  /// Die eigene Hand, wie sie gerade zu sehen ist. Gezogene Karten kommen
  /// erst dazu, wenn der Stich abgeräumt ist.
  List<Card> _hand = const [];

  WhistRules get rules => shown.rules;

  /// Eigene Punkte und die des Gegners.
  List<int> get scores => shown.scores;
  int get dealer => received.dealer;

  @override
  List<Card> get hand => _hand;

  /// Solange nach jedem Stich eine Karte dazukommt, springt die Hand nicht
  /// zwischen einer und zwei Reihen.
  @override
  int get handSpace => board.counts ? hand.length : whistTricks;

  @override
  Suit get trump => board.trump;

  @override
  void submitCard(Card card) => submit((at) => WhistPlayMessage(at, card));

  @override
  DuelSnapshot parse(Map<String, Object?> body) => DuelSnapshot.fromJson(body);

  @override
  void setUpRound(DuelSnapshot table) {
    board = DuelBoard(table.trumpCard);
    _hand = watching ? const [] : table.dealtHand;
    dealtHandSize = whistTricks;
    handSizes = List.filled(duelPlayers, whistTricks);
  }

  @override
  void introduceRound(DuelSnapshot table) {
    active = 1 - table.dealer;
    message = dealMessage(table.dealer);
  }

  @override
  void enqueue(DuelEvent event) {
    final p = event.player;
    final time = duelShowTime(event).inMilliseconds;
    switch (event) {
      case DuelPlayed(:final card):
        addStep(time, () {
          board.apply(event);
          active = p;
          message = null;
          if (p == human) {
            freshCards = const {};
            _hand = [..._hand]..remove(card);
          }
          addToPile(p, [card]);
          notePlay([card]);
          remarkOnTrump(p, card, led: led);
        });
      case DuelTrickWon():
        addStep(time - TrickTableController.trickSweepTime, () {
          board.apply(event);
          active = null;
          message = trickMessage(p);
          if (board.tricks[p] == whistTricks ~/ 2 + 1) {
            remark(TauntOccasion.wonAlone, [p]);
            remark(TauntOccasion.duelLost, [1 - p]);
          } else {
            remark(TauntOccasion.trickWon, [p]);
          }
        });
        addSweepSteps(p);
      case DuelDrew(:final hidden):
        addStep(time, () {
          final card = p == human ? board.open : hidden;
          board.apply(event);
          // Zuschauer sehen nicht, was jemand auf die Hand nimmt.
          if (!watching) {
            _hand = [..._hand, card!];
            freshCards = {card};
          }
          handSizes = [for (final size in handSizes) size + 1];
          makeSound(CardSound.draw);
          if (board.counts) {
            message = tr(
              'Stapel leer: Ab jetzt zählen die Stiche',
              'Stock empty: from now on the tricks count',
            );
          }
        });
    }
  }
}
