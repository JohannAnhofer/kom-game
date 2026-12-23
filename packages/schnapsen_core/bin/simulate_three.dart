import 'dart:math';

import 'package:schnapsen_core/schnapsen_core.dart';

/// Lässt eine Stufe allein gegen zwei Bots einer anderen Stufe spielen, jede
/// Verteilung einmal von jedem Platz aus:
///
///     dart run bin/simulate_three.dart 200 1 schwer mittel
void main(List<String> args) {
  final deals = args.isEmpty ? 200 : int.parse(args[0]);
  final random = Random(args.length < 2 ? 1 : int.parse(args[1]));
  final names = args.length < 4 ? ['mittel', 'leicht'] : args.sublist(2, 4);
  final bots = [
    for (final n in names)
      switch (n) {
        'leicht' => ContractBot.easy(random: random),
        'mittel' => ContractBot.medium(random: random),
        'schwer' => ContractBot.hard(random: random),
        _ => throw ArgumentError('unbekannte Stufe: $n'),
      },
  ];
  final points = [0, 0];
  final played = <Contract, int>{};
  final won = <Contract, int>{};
  var slowest = Duration.zero;
  for (var d = 0; d < deals; d++) {
    final deck = shuffled(schnapsenDeck, random);
    for (var seat = 0; seat < ContractMatch.players; seat++) {
      final match = ContractMatch()..deal(deck);
      while (match.toMove != null) {
        final p = match.toMove!;
        final time = Stopwatch()..start();
        final move =
            bots[p == seat ? 0 : 1].chooseMove(ContractView.of(match, p));
        if (time.elapsed > slowest) slowest = time.elapsed;
        move.applyTo(match, p);
      }
      final contract = match.board.contract;
      played[contract] = (played[contract] ?? 0) + 1;
      if (match.board.result!.declarerWon) {
        won[contract] = (won[contract] ?? 0) + 1;
      }
      for (var p = 0; p < ContractMatch.players; p++) {
        points[p == seat ? 0 : 1] += match.scores[p];
      }
    }
  }
  final rounds = deals * ContractMatch.players;
  print('${names[0]}: ${(points[0] / rounds).toStringAsFixed(2)} Punkte je '
      'Runde, ${names[1]}: ${(points[1] / rounds / 2).toStringAsFixed(2)}');
  for (final c in Contract.values) {
    if (played[c] case final n?) {
      print('${c.label}: $n-mal, davon ${won[c] ?? 0} gewonnen');
    }
  }
  print('längste Bedenkzeit: ${slowest.inMilliseconds} ms');
}
