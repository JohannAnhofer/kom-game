import 'dart:math';

import 'package:card_core/card_core.dart';

import 'dice.dart';
import 'events.dart';
import 'rules.dart';

/// Ob [cards] gelegt werden dürfen, wenn [toBeat] zu stechen ist: gleich viele
/// Karten einer höheren Höhe.
bool kroneMayPlay(List<Card> cards, KronePlayed? toBeat) {
  if (cards.isEmpty || cards.toSet().length != cards.length) return false;
  final rank = cards.first.rank;
  if (cards.any((c) => c.rank != rank)) return false;
  return toBeat == null || (cards.length == toBeat.size && rank > toBeat.rank);
}

/// Alle erlaubten Züge aus [hand], je Höhe und Anzahl einer.
List<List<Card>> kroneOptions(List<Card> hand, KronePlayed? toBeat) {
  final byRank = <Rank, List<Card>>{};
  for (final c in sortedCards(hand)) {
    byRank.putIfAbsent(c.rank, () => []).add(c);
  }
  return [
    for (final MapEntry(key: rank, value: cards) in byRank.entries)
      if (toBeat == null)
        for (var n = 1; n <= cards.length; n++) cards.sublist(0, n)
      else if (rank > toBeat.rank && cards.length >= toBeat.size)
        cards.sublist(0, toBeat.size),
  ];
}

/// Eine Runde: Tribut und Almosen, die Frage, wer beginnt, und Stiche, bis nur
/// noch einer Karten hat.
///
/// Plätze sind 0..n-1 im Uhrzeigersinn; „links“ ist der nächste Index.
class KroneRound {
  /// [lastFinishOrder] ist die Platzierung der vorigen Runde; ohne sie gibt es
  /// weder Tribut noch Almosen.
  KroneRound({
    required List<List<Card>> hands,
    required List<int>? lastFinishOrder,
    required Random random,
  })  : _hands = [for (final h in hands) sortedCards(h)],
        _random = random {
    if (lastFinishOrder case final order?) {
      _payTribute(from: order.last, to: order[0], count: 2);
      _payTribute(from: order[order.length - 2], to: order[1], count: 1);
      _toMove = order[0];
    } else {
      _begin();
    }
  }

  final List<List<Card>> _hands;
  final Random _random;
  final List<KroneEvent> _events = [];

  /// Offene Almosen: Wer gibt wem?
  final List<(int, int)> _almsDue = [];

  late int _toMove;

  /// Wer im laufenden Stich schon gelegt oder gepasst hat.
  final Set<int> _acted = {};
  final List<int> _finishOrder = [];

  int get playerCount => _hands.length;

  /// Wer am Zug ist; `null`, wenn die Runde vorbei ist.
  int? get toMove => isOver ? null : _toMove;

  /// Wer gerade Almosen geben muss.
  bool get awaitsAlms => _almsDue.isNotEmpty;

  /// Die zu stechenden Karten; `null`, wenn neu angespielt wird.
  KronePlayed? get toBeat => kroneToBeat(_events);

  List<Card> hand(int player) => List.unmodifiable(_hands[player]);

  bool hasActed(int player) => _acted.contains(player);

  bool hasFinished(int player) => _finishOrder.contains(player);

  /// Wer in welcher Reihenfolge fertig wurde. Vollständig, sobald [isOver].
  List<int> get finishOrder => List.unmodifiable(_finishOrder);

  List<KroneEvent> get events => List.unmodifiable(_events);

  bool get isOver => _finishOrder.length == playerCount;

  /// König oder Prinz geben alle Karten der Höhe [rank] her.
  void giveAlms(int player, Rank rank) {
    _checkTurn(player);
    if (!awaitsAlms) throw IllegalMoveException('Es gibt keine Almosen');
    final cards = _hands[player].where((c) => c.rank == rank).toList();
    if (cards.isEmpty) {
      throw IllegalMoveException('Keine Karte dieser Höhe auf der Hand');
    }
    final (_, to) = _almsDue.removeAt(0);
    _move(cards, player, to);
    _events.add(KroneAlms(player, to, cards.length, cards));
    if (awaitsAlms) {
      _toMove = _almsDue.first.$1;
    } else {
      _begin();
    }
  }

