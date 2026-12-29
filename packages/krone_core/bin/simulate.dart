import 'dart:math';

import 'package:krone_core/krone_core.dart';

/// Wie oft einer mit der ersten Stufe die Partie gewinnt, wenn alle anderen
/// auf der zweiten spielen:
///
///     dart run bin/simulate.dart 100 1 schwer mittel 4 1,3
///
/// Die letzten beiden Zahlen sind Spieler und Packs.
void main(List<String> args) {
  final matches = args.isEmpty ? 400 : int.parse(args[0]);
  final random = Random(args.length < 2 ? 1 : int.parse(args[1]));
  final names = args.length < 4 ? ['mittel', 'leicht'] : args.sublist(2, 4);
  final players = args.length < 5 ? 4 : int.parse(args[4]);
  final rules = KroneRules(
    packs: args.length < 6 ? const [1, 3] : args[5].split(',').map(int.parse),
  );
  final [one, others] = [
    for (final n in names)
      switch (n) {
        'leicht' => KroneEasyBot(random: random),
        'mittel' => KroneMediumBot(),
        'schwer' => KroneHardBot(random: random),
        _ => throw ArgumentError('unbekannte Stufe: $n'),
      },
  ];
  var points = 0;
  var all = 0;
  var kings = 0;
  var rounds = 0;
  for (var i = 0; i < matches; i++) {
    final seat = i % players;
    final match = KroneMatch(players: players, rules: rules, random: random);
    while (match.phase != KronePhase.matchOver) {
      match.startNextRound();
      while (match.toMove != null) {
        final p = match.toMove!;
        final bot = p == seat ? one : others;
        final view = KroneView.of(match, p, sketched: bot.looksAhead);
        bot.chooseMove(view).applyTo(match, p);
      }
      rounds++;
      if (match.lastFinishOrder!.first == seat) kings++;
    }
    points += match.scores[seat];
    all += match.scores.reduce((a, b) => a + b);
  }
  String percent(num part, num whole) =>
      '${(100 * part / whole).toStringAsFixed(1)} %';
  print('${names[0]} gegen ${players - 1}-mal ${names[1]}: König in '
      '${percent(kings, rounds)} der Runden, ${percent(points, all)} aller '
      'Punkte. Bei gleicher Stärke wären es ${percent(1, players)}.');
}
