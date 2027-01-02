import 'package:whist_core/whist_core.dart';

import 'trick_table_controller.dart';

/// Ein Tisch mit Whist.
class WhistController extends TrickTableController<WhistSnapshot, Card>
    with WhistTricks {
  WhistController({
    required super.first,
    required super.send,
    super.onNextRound,
    super.onRoundEnd,
    super.pace,
    super.quickSelect,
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
  @override
  Suit get trump => trumpCard.suit;
  int get dealer => received.dealer;

  @override
  List<Card> get hand => received.hand;

  @override
  void submitCard(Card card) => submit((at) => WhistPlayMessage(at, card));

  @override
  WhistSnapshot parse(Map<String, Object?> body) =>
      WhistSnapshot.fromJson(body);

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
    message = dealMessage(table.dealer);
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
          notePlay([card]);
          remarkOnTrump(p, card, led: led);
        });
      case WhistTrickWon():
        addStep(800, () {
          active = null;
          tricks[p % 2]++;
          message = trickMessage(p, shared: p == partner && !watching);
          _remarkOnTrick(p);
        });
        addSweepSteps(p);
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
}
