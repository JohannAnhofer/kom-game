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
  // Je Prämie: still, angesagt und gemacht, angesagt und verloren.
  final bonuses = <TarockBonus, List<int>>{};
  // Je Verdopplung: wie oft und wie oft der Spieler trotzdem gewonnen hat.
  final levels = <int, List<int>>{};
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
    for (final b in result.bonuses) {
      final claim = match.board.claimOf(b.bonus);
      final lost = claim != null && claim.attacks != b.forDeclarer;
      bonuses.putIfAbsent(b.bonus, () => [0, 0, 0])[claim == null
          ? 0
          : lost
              ? 2
              : 1]++;
    }
    final level = levels.putIfAbsent(result.level, () => [0, 0]);
    level[0]++;
    if (result.won) level[1]++;
  }
  print('${names[0]}: ${(points / deals).toStringAsFixed(3)} Punkte je Runde '
      'gegen dreimal ${names[1]}');
  for (final contract in TarockContract.values) {
    if (counts[contract] case [final a, final b, final c, final d]) {
      print('${contract.label}: gelingt $b von $a, bei den anderen $d von $c');
    }
  }
  for (final MapEntry(:key, value: [silent, made, lost]) in bonuses.entries) {
    print('${key.name}: still $silent, angesagt $made, verloren $lost');
  }
  for (final MapEntry(:key, value: [all, won]) in levels.entries) {
    if (key > 0) print('${1 << key}-fach: $all, der Spieler gewinnt $won');
  }
  print('längste Bedenkzeit: ${slowest.inMilliseconds} ms');
}
