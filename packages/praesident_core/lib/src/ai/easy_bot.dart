import 'dart:math';

import '../cards.dart';
import 'bot.dart';

/// Stufe „Leicht“: legt eine zufällige erlaubte Kombination und passt
/// manchmal ohne Grund.
class EasyBot extends Bot {
  EasyBot({Random? random, this.passChance = 0.25})
      : _random = random ?? Random();

  final Random _random;
  final double passChance;

  @override
  String get name => 'Leicht';

  @override
  BotMove chooseMove(PlayerView view) {
    if (view.legalPlays.isEmpty ||
        (view.canPass && _random.nextDouble() < passChance)) {
      return const BotMove.pass();
    }
    final pick = view.legalPlays[_random.nextInt(view.legalPlays.length)];
    return BotMove.play(pick.cards);
  }

  @override
  List<Card> chooseReturnCards(List<Card> hand, int count) =>
      shuffled(hand, _random).take(count).toList();
}
