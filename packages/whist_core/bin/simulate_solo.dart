import 'dart:math';

import 'package:whist_core/whist_core.dart';

/// Wie viele Punkte je Runde einer mit der ersten Stufe holt, wenn alle
/// anderen auf der zweiten spielen, und wie oft welches Spiel gelingt:
///
///     dart run bin/simulate_solo.dart 2000 1 schwer mittel
void main(List<String> args) {
  final deals = args.isEmpty ? 2000 : int.parse(args[0]);
  final random = Random(args.length < 2 ? 1 : int.parse(args[1]));
  final names = args.length < 4 ? ['mittel', 'leicht'] : args.sublist(2, 4);
  final [one, others] = [
    for (final n in names)
      switch (n) {
        'leicht' => SoloEasyBot(random: random),
        'mittel' => SoloMediumBot(),
        'schwer' => SoloHardBot(random: random),
        _ => throw ArgumentError('unbekannte Stufe: $n'),
      },
  ];
  var points = 0;
  var thrownIn = 0;
  final counts = <SoloCall, List<int>>{};
  var slowest = Duration.zero;
  for (var i = 0; i < deals; i++) {
    final seat = i % whistPlayers;
    final match = SoloMatch(
      firstDealer: i ~/ whistPlayers % whistPlayers,
      random: random,
    )..startNextRound();
    while (match.toMove != null) {
      final p = match.toMove!;
      final time = Stopwatch()..start();
      final move = (p == seat ? one : others).chooseMove(SoloView.of(match, p));
      if (time.elapsed > slowest) slowest = time.elapsed;
      move.applyTo(match, p);
    }
    final board = match.board;
    points += match.scores[seat];
    if (board.isThrownIn) {
      thrownIn++;
      continue;
    }
    // Vorne die Spiele der ersten Stufe, hinten die der anderen.
    final count = counts.putIfAbsent(board.contract!, () => [0, 0, 0, 0]);
    final at = board.attacks(seat) ? 0 : 2;
    count[at]++;
    if (board.made!) count[at + 1]++;
  }
  print('${names[0]}: ${(points / deals).toStringAsFixed(3)} Punkte je Runde '
      'gegen dreimal ${names[1]}');
  print('alle gepasst: $thrownIn von $deals');
  for (final call in SoloCall.values) {
    if (counts[call] case [final a, final b, final c, final d]) {
      print('${call.name}: gelingt $b von $a, bei den anderen $d von $c');
    }
  }
  print('längste Bedenkzeit: ${slowest.inMilliseconds} ms');
}
