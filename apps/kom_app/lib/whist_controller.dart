import 'package:whist_core/whist_core.dart';

import 'card_table_controller.dart';
import 'hosted_table_controller.dart';
import 'widgets/playing_card.dart' show suitName;

/// Ein Tisch mit Whist.
class WhistController extends HostedTableController<WhistSnapshot> {
  WhistController({
    required super.first,
    required super.send,
    super.onNextRound,
    super.onRoundEnd,
    super.pace,
    super.watching,
  });

  static const int partner = 2;

  /// Abgespielte Stiche des eigenen und des gegnerischen Paars.
  final List<int> tricks = [0, 0];

  /// Der Geber hat die offene Trumpfkarte auf die Hand genommen.
  bool trumpTaken = false;

  WhistRules get rules => shown.rules;

  /// Punkte des eigenen und des gegnerischen Paars.
  List<int> get scores => shown.scores;

  /// Punkte für Honneurs in der gerade beendeten Runde.
  List<int> get honourPoints => shown.honourPoints;

  /// Gewonnene Partien des eigenen und des gegnerischen Paars.
  List<int> get games => shown.games;
  bool get isGameOver => shown.isGameOver;
  int get gameNumber => shown.gameNumber;

  Card get trumpCard => received.trumpCard;
  Suit get trump => trumpCard.suit;
  int get dealer => received.dealer;

  @override
  List<Card> get hand => received.hand;

  @override
  List<Card> get sortedHand => whistSorted(hand);

  @override
  Object handGroup(Card card) => card.suit;

  @override
  Set<Card> get playableCards =>
      stage == TableStage.yourTurn ? received.legalCards.toSet() : const {};

  @override
  bool get canSelect => stage == TableStage.yourTurn;

  /// Die Farbe, die zu bedienen ist; `null` beim Anspielen.
  Suit? get led => pile.firstOrNull?.cards.single.suit;

  /// Die Karte, die den Stich gerade gewinnt.
  TablePlay? get winning => pile.isEmpty
      ? null
      : pile[whistWinner([for (final p in pile) p.cards.single], trump)];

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
    if (stage != TableStage.yourTurn || selected.isEmpty) return;
    final card = selected.single;
    selected.clear();
    submit((at) => WhistPlayMessage(at, card));
  }

  @override
  WhistSnapshot parse(Map<String, Object?> body) =>
      WhistSnapshot.fromJson(body);

  @override
  List<SeatInfo> seatsOf(WhistSnapshot table) => table.seats;

  @override
  int roundOf(WhistSnapshot table) => table.roundNumber;

  @override
  List<WhistEvent> eventsOf(WhistSnapshot table) => table.events;

  @override
  void setUpRound(WhistSnapshot table) {
    tricks.fillRange(0, 2, 0);
    trumpTaken = false;
    dealtHandSize = whistTricks;
    handSizes = List.filled(whistPlayers, whistTricks);
  }

  @override
  void introduceRound(WhistSnapshot table) {
    active = (table.dealer + 1) % whistPlayers;
    message = table.dealer == human
        ? tr(
            'Du gibst, ${suitName(trump)} ist Trumpf',
            'You deal, ${suitName(trump)} are trumps',
          )
        : tr(
            '${nameOf(table.dealer)} gibt, ${suitName(trump)} ist Trumpf',
            '${nameOf(table.dealer)} deals, ${suitName(trump)} are trumps',
          );
  }

  @override
  void enqueue(WhistEvent event) {
    final p = event.player;
    switch (event) {
      case WhistPlayed(:final card):
        addStep(whistPlayTime.inMilliseconds, () {
          active = p;
          message = null;
          if (p == received.dealer) trumpTaken = true;
          addToPile(p, [card]);
          _remarkOnCard(p, card);
        });
      case WhistTrickWon():
        addStep(800, () {
          active = null;
          tricks[p % 2]++;
          message = p == human
              ? tr('Dein Stich', 'Your trick')
              : p == partner && !watching
              ? tr(
                  'Stich für euch durch ${nameOf(p)}',
                  'Trick for you both, won by ${nameOf(p)}',
                )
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

  void _remarkOnCard(int p, Card card) {
    notePlay([card]);
    if (led != trump && card.suit == trump && winning!.player == p) {
      remark(TauntOccasion.trumped, [p]);
    }
  }

  void _remarkOnTrick(int p) {
    final partner = (p + 2) % whistPlayers;
    if (tricks[p % 2] == whistTricks ~/ 2 + 1) {
      remark(TauntOccasion.roundWon, [p, partner]);
      remark(TauntOccasion.roundLost, othersThan(p).where((o) => o != partner));
    } else {
      remark(TauntOccasion.trickWon, [p]);
      remark(TauntOccasion.partnerTrick, [partner]);
    }
  }

  @override
  void settle(WhistSnapshot table) {
    if (table.phase == MatchPhase.playing) {
      awaitMove(table.toMove);
      if (table.events.isNotEmpty) message = null;
    } else {
      endRound(matchOver: table.phase == MatchPhase.matchOver);
    }
  }
}
