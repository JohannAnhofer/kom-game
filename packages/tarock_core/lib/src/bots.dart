import 'dart:math';

import 'package:card_core/card_core.dart';

import 'board.dart';
import 'moves.dart';
import 'search.dart';
import 'sim.dart';
import 'cards.dart';
import 'tarock_game.dart';
import 'view.dart';

/// Spielt [view] nach Faustregeln weiter.
TarockMove _ruleOfThumb(TarockView view) =>
    TarockMove.play(tarockDeck[TarockSim.fromView(view).choose()]);

TarockMove _search(TarockView view, Random random, int deals) {
  final search = TarockSearch(view, random: random, deals: deals);
  while (!search.isDone) {
    search.step();
  }
  return search.best;
}

/// Stufe „Leicht“: schätzt die eigene Hand nur grob ein und legt oft
/// irgendetwas.
class TarockEasyBot extends TarockBot {
  TarockEasyBot({Random? random}) : _random = random ?? Random();
  final Random _random;

  @override
  TarockMove chooseMove(TarockView view) {
    final step = view.board.step;
    if (step != TarockStep.play) {
      return _search(view, _random, step == TarockStep.announce ? 20 : 4);
    }
    if (_random.nextDouble() < 0.6) return _ruleOfThumb(view);
    return TarockMove.play(view.legal[_random.nextInt(view.legal.length)]);
  }
}

/// Stufe „Mittel“: prüft vor dem Ausspielen, was sich lohnt, und spielt nach
/// Faustregeln.
class TarockMediumBot extends TarockBot {
  TarockMediumBot({Random? random}) : _random = random ?? Random();
  static const _deals = 40;
  final Random _random;

  @override
  TarockSearch? search(TarockView view, {Random? random}) => _byRule(view)
      ? null
      : TarockSearch(view, random: random ?? _random, deals: _deals);

  @override
  TarockMove chooseMove(TarockView view) =>
      _byRule(view) ? _ruleOfThumb(view) : _search(view, _random, _deals);

  /// Liegen alle Karten offen, rechnet auch diese Stufe nach.
  static bool _byRule(TarockView view) =>
      view.board.step == TarockStep.play && view.board.open == null;
}

/// Stufe „Schwer“: spielt auch jede Karte mit vielen möglichen Verteilungen
/// durch, nach besseren Faustregeln, und rechnet die letzten Stiche genau aus.
class TarockHardBot extends TarockBot
    with SearchingBot<TarockView, TarockMove> {
  TarockHardBot({Random? random, this.deals = defaultDeals})
      : _random = random ?? Random();

  static const defaultDeals = 150;
  final Random _random;
  final int deals;

  @override
  TarockSearch search(TarockView view, {Random? random}) => TarockSearch(
        view,
        random: random ?? _random,
        deals: deals,
        sharp: true,
      );
}
