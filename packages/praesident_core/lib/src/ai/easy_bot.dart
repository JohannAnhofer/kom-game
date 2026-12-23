import 'dart:math';

import 'package:card_core/card_core.dart';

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
    final plays = view.sensiblePlays;
    if (plays.isEmpty || (view.canPass && _random.nextDouble() < passChance)) {
      return const BotMove.pass();
    }
    final pick = plays[_random.nextInt(plays.length)];
    return BotMove.play(pick.cards);
  }

  @override
  List<Card> chooseReturnCards(List<Card> hand, int count) =>
      shuffled(hand, _random).take(count).toList();
}
