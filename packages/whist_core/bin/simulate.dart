import 'dart:math';

import 'package:whist_core/whist_core.dart';

/// Lässt zwei Paare gegeneinander spielen, jede Kartenverteilung zweimal mit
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
        'leicht' => WhistEasyBot(random: random),
        'mittel' => WhistMediumBot(),
        'schwer' => WhistHardBot(random: random),
        _ => throw ArgumentError('unbekannte Stufe: $n'),
      },
  ];
  final wins = [0, 0];
  var total = 0;
  var slowest = Duration.zero;
  for (var d = 0; d < deals; d++) {
    final deck = shuffled(whistDeck, random);
    var sum = 0;
    for (var side = 0; side < 2; side++) {
      final match = WhistMatch()..deal(deck);
      while (match.toMove != null) {
        final p = match.toMove!;
        final time = Stopwatch()..start();
        final card = bots[(p + side) % 2].chooseCard(WhistView.of(match, p));
        if (time.elapsed > slowest) slowest = time.elapsed;
        match.play(p, card);
      }
      sum += match.tricks[side];
    }
    total += sum;
    if (sum != 13) wins[sum > 13 ? 0 : 1]++;
  }
  print('${names[0]}: ${(total / deals / 2).toStringAsFixed(2)} von 13 '
      'Stichen, besser in ${wins[0]}, schlechter in ${wins[1]} von $deals '
      'Verteilungen');
  print('längste Bedenkzeit: ${slowest.inMilliseconds} ms');
}
