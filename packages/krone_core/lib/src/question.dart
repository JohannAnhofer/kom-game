import 'package:card_core/card_core.dart';

import 'abilities.dart';
import 'rules.dart';

/// Worum es in einer [KroneQuestion] geht. Danach richtet sich, was die Nummern
/// in der Antwort bedeuten.
enum KroneAsk {
  /// Einen der Spieler.
  player,

  /// Karten; von denen in `single` höchstens `limit`.
  cards,

  /// Genau `count` Karten für Spieler `to`, darunter eine aus `need`.
  gift,

  /// Höchstens `limit` Karten oder beliebig viele einer Höhe.
  discard,

  /// Von jedem Besitzer höchstens `limit` Karten oder alle von einem.
  loot,

  /// Von jedem Besitzer genau eine Karte.
  oneEach,

  /// Genau zwei Karten gleicher Höhe.
  pair,

  /// Nichts: Man sieht sich nur die Karten der Besitzer an.
  look,

  /// Eine der Kartengruppen in `sets`.
  play,

  /// Für jede Karte der neue Besitzer, eine Nummer in `players`.
  deal,

  /// Alle Spieler in einer neuen Reihenfolge.
  order,

  /// Eine der `options`.
  option,
}

/// Jemand muss etwas entscheiden, meist wegen einer Fähigkeit.
class KroneQuestion {
  const KroneQuestion(
    this.player,
    this.ask,
    this.ability, {
    int? on,
    this.players = const [],
    this.cards = const [],
    this.owners = const [],
    this.single = const {},
    this.need = const {},
    this.sets = const [],
    this.options = const [],
    this.limit = 1,
    this.count = 0,
    this.to,
    this.cause,
    this.optional = true,
  }) : on = on ?? player;

  factory KroneQuestion.fromJson(Map<String, Object?> json) {
    KroneAbility? ability(String key) => switch (json[key]) {
          null => null,
          final name => KroneAbility.values.byName(name as String),
        };
    List<int> numbers(String key) =>
        (json[key] as List? ?? const []).cast<int>();
    List<List<int>> lists(String key) => [
          for (final l in json[key] as List? ?? const [])
            (l as List).cast<int>(),
        ];
    List<Card> cards(String key) =>
        [for (final id in numbers(key)) kroneDeck[id]];
    return KroneQuestion(
      json['player']! as int,
      KroneAsk.values.byName(json['ask']! as String),
      ability('ability'),
      on: json['on']! as int,
      players: numbers('players'),
      cards: cards('cards'),
      owners: numbers('owners'),
      single: cards('single').toSet(),
      need: cards('need').toSet(),
      sets: lists('sets'),
      options: lists('options'),
      limit: json['limit']! as int,
      count: json['count']! as int,
      to: json['to'] as int?,
      cause: ability('cause'),
      optional: json['optional']! as bool,
    );
  }

  /// Wer entscheidet.
  final int player;
  final KroneAsk ask;

  /// Worum es geht; `null` beim Tribut und bei der Wahl zwischen mehreren
  /// Fähigkeiten nach einem Stich.
  final KroneAbility? ability;

  /// Für wen [player] entscheidet, meist für sich selbst.
  final int on;

  /// Bei der Jägerin die Spieler nach ihr in Sitzreihenfolge: Wer gewählt
  /// wird, ist samt allen davor übersprungen. Beim Runenschild steht hier, wen
  /// [cause] treffen soll, wenn das schon feststeht.
  final List<int> players;
  final List<Card> cards;

  /// Wem die [cards] gehören, wenn es verschiedene sind.
  final List<int> owners;
  final Set<Card> single;
  final Set<Card> need;
  final List<List<int>> sets;

  /// Was die Zahlen bedeuten, hängt von [ability] ab: Dauer und Stärke, Höhe,
  /// Farbe, Wirkung oder eine Art, Karten zu legen. Bei der Wahl zwischen
  /// mehreren Fähigkeiten gehört zu jeder Karte die Nummer der ihren.
  final List<List<int>> options;

  /// Bei der Frage nach einem Spieler und beim Gelehrten: 2, wenn die Fähigkeit
  /// doppelt wirkt.
  final int limit;

  /// So viele Karten sind abzugeben.
  final int count;

