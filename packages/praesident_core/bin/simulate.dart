import 'dart:math';

import 'package:praesident_core/praesident_core.dart';

/// Lässt KI-Stufen gegeneinander antreten.
///
/// Aufruf: dart run bin/simulate.dart [Partien] [Seed]
void main(List<String> args) {
  final matches = args.isNotEmpty ? int.parse(args[0]) : 200;
  final seed = args.length > 1 ? int.parse(args[1]) : 1;
  final random = Random(seed);
  final totals = [0, 0, 0, 0];
  final wins = [0, 0, 0, 0];
  for (var i = 0; i < matches; i++) {
    final bots = <Bot>[
      MediumBot(),
      EasyBot(random: random),
      MediumBot(),
      EasyBot(random: random),
    ];
    final match = playBotMatch(
      Match(playerCount: 4, random: random, firstDealer: i % 4),
      bots,
    );
    for (var p = 0; p < 4; p++) {
      totals[p] += match.scores[p];
    }
    for (final p in match.leaders) {
      wins[p]++;
    }
  }
  print('$matches Partien, 4 Spieler, 2 Päckchen, je 10 Runden');
  const names = ['Mittel', 'Leicht', 'Mittel', 'Leicht'];
  for (var p = 0; p < 4; p++) {
    final avg = (totals[p] / matches).toStringAsFixed(1);
    print('Platz ${p + 1} (${names[p]}): Ø $avg Punkte, ${wins[p]} Siege');
  }
}
