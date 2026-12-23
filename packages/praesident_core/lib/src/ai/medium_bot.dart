import 'package:card_core/card_core.dart';

import '../combination.dart';
import 'bot.dart';

/// Stufe „Mittel“: einfache Faustregeln eines soliden Gelegenheitsspielers.
///
/// - Beim Anspielen die niedrigste Ranggruppe komplett loswerden.
/// - Beim Bedienen die niedrigste passende Kombination legen, ohne
///   Gruppen aufzubrechen.
/// - Zweier und Joker aufsparen, außer das Ende ist nah.
class MediumBot extends Bot {
  MediumBot({this.endgameHandSize = 5});

  /// Ab dieser Handgröße (eigene oder eines Gegners) spielt der Bot auch
  /// starke Karten und bricht Gruppen auf.
  final int endgameHandSize;

  @override
  String get name => 'Mittel';

  @override
  BotMove chooseMove(PlayerView view) {
    final plays = view.sensiblePlays;
    if (plays.isEmpty) return const BotMove.pass();

    final groupSize = <Rank, int>{};
    for (final c in view.hand) {
      groupSize[c.rank] = (groupSize[c.rank] ?? 0) + 1;
    }
    final endgame = view.hand.length <= endgameHandSize ||
        view.smallestOpponentHand <= endgameHandSize;

    // Kann der Bot mit einem Zug alle Karten loswerden, tut er das.
    for (final p in plays) {
      if (p.size == view.hand.length) return BotMove.play(p.cards);
    }

    bool isStrong(Combination c) => c.rank.index >= Rank.two.index;
    bool keepsGroupsIntact(Combination c) =>
        c.jokerCount == 0 && groupSize[c.rank] == c.size;

    int cost(Combination c) {
      // Niedriger ist besser.
      var score = c.rank.index * 10;
      if (!keepsGroupsIntact(c)) score += 60;
      if (isStrong(c)) score += endgame ? 40 : 400;
      score += c.jokerCount * 150;
      return score;
    }

    if (view.current == null) {
      // Anspielen: bevorzugt komplette, niedrige Gruppen; größere Gruppen
      // zuerst, weil sie schwerer zu schlagen sind.
      final sorted = [...plays]..sort((a, b) {
          final byCost = cost(a).compareTo(cost(b));
          if (byCost != 0) return byCost;
          return b.size.compareTo(a.size);
        });
      return BotMove.play(sorted.first.cards);
    }

    final sorted = [...plays]..sort((a, b) => cost(a).compareTo(cost(b)));
    final best = sorted.first;
    final wouldWaste = isStrong(best) && !endgame;
    final wouldBreak = !keepsGroupsIntact(best) && !endgame;
    if ((wouldWaste || wouldBreak) && view.canPass) {
      return const BotMove.pass();
    }
    return BotMove.play(best.cards);
  }

  @override
  List<Card> chooseReturnCards(List<Card> hand, int count) =>
      weakestReturnCards(hand, count);
}
