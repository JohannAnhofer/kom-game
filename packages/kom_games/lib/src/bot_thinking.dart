import 'dart:math';

import 'package:krone_core/krone_core.dart';
import 'package:praesident_core/praesident_core.dart';
import 'package:schnapsen_core/schnapsen_core.dart';
import 'package:whist_core/whist_core.dart';

import 'apart.dart';

/// Berechnet den Zug eines Bots, ohne die Oberfläche anzuhalten.
typedef BotThinking = Future<BotMove> Function(Bot bot, PlayerView view);

const _timeLimit = Duration(milliseconds: 800);

/// Standard: „Schwer“ rechnet auf Handy und Server in einem Isolate. Im
/// Browser gibt es keine Isolates, dort rechnet es in kurzen Häppchen zwischen
/// den Bildern.
Future<BotMove> thinkInBackground(Bot bot, PlayerView view) async {
  if (bot is! HardBot) return bot.chooseMove(view);
  if (canRunApart) {
    return runApart(_search, (view, bot.deals, Random().nextInt(1 << 31)));
  }
  final search = MonteCarloSearch(view, deals: bot.deals);
  await _inSlices(() => search.isDone, search.step);
  return search.best;
}

/// Dasselbe für Whist.
Future<Card> thinkWhistInBackground(WhistBot bot, WhistView view) async {
  if (bot is! WhistHardBot) return bot.chooseCard(view);
  if (canRunApart) {
    return runApart(_searchWhist, (view, bot.deals, Random().nextInt(1 << 31)));
  }
  final search = WhistSearch(view, deals: bot.deals);
  await _inSlices(() => search.isDone, search.step);
  return search.best;
}

/// Dasselbe für Whist zu zweit.
Future<Card> thinkDuelInBackground(DuelBot bot, DuelView view) async {
  if (bot is! DuelHardBot) return bot.chooseCard(view);
  if (canRunApart) {
    return runApart(_searchDuel, (view, bot.deals, Random().nextInt(1 << 31)));
  }
  final search = DuelSearch(view, deals: bot.deals);
  await _inSlices(() => search.isDone, search.step);
  return search.best;
}

/// Dasselbe für Knock-out-Whist.
Future<KnockoutMove> thinkKnockoutInBackground(
  KnockoutBot bot,
  KnockoutView view,
) async {
  if (bot is! KnockoutHardBot) return bot.chooseMove(view);
  if (canRunApart) {
    return runApart(_searchKnockout, (
      view,
      bot.deals,
      Random().nextInt(1 << 31),
    ));
  }
  final search = KnockoutSearch(view, deals: bot.deals);
  await _inSlices(() => search.isDone, search.step);
  return search.best;
}

/// Dasselbe für Solo-Whist.
Future<SoloMove> thinkSoloInBackground(SoloBot bot, SoloView view) async {
  if (bot is! SoloHardBot) return bot.chooseMove(view);
  if (canRunApart) {
    return runApart(_searchSolo, (view, bot.deals, Random().nextInt(1 << 31)));
  }
  final search = SoloSearch(view, deals: bot.deals);
  await _inSlices(() => search.isDone, search.step);
  return search.best;
}

/// Dasselbe für Schnapsen.
Future<SchnapsenMove> thinkSchnapsenInBackground(
  SchnapsenBot bot,
  SchnapsenView view,
) async {
  if (bot is! SchnapsenHardBot) return bot.chooseMove(view);
  if (canRunApart) {
    return runApart(_searchSchnapsen, (
      view,
      bot.deals,
      Random().nextInt(1 << 31),
    ));
  }
  final search = SchnapsenSearch(view, deals: bot.deals);
  await _inSlices(() => search.isDone, search.step);
  return search.best;
}

/// Dasselbe für Schnapsen mit Ansagen. Auch „Mittel“ rechnet beim Ansagen.
Future<ContractMove> thinkContractInBackground(
  ContractBot bot,
  ContractView view,
) async {
  final search = bot.search(view);
  // Nach Faustregeln steht der Zug schon fest.
  if (search.isDone) return search.best;
  if (canRunApart) {
    return runApart(_searchContract, (bot, view, Random().nextInt(1 << 31)));
  }
  await _inSlices(() => search.isDone, search.step);
  return search.best;
}

/// Dasselbe für Kingsrush.
Future<KroneMove> thinkKroneInBackground(KroneBot bot, KroneView view) async {
  if (bot is! KroneHardBot) return bot.chooseMove(view);
  if (canRunApart) {
    return runApart(_searchKrone, (view, bot.deals, Random().nextInt(1 << 31)));
  }
  final search = KroneSearch(view, deals: bot.deals);
  await _inSlices(() => search.isDone, search.step);
  return search.best;
}

Future<void> _inSlices(bool Function() isDone, void Function() step) async {
  final total = Stopwatch()..start();
  while (!isDone() && total.elapsed < _timeLimit) {
    final slice = Stopwatch()..start();
    while (!isDone() && slice.elapsedMilliseconds < 6) {
      step();
    }
    await Future<void>.delayed(Duration.zero);
  }
}

void _atOnce(bool Function() isDone, void Function() step) {
  final total = Stopwatch()..start();
  while (!isDone() && total.elapsed < _timeLimit) {
    step();
  }
}

BotMove _search((PlayerView, int, int) job) {
  final (view, deals, seed) = job;
  final search = MonteCarloSearch(view, deals: deals, random: Random(seed));
  _atOnce(() => search.isDone, search.step);
  return search.best;
}

Card _searchWhist((WhistView, int, int) job) {
  final (view, deals, seed) = job;
  final search = WhistSearch(view, deals: deals, random: Random(seed));
  _atOnce(() => search.isDone, search.step);
  return search.best;
}

Card _searchDuel((DuelView, int, int) job) {
  final (view, deals, seed) = job;
  final search = DuelSearch(view, deals: deals, random: Random(seed));
  _atOnce(() => search.isDone, search.step);
  return search.best;
}

KnockoutMove _searchKnockout((KnockoutView, int, int) job) {
  final (view, deals, seed) = job;
  final search = KnockoutSearch(view, deals: deals, random: Random(seed));
  _atOnce(() => search.isDone, search.step);
  return search.best;
}

SoloMove _searchSolo((SoloView, int, int) job) {
  final (view, deals, seed) = job;
  final search = SoloSearch(view, deals: deals, random: Random(seed));
  _atOnce(() => search.isDone, search.step);
  return search.best;
}

SchnapsenMove _searchSchnapsen((SchnapsenView, int, int) job) {
  final (view, deals, seed) = job;
  final search = SchnapsenSearch(view, deals: deals, random: Random(seed));
  _atOnce(() => search.isDone, search.step);
  return search.best;
}

ContractMove _searchContract((ContractBot, ContractView, int) job) {
  final (bot, view, seed) = job;
  final search = bot.search(view, random: Random(seed));
  _atOnce(() => search.isDone, search.step);
  return search.best;
}

KroneMove _searchKrone((KroneView, int, int) job) {
  final (view, deals, seed) = job;
  final search = KroneSearch(view, deals: deals, random: Random(seed));
  _atOnce(() => search.isDone, search.step);
  return search.best;
}
