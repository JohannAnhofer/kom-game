import 'dart:math';

import 'package:card_core/card_core.dart';

import 'round.dart';
import 'settings.dart';

/// Titel nach einer Runde.
enum Title {
  president('Präsident', 'President', 3),
  vicePresident('Vizepräsident', 'Vice President', 2),
  citizen('Volk', 'Citizen', 1),
  viceScum('Vize-Arschloch', 'Vice Asshole', 0),
  scum('Arschloch', 'Asshole', 0);

  const Title(this._german, this._english, this.points);
  final String _german;
  final String _english;
  String get label => tr(_german, _english);
  final int points;
}

/// Titel für jeden Platz (Platz 1 zuerst) bei [players] Spielern.
List<Title> titlesForPlayerCount(int players) {
  if (players < 3) {
    return [Title.president, Title.scum].take(players).toList();
  }
  if (players == 3) return [Title.president, Title.citizen, Title.scum];
  return [
    Title.president,
    Title.vicePresident,
    for (var i = 0; i < players - 4; i++) Title.citizen,
    Title.viceScum,
    Title.scum,
  ];
}

/// Titel jedes Spielers nach der Platzierung [order] (Platz 1 zuerst).
List<Title> titlesForFinishOrder(List<int> order) {
  final byPlace = titlesForPlayerCount(order.length);
  final result = List<Title>.filled(order.length, Title.citizen);
  for (var place = 0; place < order.length; place++) {
    result[order[place]] = byPlace[place];
  }
  return result;
}

/// Spieler mit dem höchsten Punktestand (bei Gleichstand mehrere).
List<int> leadersByScore(List<int> scores) {
  final best = scores.reduce(max);
  return [
    for (var p = 0; p < scores.length; p++)
      if (scores[p] == best) p
  ];
}

/// Ein Kartentausch vor der Runde: [from] gibt automatisch seine
/// [count] besten Karten an [to]; [to] gibt danach [count] Karten
/// eigener Wahl zurück.
class Exchange {
  Exchange(this.from, this.to, this.count);
  final int from;
  final int to;
  final int count;

  /// Die erzwungen abgegebenen Karten (stehen nach dem Austeilen fest).
  List<Card> forcedCards = const [];

  /// Die zurückgegebenen Karten; `null`, solange [to] nicht gewählt hat.
  List<Card>? returnedCards;

  bool get isDone => returnedCards != null;
}

/// Eine Partie über mehrere Runden mit Austeilen, Kartentausch und Wertung.
class Match implements CardMatch {
  Match({
    required this.playerCount,
    this.settings = const RuleSettings(),
    int firstDealer = 0,
    Random? random,
  })  : _random = random ?? Random(),
        _dealer = firstDealer,
        scores = List.filled(playerCount, 0) {
    if (playerCount < 3) {
      throw ArgumentError.value(playerCount, 'playerCount', 'mindestens 3');
    }
    if (settings.packs * cardsPerPack < playerCount) {
      throw ArgumentError('zu wenige Karten für $playerCount Spieler');
    }
  }

  /// Setzt eine Partie nach [completedRounds] gespielten Runden fort.
  /// Danach geht es mit [startNextRound] weiter.
  factory Match.resume({
    required RuleSettings settings,
    required int completedRounds,
    required List<int> scores,
    required List<int> lastFinishOrder,
    Random? random,
  }) {
    final n = scores.length;
    if (completedRounds < 1 || completedRounds >= settings.rounds) {
      throw ArgumentError.value(completedRounds, 'completedRounds');
    }
    if (lastFinishOrder.length != n ||
        lastFinishOrder.toSet().length != n ||
        lastFinishOrder.any((p) => p < 0 || p >= n)) {
      throw ArgumentError.value(lastFinishOrder, 'lastFinishOrder');
    }
    final match = Match(playerCount: n, settings: settings, random: random)
      ..roundNumber = completedRounds
      ..lastFinishOrder = List.unmodifiable(lastFinishOrder);
    match.scores.setAll(0, scores);
    return match;
  }

  final int playerCount;
  final RuleSettings settings;
  final Random _random;
  final int _dealer;

  /// Punktestand je Spieler.
  final List<int> scores;

  @override
  int roundNumber = 0;
  @override
  MatchPhase phase = MatchPhase.roundOver;

  /// Platzierung der letzten abgeschlossenen Runde (Platz 1 zuerst).
  List<int>? lastFinishOrder;

  List<Exchange> exchanges = const [];
  late List<List<Card>> _hands;
  RoundState? round;

