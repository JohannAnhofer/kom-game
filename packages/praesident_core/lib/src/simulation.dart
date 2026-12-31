import 'package:card_core/card_core.dart';

import 'ai/bot.dart';
import 'match.dart';

/// Spielt eine komplette Partie nur mit Bots (für Tests und Balancing).
///
/// Liefert die fertige [Match]-Instanz mit Endstand.
Match playBotMatch(Match match, List<Bot> bots,
    {int maxActionsPerRound = 100000}) {
  if (bots.length != match.playerCount) {
    throw ArgumentError('ein Bot pro Spieler nötig');
  }
  while (match.phase != MatchPhase.matchOver) {
    match.startNextRound();
    for (final ex in match.pendingReturns) {
      final cards = bots[ex.to].chooseReturnCards(match.hand(ex.to), ex.count);
      match.returnCards(ex.to, cards);
    }
    final round = match.round!;
    var actions = 0;
    while (!round.isOver) {
      bots[round.toMove].playTurn(round);
      if (++actions > maxActionsPerRound) {
        throw StateError('Runde endet nicht');
      }
    }
    match.checkRoundEnd();
  }
  return match;
}
