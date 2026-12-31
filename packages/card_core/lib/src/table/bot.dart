import 'dart:math';

/// Eine KI, die aus dem Blick [V] eines Spielers einen Zug [M] wählt. Der Blick
/// enthält nie fremde Karten.
abstract class TableBot<V, M> {
  M chooseMove(V view);

  /// Die schrittweise Suche nach dem Zug, wenn er länger dauern kann. `null`,
  /// wenn [chooseMove] sofort antwortet.
  MoveSearch<M>? search(V view, {Random? random}) => null;
}

/// Eine KI, die jeden Zug mit [search] berechnet.
abstract mixin class SearchingBot<V, M> implements TableBot<V, M> {
  @override
  MoveSearch<M> search(V view, {Random? random});

  @override
  M chooseMove(V view) {
    final search = this.search(view);
    while (!search.isDone) {
      search.step();
    }
    return search.best;
  }
}

/// Eine Suche in kleinen Schritten. Sie lässt sich dazwischen unterbrechen,
/// damit die Oberfläche flüssig bleibt, oder nach einer Zeitgrenze beenden.
abstract interface class MoveSearch<M> {
  bool get isDone;
  void step();

  /// Der beste Zug nach allen bisherigen Schritten.
  M get best;
}

/// Lässt [bot] rechnen und liefert den Zug.
typedef BotThinking = Future<M> Function<V, M>(TableBot<V, M> bot, V view);

/// Rechnet sofort, ohne Rücksicht auf die Oberfläche.
Future<M> thinkNow<V, M>(TableBot<V, M> bot, V view) async =>
    bot.chooseMove(view);
