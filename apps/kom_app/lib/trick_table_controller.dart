import 'package:card_core/card_core.dart';
import 'package:flutter/foundation.dart';
import 'package:whist_core/whist_core.dart'
    show whistLegal, whistSorted, whistWinner;

import 'card_table_controller.dart';
import 'hosted_table_controller.dart';
import 'widgets/playing_card.dart' show suitName;

/// Ein Tisch, an dem jeder reihum eine Karte in den Stich legt.
abstract class TrickTableController<
  S extends MatchSnapshot,
  C extends TableCard
>
    extends HostedTableController<S, C> {
  TrickTableController({
    required super.first,
    required super.send,
    super.onNextRound,
    super.onRoundEnd,
    super.pace,
    super.quickSelect,
    super.watching,
  });

  /// Die Trumpffarbe, wenn es gerade eine gibt.
  Suit? get trump;

  /// Die angespielte Karte; `null` beim Anspielen.
  C? get led => pile.firstOrNull?.cards.single;

  /// Die Karte, die den Stich gerade gewinnt.
  TablePlay<C>? get winning;

  @override
  Object handGroup(C card) => card.suit;

  /// Der erste Tipp wählt eine Karte, der zweite legt sie.
  @override
  void toggle(C card) {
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
    submitCard(card);
  }

  /// Schickt die gewählte Karte ab.
  @protected
  void submitCard(C card);

  /// Wem der Stich gehört. Mit [shared] ist es der des Partners.
  @protected
  String trickMessage(int winner, {bool shared = false}) => winner == human
      ? tr('Dein Stich', 'Your trick')
      : shared
      ? tr(
          'Stich für euch durch ${nameOf(winner)}',
          'Trick for you both, won by ${nameOf(winner)}',
        )
      : tr('Stich für ${nameOf(winner)}', 'Trick for ${nameOf(winner)}');

  /// Schiebt den fertigen Stich zu [winner] und räumt den Tisch ab.
  @protected
  void addSweepSteps(int winner) {
    addStep(trickSweepTime - _clearTime, () => sweepTo = winner);
    addStep(_clearTime, () {
      pile.clear();
      sweepTo = null;
      message = null;
    });
  }

  /// So lange dauert [addSweepSteps].
  @protected
  static const trickSweepTime = 600;
  static const _clearTime = 120;

  /// [player] hat gerade [card] auf [led] gelegt.
  @protected
  void remarkOnTrump(int player, C card, {required C? led}) {
    if (led != null &&
        led.suit != trump &&
        card.suit == trump &&
        winning?.player == player) {
      remark(TauntOccasion.trumped, [player]);
    }
  }
}

/// Die Stiche aller Whist-Spielarten.
mixin WhistTricks<S extends MatchSnapshot> on TrickTableController<S, Card> {
  @override
  List<Card> get sortedHand => whistSorted(hand);

  @override
  bool get canSelect => stage == TableStage.yourTurn;

  @override
  Set<Card> get playableCards =>
      canSelect ? whistLegal(hand, led?.suit).toSet() : const {};

  @override
  TablePlay<Card>? get winning => pile.isEmpty
      ? null
      : pile[whistWinner([for (final p in pile) p.cards.single], trump!)];

  /// Wer gibt und welche Farbe er damit zum Trumpf macht.
  @protected
  String dealMessage(int dealer) {
    final name = suitName(trump!);
    return tr(
      '${does(dealer, 'gibst', 'gibt')}, $name ist Trumpf',
      '${does(dealer, 'deal', 'deals')}, $name are trumps',
    );
  }
}
