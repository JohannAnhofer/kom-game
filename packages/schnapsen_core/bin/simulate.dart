import 'dart:math';

import 'package:schnapsen_core/schnapsen_core.dart';

/// Lässt zwei Stufen gegeneinander spielen, jede Kartenverteilung zweimal mit
/// vertauschten Plätzen:
///
///     dart run bin/simulate.dart 200 1 schwer mittel
void main(List<String> args) {
  final deals = args.isEmpty ? 200 : int.parse(args[0]);
  final random = Random(args.length < 2 ? 1 : int.parse(args[1]));
  final names = args.length < 4 ? ['mittel', 'leicht'] : args.sublist(2, 4);
  final bots = [
    for (final n in names)
      switch (n) {
        'leicht' => SchnapsenEasyBot(random: random),
        'mittel' => SchnapsenMediumBot(),
        'schwer' => SchnapsenHardBot(random: random),
        _ => throw ArgumentError('unbekannte Stufe: $n'),
      },
  ];
  final points = [0, 0];
  final wins = [0, 0];
  final closed = [0, 0];
  final closedWon = [0, 0];
  var slowest = Duration.zero;
  for (var d = 0; d < deals; d++) {
    final deck = shuffled(schnapsenDeck, random);
    for (var side = 0; side < 2; side++) {
      final match = SchnapsenMatch()..deal(deck);
      while (match.toMove != null) {
        final p = match.toMove!;
        final time = Stopwatch()..start();
        final move =
            bots[(p + side) % 2].chooseMove(SchnapsenView.of(match, p));
        if (time.elapsed > slowest) slowest = time.elapsed;
        move.applyTo(match, p);
      }
      final result = match.board.result!;
      final winner = (result.winner + side) % 2;
      wins[winner]++;
      points[winner] += result.points;
      if (match.board.closedBy case final closer?) {
        closed[(closer + side) % 2]++;
        if (closer == result.winner) closedWon[winner]++;
      }
    }
  }
  for (var b = 0; b < 2; b++) {
    print('${names[b]}: ${wins[b]} von ${deals * 2} Runden, '
        '${points[b]} Punkte, ${closed[b]}-mal zugedreht, '
        'davon ${closedWon[b]} gewonnen');
  }
  print('längste Bedenkzeit: ${slowest.inMilliseconds} ms');
}
