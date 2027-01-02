import 'dart:math';

import 'package:tarock_core/tarock_core.dart';

/// Wie viele Punkte je Runde einer mit der ersten Stufe holt, wenn alle
/// anderen auf der zweiten spielen, und wie oft welches Spiel gelingt:
///
///     dart run bin/simulate.dart 400 1 schwer mittel
void main(List<String> args) {
  final deals = args.isEmpty ? 400 : int.parse(args[0]);
  final random = Random(args.length < 2 ? 1 : int.parse(args[1]));
  final names = args.length < 4 ? ['mittel', 'leicht'] : args.sublist(2, 4);
  final [one, others] = [
    for (final n in names)
      switch (n) {
        'leicht' => TarockEasyBot(random: random),
        'mittel' => TarockMediumBot(random: random),
        'schwer' => TarockHardBot(random: random),
        _ => throw ArgumentError('unbekannte Stufe: $n'),
      },
  ];
  var points = 0;
  // Vorne die Spiele der ersten Stufe, hinten die der anderen.
  final counts = <TarockContract, List<int>>{};
  final bonuses = <TarockBonus, int>{};
  var slowest = Duration.zero;
  for (var i = 0; i < deals; i++) {
    final seat = i % tarockPlayers;
    final match = TarockMatch(
      firstDealer: i ~/ tarockPlayers % tarockPlayers,
      random: random,
    )..startNextRound();
    while (match.toMove != null) {
      final p = match.toMove!;
      final time = Stopwatch()..start();
      final move =
          (p == seat ? one : others).chooseMove(TarockView.of(match, p));
      if (time.elapsed > slowest) slowest = time.elapsed;
      move.applyTo(match, p);
    }
    final result = match.board.result!;
    points += match.scores[seat];
    final count = counts.putIfAbsent(result.contract, () => [0, 0, 0, 0]);
    final at = result.declarer == seat ? 0 : 2;
    count[at]++;
    final good = !result.contract.hasDeclarer
        ? result.points[result.declarer] >= 0
        : result.won;
    if (good) count[at + 1]++;
    for (final (bonus, _) in result.bonuses) {
      bonuses[bonus] = (bonuses[bonus] ?? 0) + 1;
    }
  }
  print('${names[0]}: ${(points / deals).toStringAsFixed(3)} Punkte je Runde '
      'gegen dreimal ${names[1]}');
  for (final contract in TarockContract.values) {
    if (counts[contract] case [final a, final b, final c, final d]) {
      print('${contract.label}: gelingt $b von $a, bei den anderen $d von $c');
    }
  }
  print('Prämien: ${[
    for (final MapEntry(:key, :value) in bonuses.entries) '${key.name} $value',
  ].join(', ')}');
  print('längste Bedenkzeit: ${slowest.inMilliseconds} ms');
}