  @override
  List<RoundEvent> get events => round?.events ?? const [];

  /// `null` auch während des Tauschs, siehe [pendingReturns].
  @override
  int? get toMove => phase == MatchPhase.playing ? round!.toMove : null;

  /// Titel jedes Spielers aus der letzten Runde (`null` in Runde 1).
  List<Title>? get titles {
    final order = lastFinishOrder;
    return order == null ? null : titlesForFinishOrder(order);
  }

  /// Aktuelle Hand eines Spielers (auch während des Tauschs).
  List<Card> hand(int player) =>
      round?.hand(player) ?? List.unmodifiable(_hands[player]);

  /// Teilt aus und startet die nächste Runde. Ab Runde 2 folgt zuerst
  /// der Kartentausch ([phase] == [MatchPhase.exchange]).
  @override
  void startNextRound() {
    if (phase != MatchPhase.roundOver) {
      throw StateError('Runde läuft noch');
    }
    roundNumber++;
    final deck = shuffled(buildPacks(settings.packs), _random);
    _hands = List.generate(playerCount, (_) => <Card>[]);
    final order = _dealOrder();
    for (var i = 0; i < deck.length; i++) {
      _hands[order[i % playerCount]].add(deck[i]);
    }
    round = null;

    final previous = lastFinishOrder;
    if (previous == null) {
      exchanges = const [];
      _beginPlay(leader: (_dealer + 1) % playerCount);
      return;
    }
    exchanges = _plannedExchanges(previous);
    for (final ex in exchanges) {
      final given = bestCards(_hands[ex.from], ex.count);
      _hands[ex.from].removeWhere(given.contains);
      _hands[ex.to].addAll(given);
      ex.forcedCards = given;
    }
    phase = MatchPhase.exchange;
  }

  /// Reihenfolge beim Austeilen: in Runde 1 links vom Geber beginnend,
  /// danach vom Präsidenten abwärts nach Platzierung.
  List<int> _dealOrder() {
    final previous = lastFinishOrder;
    if (previous != null) return previous;
    return [for (var i = 1; i <= playerCount; i++) (_dealer + i) % playerCount];
  }

  List<Exchange> _plannedExchanges(List<int> order) {
    final president = order.first;
    final scum = order.last;
    final result = [Exchange(scum, president, 2)];
    if (playerCount >= 4) {
      result.add(Exchange(order[order.length - 2], order[1], 1));
    }
    return result;
  }

  /// Offene Rückgaben: wer muss noch wie viele Karten zurückgeben?
  List<Exchange> get pendingReturns =>
      exchanges.where((e) => !e.isDone).toList();

  /// [player] gibt [cards] an seinen Tauschpartner zurück.
  void returnCards(int player, List<Card> cards) {
    if (phase != MatchPhase.exchange) {
      throw StateError('kein Kartentausch aktiv');
    }
    final ex = exchanges.firstWhere(
      (e) => e.to == player && !e.isDone,
      orElse: () =>
          throw ArgumentError('Spieler $player muss nichts zurückgeben'),
    );
    if (cards.length != ex.count || cards.toSet().length != cards.length) {
      throw ArgumentError('genau ${ex.count} verschiedene Karten nötig');
    }
    final hand = _hands[player];
    if (!cards.every(hand.contains)) {
      throw ArgumentError('Karten nicht auf der Hand');
    }
    hand.removeWhere(cards.contains);
    _hands[ex.from].addAll(cards);
    ex.returnedCards = List.unmodifiable(cards);
    if (pendingReturns.isEmpty) {
      _beginPlay(leader: lastFinishOrder!.first);
    }
  }

  void _beginPlay({required int leader}) {
    round = RoundState(hands: _hands, leader: leader, settings: settings);
    phase = MatchPhase.playing;
  }

  /// Nach jedem Zug aufrufen: wertet eine beendete Runde aus.
  /// Liefert `true`, wenn die Runde gerade beendet wurde.
  bool checkRoundEnd() {
    final r = round;
    if (phase != MatchPhase.playing || r == null || !r.isOver) return false;
    lastFinishOrder = r.finishOrder;
    final t = titles!;
    for (var p = 0; p < playerCount; p++) {
      scores[p] += t[p].points;
    }
    phase = roundNumber >= settings.rounds
        ? MatchPhase.matchOver
        : MatchPhase.roundOver;
    return true;
  }

  /// Spieler mit dem höchsten Punktestand (bei Gleichstand mehrere).
  List<int> get leaders => leadersByScore(scores);
}
