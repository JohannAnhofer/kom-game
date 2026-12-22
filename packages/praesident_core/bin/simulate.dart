import 'dart:math';

import 'package:praesident_core/praesident_core.dart';

/// Lässt KI-Stufen gegeneinander antreten.
///
/// Aufruf: dart run bin/simulate.dart [Partien] [Seed] [Stufe A] [Stufe B]
/// mit den Stufen leicht, mittel und schwer. A und B sitzen abwechselnd.
void main(List<String> args) {
  final matches = args.isNotEmpty ? int.parse(args[0]) : 200;
  final seed = args.length > 1 ? int.parse(args[1]) : 1;
  final levelA = args.length > 2 ? args[2] : 'mittel';
  final levelB = args.length > 3 ? args[3] : 'leicht';
  final random = Random(seed);
  Bot create(String level) => switch (level) {
        'leicht' => EasyBot(random: random),
        'mittel' => MediumBot(),
        'schwer' => HardBot(random: random),
        _ => throw ArgumentError('unbekannte Stufe: $level'),
      };
  final levels = [levelA, levelB, levelA, levelB];
  final totals = [0, 0, 0, 0];
  final wins = [0, 0, 0, 0];
  for (var i = 0; i < matches; i++) {
    final match = playBotMatch(
      Match(playerCount: 4, random: random, firstDealer: i % 4),
      [for (final l in levels) create(l)],
    );
    for (var p = 0; p < 4; p++) {
      totals[p] += match.scores[p];
    }
    for (final p in match.leaders) {
      wins[p]++;
    }
  }
  print('$matches Partien, 4 Spieler, 2 Päckchen, je 10 Runden');
  for (var p = 0; p < 4; p++) {
    final avg = (totals[p] / matches).toStringAsFixed(1);
    print('Platz ${p + 1} (${levels[p]}): Ø $avg Punkte, ${wins[p]} Siege');
  }
}
