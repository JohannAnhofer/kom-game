import 'package:whist_core/whist_core.dart';

import 'card_sounds.dart' show CardSound;
import 'card_table_controller.dart';
import 'hosted_table_controller.dart';
import 'widgets/playing_card.dart' show suitName;

/// Ein Tisch mit Whist zu zweit.
class DuelController extends HostedTableController<DuelSnapshot> {
  DuelController({
    required super.first,
    required super.send,
    super.onNextRound,
    super.onRoundEnd,
    super.pace,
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

  @override
  List<Card> get sortedHand => whistSorted(hand);

  /// Solange nach jedem Stich eine Karte dazukommt, springt die Hand nicht
  /// zwischen einer und zwei Reihen.
  @override
  int get handSpace => board.counts ? hand.length : whistTricks;

  @override
  Object handGroup(Card card) => card.suit;

  @override
  bool get canSelect => stage == TableStage.yourTurn;

  @override
  Set<Card> get playableCards =>
      canSelect ? whistLegal(hand, led).toSet() : const {};

  /// Die Farbe, die zu bedienen ist; `null` beim Anspielen.
  Suit? get led => pile.firstOrNull?.cards.single.suit;

  /// Die Karte, die den Stich gerade gewinnt.
  TablePlay? get winning => pile.isEmpty
      ? null
      : pile[whistWinner([for (final p in pile) p.cards.single], board.trump)];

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

  void playSelected() {
    if (!canSelect || selected.isEmpty) return;
    final card = selected.single;
    selected.clear();
    submit((at) => WhistPlayMessage(at, card));
  }

  @override
  DuelSnapshot parse(Map<String, Object?> body) => DuelSnapshot.fromJson(body);

  @override
  List<SeatInfo> seatsOf(DuelSnapshot table) => table.seats;

  @override
  int roundOf(DuelSnapshot table) => table.roundNumber;

  @override
  List<DuelEvent> eventsOf(DuelSnapshot table) => table.events;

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
    final trump = suitName(board.trump);
    message = table.dealer == human
        ? tr('Du gibst, $trump ist Trumpf', 'You deal, $trump are trumps')
        : tr(
            '${nameOf(table.dealer)} gibt, $trump ist Trumpf',
            '${nameOf(table.dealer)} deals, $trump are trumps',
          );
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
          if (led != board.trump &&
              card.suit == board.trump &&
              winning!.player == p) {
            remark(TauntOccasion.trumped, [p]);
          }
        });
      case DuelTrickWon():
        addStep(time - 600, () {
          board.apply(event);
          active = null;
          message = p == human
              ? tr('Dein Stich', 'Your trick')
              : tr('Stich für ${nameOf(p)}', 'Trick for ${nameOf(p)}');
          if (board.tricks[p] == whistTricks ~/ 2 + 1) {
            remark(TauntOccasion.wonAlone, [p]);
            remark(TauntOccasion.duelLost, [1 - p]);
          } else {
            remark(TauntOccasion.trickWon, [p]);
          }
        });
        addStep(480, () => sweepTo = p);
        addStep(120, () {
          pile.clear();
          sweepTo = null;
          message = null;
        });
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

  @override
  void settle(DuelSnapshot table) {
    if (table.phase == MatchPhase.playing) {
      awaitMove(table.toMove);
      if (table.events.isNotEmpty) message = null;
    } else {
      endRound(matchOver: table.phase == MatchPhase.matchOver);
    }
  }
}