  /// Wer die gewählten Karten bekommt oder wer angreift.
  final int? to;

  /// Die Fähigkeit, gegen die [ability] helfen, die der Gelehrte lernen oder
  /// die der Goldzwerg wiederholen soll.
  final KroneAbility? cause;

  /// Man darf auch ablehnen, mit einer leeren Antwort.
  final bool optional;

  /// Karten sind abzugeben. Ablehnen kann man das nicht.
  bool get isGift => ask == KroneAsk.gift;

  /// Nur [player] darf wissen, dass es sie gibt: Wer eine Fähigkeit verhindern
  /// kann, verrät es erst, wenn er es tut.
  bool get isSecret =>
      ability == KroneAbility.runeShield ||
      to != null && (ability?.isStatue ?? false) && (cause?.isStatue ?? false);

  /// Ob [choices] eine erlaubte Antwort ist.
  bool allows(List<int> choices) {
    if (choices.isEmpty) return optional;
    if (ask == KroneAsk.deal) {
      if (choices.length != cards.length ||
          choices.any((i) => i < 0 || i >= players.length)) {
        return false;
      }
      final moved = [
        for (final (i, c) in choices.indexed)
          if (players[c] != owners[i]) i,
      ].length;
      return limit == 0 || moved <= limit;
    }
    final length = switch (ask) {
      KroneAsk.player || KroneAsk.order => players.length,
      KroneAsk.option => options.length,
      _ => cards.length,
    };
    if (choices.toSet().length != choices.length ||
        choices.any((i) => i < 0 || i >= length)) {
      return false;
    }
    bool has(Set<Card> some, int i) => some.contains(cards[i]);
    switch (ask) {
      case KroneAsk.player || KroneAsk.option:
        return choices.length == 1;
      case KroneAsk.cards:
        return choices.where((i) => has(single, i)).length <= limit;
      case KroneAsk.gift:
        return choices.length == count &&
            (need.isEmpty || choices.any((i) => has(need, i)));
      case KroneAsk.discard:
        return choices.length <= limit ||
            {for (final i in choices) cards[i].rank}.length == 1;
      case KroneAsk.loot:
        final from = {for (final i in choices) owners[i]};
        return from.length == 1 ||
            from.every(
              (p) => choices.where((i) => owners[i] == p).length <= limit,
            );
      case KroneAsk.oneEach:
        final from = {for (final i in choices) owners[i]};
        return from.length == choices.length &&
            from.length == owners.toSet().length;
      case KroneAsk.pair:
        return choices.length == 2 &&
            {for (final i in choices) cards[i].rank}.length == 1;
      case KroneAsk.look:
        return false;
      case KroneAsk.play:
        return sets.any(
          (s) => s.length == choices.length && s.every(choices.contains),
        );
      case KroneAsk.order:
        return choices.length == players.length;
      case KroneAsk.deal:
        return false;
    }
  }

  /// Die Frage, wie sie Platz [viewer] von [size] sieht.
  KroneQuestion seenBy(int viewer, int size) {
    int turned(int p) => (p - viewer) % size;
    return KroneQuestion(
      turned(player),
      ask,
      ability,
      on: turned(on),
      players: players.map(turned).toList(),
      cards: cards,
      owners: owners.map(turned).toList(),
      single: single,
      need: need,
      sets: sets,
      options: options,
      limit: limit,
      count: count,
      to: to == null ? null : turned(to!),
      cause: cause,
      optional: optional,
    );
  }

  Map<String, Object?> toJson() {
    List<int> ids(Iterable<Card> cards) => [for (final c in cards) c.id];
    return {
      'player': player,
      'ask': ask.name,
      'ability': ability?.name,
      'on': on,
      'limit': limit,
      'count': count,
      'optional': optional,
      if (to != null) 'to': to,
      if (cause != null) 'cause': cause!.name,
      if (cards.isNotEmpty) 'cards': ids(cards),
      if (single.isNotEmpty) 'single': ids(single),
      if (need.isNotEmpty) 'need': ids(need),
      if (players.isNotEmpty) 'players': players,
      if (owners.isNotEmpty) 'owners': owners,
      if (sets.isNotEmpty) 'sets': sets,
      if (options.isNotEmpty) 'options': options,
    };
  }
}
