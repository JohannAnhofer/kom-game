import 'dart:math';

import 'package:whist_core/whist_core.dart';

/// Wie `simulate.dart`, aber Whist zu zweit:
///
///     dart run bin/simulate_duel.dart 200 1 schwer mittel
void main(List<String> args) {
  final deals = args.isEmpty ? 200 : int.parse(args[0]);
  final random = Random(args.length < 2 ? 1 : int.parse(args[1]));
  final names = args.length < 4 ? ['mittel', 'leicht'] : args.sublist(2, 4);
  final bots = [
    for (final n in names)
      switch (n) {
        'leicht' => DuelEasyBot(random: random),
        'mittel' => DuelMediumBot(),
        'schwer' => DuelHardBot(random: random),
        _ => throw ArgumentError('unbekannte Stufe: $n'),
      },
  ];
  var total = 0;
  var wins = 0;
  final slowest = [Duration.zero, Duration.zero];
  for (var d = 0; d < deals; d++) {
    final deck = shuffled(whistDeck, random);
    for (var side = 0; side < 2; side++) {
      final match = DuelMatch()..deal(deck);
      while (match.toMove != null) {
        final p = match.toMove!;
        final phase = match.board.counts ? 1 : 0;
        final time = Stopwatch()..start();
        final card = bots[(p + side) % 2].chooseCard(DuelView.of(match, p));
        if (time.elapsed > slowest[phase]) slowest[phase] = time.elapsed;
        match.play(p, card);
      }
      total += match.board.tricks[side];
      if (match.board.tricks[side] > 6) wins++;
    }
  }
  print('${names[0]}: ${(total / deals / 2).toStringAsFixed(2)} von 13 '
      'Stichen, $wins von ${deals * 2} Runden gewonnen');
  print('längste Bedenkzeit: mit Stapel ${slowest[0].inMilliseconds} ms, '
      'danach ${slowest[1].inMilliseconds} ms');
}
