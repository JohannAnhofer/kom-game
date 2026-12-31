import 'dart:math';

import 'package:card_core/card_core.dart';

import 'apart.dart';

const _timeLimit = Duration(milliseconds: 800);

/// Berechnet den Zug von [bot], ohne die Oberfläche anzuhalten.
///
/// Eine längere Suche läuft auf Handy und Server in einem Isolate. Im Browser
/// gibt es keine Isolates, dort rechnet sie in kurzen Häppchen zwischen den
/// Bildern.
Future<M> thinkInBackground<V, M>(TableBot<V, M> bot, V view) async {
  final search = bot.search(view);
  if (search == null) return bot.chooseMove(view);
  // Oft bleibt nur ein Zug, oder er steht nach Faustregeln fest.
  if (search.isDone) return search.best;
  if (canRunApart) {
    return runApart(_searchApart<V, M>, (bot, view, Random().nextInt(1 << 31)));
  }
  final total = Stopwatch()..start();
  while (!search.isDone && total.elapsed < _timeLimit) {
    final slice = Stopwatch()..start();
    while (!search.isDone && slice.elapsedMilliseconds < 6) {
      search.step();
    }
    await Future<void>.delayed(Duration.zero);
  }
  return search.best;
}

M _searchApart<V, M>((TableBot<V, M>, V, int) job) {
  final (bot, view, seed) = job;
  final search = bot.search(view, random: Random(seed))!;
  final total = Stopwatch()..start();
  while (!search.isDone && total.elapsed < _timeLimit) {
    search.step();
  }
  return search.best;
}
