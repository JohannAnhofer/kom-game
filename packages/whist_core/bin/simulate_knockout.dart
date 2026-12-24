import 'dart:math';

import 'package:whist_core/whist_core.dart';

/// Wie oft einer mit der ersten Stufe gewinnt, wenn alle anderen auf der
/// zweiten spielen:
///
///     dart run bin/simulate_knockout.dart 400 1 schwer mittel 4
void main(List<String> args) {
  final matches = args.isEmpty ? 400 : int.parse(args[0]);
  final random = Random(args.length < 2 ? 1 : int.parse(args[1]));
  final names = args.length < 4 ? ['mittel', 'leicht'] : args.sublist(2, 4);
  final players = args.length < 5 ? 4 : int.parse(args[4]);
  final [one, others] = [
    for (final n in names)
      switch (n) {
        'leicht' => KnockoutEasyBot(random: random),
        'mittel' => KnockoutMediumBot(),
        'schwer' => KnockoutHardBot(random: random),
        _ => throw ArgumentError('unbekannte Stufe: $n'),
      },
  ];
  var wins = 0;
  var slowest = Duration.zero;
  for (var i = 0; i < matches; i++) {
    final seat = i % players;
    final match = KnockoutMatch(
      players: players,
      firstDealer: i ~/ players % players,
      random: random,
    );
    while (match.phase != WhistPhase.matchOver) {
      match.startNextRound();
      while (match.toMove != null) {
        final p = match.toMove!;
        final time = Stopwatch()..start();
        final move =
            (p == seat ? one : others).chooseMove(KnockoutView.of(match, p));
        if (time.elapsed > slowest) slowest = time.elapsed;
        move.applyTo(match, p);
      }
    }
    if (match.winner == seat) wins++;
  }
  print('${names[0]}: gewinnt $wins von $matches Partien gegen '
      '${players - 1}-mal ${names[1]}, bei gleicher Stärke wären es '
      '${(matches / players).round()}');
  print('längste Bedenkzeit: ${slowest.inMilliseconds} ms');
}
