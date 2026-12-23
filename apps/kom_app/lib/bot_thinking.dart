import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:praesident_core/praesident_core.dart';
import 'package:whist_core/whist_core.dart';

/// Berechnet den Zug eines Bots, ohne die Oberfläche anzuhalten.
typedef BotThinking = Future<BotMove> Function(Bot bot, PlayerView view);

const _timeLimit = Duration(milliseconds: 800);

/// Standard: „Schwer“ rechnet auf dem Handy in einem Isolate. Im Browser gibt
/// es keine Isolates, dort rechnet es in kurzen Häppchen zwischen den Bildern.
Future<BotMove> thinkInBackground(Bot bot, PlayerView view) async {
  if (bot is! HardBot) return bot.chooseMove(view);
  if (!kIsWeb) {
    return compute(_search, (view, bot.deals, Random().nextInt(1 << 31)));
  }
  final search = MonteCarloSearch(view, deals: bot.deals);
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

/// Dasselbe für Whist.
Future<Card> thinkWhistInBackground(WhistBot bot, WhistView view) async {
  if (bot is! WhistHardBot) return bot.chooseCard(view);
  if (!kIsWeb) {
    return compute(_searchWhist, (view, bot.deals, Random().nextInt(1 << 31)));
  }
  final search = WhistSearch(view, deals: bot.deals);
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

Card _searchWhist((WhistView, int, int) job) {
  final (view, deals, seed) = job;
  final search = WhistSearch(view, deals: deals, random: Random(seed));
  final total = Stopwatch()..start();
  while (!search.isDone && total.elapsed < _timeLimit) {
    search.step();
  }
  return search.best;
}

BotMove _search((PlayerView, int, int) job) {
  final (view, deals, seed) = job;
  final search = MonteCarloSearch(view, deals: deals, random: Random(seed));
  final total = Stopwatch()..start();
  while (!search.isDone && total.elapsed < _timeLimit) {
    search.step();
  }
  return search.best;
}
