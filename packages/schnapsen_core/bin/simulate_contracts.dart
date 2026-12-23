import 'dart:math';

import 'package:schnapsen_core/schnapsen_core.dart';

/// Vergleicht zwei Stufen im Spiel mit Ansagen, jede Verteilung einmal von
/// jedem Platz aus. Zu dritt spielt eine Stufe allein gegen zwei Bots der
/// anderen, zu viert spielt Paar gegen Paar:
///
///     dart run bin/simulate_contracts.dart 3 200 1 schwer mittel
void main(List<String> args) {
  final seats = ContractSeats.of(args.isEmpty ? 3 : int.parse(args[0]));
  final deals = args.length < 2 ? 200 : int.parse(args[1]);
  final random = Random(args.length < 3 ? 1 : int.parse(args[2]));
  final names = args.length < 5 ? ['mittel', 'leicht'] : args.sublist(3, 5);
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
  final count = [0, 0];
  final played = <Contract, int>{};
  final won = <Contract, int>{};
  var slowest = Duration.zero;
  for (var d = 0; d < deals; d++) {
    final deck = shuffled(schnapsenDeck, random);
    for (var seat = 0; seat < seats.players; seat++) {
      int level(int p) => seats.together(p, seat) ? 0 : 1;
      final match = ContractMatch(seats)..deal(deck);
      while (match.toMove != null) {
        final p = match.toMove!;
        final time = Stopwatch()..start();
        final move = bots[level(p)].chooseMove(ContractView.of(match, p));
        if (time.elapsed > slowest) slowest = time.elapsed;
        move.applyTo(match, p);
      }
      final contract = match.board.contract;
      played[contract] = (played[contract] ?? 0) + 1;
      if (match.board.result!.declarerWon) {
        won[contract] = (won[contract] ?? 0) + 1;
      }
      for (var p = 0; p < seats.players; p++) {
        points[level(p)] += match.scores[p];
        count[level(p)]++;
      }
    }
  }
  String average(int i) => (points[i] / count[i]).toStringAsFixed(2);
  print('${names[0]}: ${average(0)} Punkte je Runde, '
      '${names[1]}: ${average(1)}');
  for (final c in Contract.values) {
    if (played[c] case final n?) {
      print('${c.label}: $n-mal, davon ${won[c] ?? 0} gewonnen');
    }
  }
  print('längste Bedenkzeit: ${slowest.inMilliseconds} ms');
}