  void play(int player, List<Card> cards) {
    _checkPlaying(player);
    if (!cards.every(_hands[player].contains)) {
      throw IllegalMoveException('Karte ist nicht auf der Hand');
    }
    if (!kroneMayPlay(cards, toBeat)) {
      throw IllegalMoveException('$cards darf hier nicht gelegt werden');
    }
    _hands[player].removeWhere(cards.contains);
    _acted.add(player);
    _events.add(KronePlayed(player, List.unmodifiable(cards)));
    if (_hands[player].isEmpty) {
      _finish(player);
      if (_finishOrder.length == playerCount - 1) {
        _finish(_nextWithCards(player));
        return;
      }
    }
    _advance(player);
  }

  void pass(int player) {
    _checkPlaying(player);
    if (toBeat == null) {
      throw IllegalMoveException('Beim Ausspielen kann man nicht passen');
    }
    _pass(player);
  }

  void _pass(int player, {bool automatic = false}) {
    _acted.add(player);
    _events.add(KronePassed(player, automatic: automatic));
    _advance(player);
  }

  void _checkTurn(int player) {
    if (player != toMove) {
      throw IllegalMoveException('Spieler $player ist nicht am Zug');
    }
  }

  void _checkPlaying(int player) {
    _checkTurn(player);
    if (awaitsAlms) throw IllegalMoveException('Zuerst kommen die Almosen');
  }

  void _payTribute({required int from, required int to, required int count}) {
    final cards = bestCards(_hands[from], count);
    _move(cards, from, to);
    _events.add(KroneTribute(from, to, count, cards));
    _almsDue.add((to, from));
  }

  void _move(List<Card> cards, int from, int to) {
    _hands[from].removeWhere(cards.contains);
    _hands[to] = sortedCards([..._hands[to], ...cards]);
  }

  /// Bestimmt, wer anspielt: wer die Startkarte hat, sonst der höchste Wurf.
  void _begin() {
    for (final (player, hand) in _hands.indexed) {
      final card = hand.where(isStartCard).firstOrNull;
      if (card == null) continue;
      hand.remove(card);
      _events.add(KroneStartCard(player, card));
      _toMove = player;
      return;
    }
    var rolling = [for (var p = 0; p < playerCount; p++) p];
    while (rolling.length > 1) {
      final roll = KroneRolled({
        for (final p in rolling) p: Die.d20.roll(_random),
      });
      _events.add(roll);
      rolling = roll.best;
    }
    _toMove = rolling.single;
  }

  void _finish(int player) {
    _events.add(KroneFinished(player, _finishOrder.length));
    _finishOrder.add(player);
  }

  /// Nach einem Zug von [player]: Der Nächste, der im Stich noch nicht dran
  /// war, oder ein neuer Stich. Wer nicht stechen kann, passt von selbst.
  void _advance(int player) {
    for (var i = 1; i < playerCount; i++) {
      final next = (player + i) % playerCount;
      if (hasFinished(next) || hasActed(next)) continue;
      _toMove = next;
      if (kroneOptions(_hands[next], toBeat).isEmpty) {
        _pass(next, automatic: true);
      }
      return;
    }
    final winner = toBeat!.player;
    _events.add(KroneTrickWon(winner));
    _acted.clear();
    // Ist der Gewinner schon fertig, spielt links von ihm an.
    _toMove = hasFinished(winner) ? _nextWithCards(winner) : winner;
  }

  int _nextWithCards(int from) {
    var p = (from + 1) % playerCount;
    while (hasFinished(p)) {
      p = (p + 1) % playerCount;
    }
    return p;
  }
}
