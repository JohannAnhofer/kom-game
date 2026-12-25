import 'package:card_core/card_core.dart';

import 'rules.dart';

/// Ein Ereignis im Verlauf einer Runde (für Anzeige, Netzwerk und KI).
sealed class KroneEvent {
  const KroneEvent();

  factory KroneEvent.fromJson(List<Object?> json) {
    List<Card>? cards(Object? ids) => ids == null
        ? null
        : [for (final id in ids as List) kroneDeck[id as int]];
    return switch (json) {
      ['tribute', final int from, final int to, final int count, final c] =>
        KroneTribute(from, to, count, cards(c)),
      ['alms', final int from, final int to, final int count, final c] =>
        KroneAlms(from, to, count, cards(c)),
      ['roll', final List<Object?> rolls] => KroneRolled({
          for (final r in rolls) (r! as List)[0] as int: (r as List)[1] as int,
        }),
      ['start', final int p, final int id] => KroneStartCard(p, kroneDeck[id]),
      ['play', final int p, final List<Object?> ids] =>
        KronePlayed(p, cards(ids)!),
      ['pass', final int p, final bool automatic] =>
        KronePassed(p, automatic: automatic),
      ['trick', final int p] => KroneTrickWon(p),
      ['done', final int p, final int place] => KroneFinished(p, place),
      _ => throw FormatException('unbekanntes Ereignis: $json'),
    };
  }

  /// Das Ereignis, wie es Platz [viewer] von [players] sehen darf. Er selbst
  /// ist danach Platz 0.
  KroneEvent seenBy(int viewer, int players);

  List<Object?> toJson();
}

/// Karten, die verdeckt den Besitzer wechseln.
sealed class KroneGift extends KroneEvent {
  const KroneGift(this.from, this.to, this.count, this.cards);
  final int from;
  final int to;
  final int count;

  /// `null` für alle, die weder geben noch bekommen.
  final List<Card>? cards;

  bool involves(int player) => player == from || player == to;

  List<Card>? _cardsFor(int viewer) => involves(viewer) ? cards : null;

  List<Object?> _json(String type) => [
        type,
        from,
        to,
        count,
        cards == null ? null : _ids(cards!),
      ];
}

/// Die höchsten Karten für König oder Prinz.
class KroneTribute extends KroneGift {
  const KroneTribute(super.from, super.to, super.count, super.cards);

  @override
  KroneTribute seenBy(int viewer, int players) => KroneTribute(
        (from - viewer) % players,
        (to - viewer) % players,
        count,
        _cardsFor(viewer),
      );

  @override
  List<Object?> toJson() => _json('tribute');
}

/// Alle Karten einer Höhe zurück an den, der Tribut gezahlt hat.
class KroneAlms extends KroneGift {
  const KroneAlms(super.from, super.to, super.count, super.cards);

  @override
  KroneAlms seenBy(int viewer, int players) => KroneAlms(
        (from - viewer) % players,
        (to - viewer) % players,
        count,
        _cardsFor(viewer),
      );

  @override
  List<Object?> toJson() => _json('alms');
}

/// Es wurde gewürfelt, wer anspielt. Bei Gleichstand folgt ein weiterer Wurf
/// der Besten.
class KroneRolled extends KroneEvent {
  const KroneRolled(this.rolls);

  /// Spieler und ihre Augenzahl.
  final Map<int, int> rolls;

  /// Wer am höchsten gewürfelt hat, bei Gleichstand mehrere.
  List<int> get best {
    final top = rolls.values.reduce((a, b) => a > b ? a : b);
    return [
      for (final MapEntry(key: p, value: roll) in rolls.entries)
        if (roll == top) p,
    ];
  }

  @override
  KroneRolled seenBy(int viewer, int players) => KroneRolled({
        for (final MapEntry(key: p, value: roll) in rolls.entries)
          (p - viewer) % players: roll,
      });

  @override
  List<Object?> toJson() => [
        'roll',
        [
          for (final MapEntry(key: p, value: roll) in rolls.entries) [p, roll],
        ],
      ];
}

/// Die Startkarte wurde abgelegt.
class KroneStartCard extends KroneEvent {
  const KroneStartCard(this.player, this.card);
  final int player;
  final Card card;

  @override
  KroneStartCard seenBy(int viewer, int players) =>
      KroneStartCard((player - viewer) % players, card);

  @override
  List<Object?> toJson() => ['start', player, card.id];
}

/// Eine oder mehrere Karten gleicher Höhe wurden gelegt.
class KronePlayed extends KroneEvent {
  const KronePlayed(this.player, this.cards);
  final int player;
  final List<Card> cards;

  Rank get rank => cards.first.rank;
  int get size => cards.length;

  @override
  KronePlayed seenBy(int viewer, int players) =>
      KronePlayed((player - viewer) % players, cards);

  @override
  List<Object?> toJson() => ['play', player, _ids(cards)];
}

class KronePassed extends KroneEvent {
  const KronePassed(this.player, {this.automatic = false});
  final int player;

  /// Es gab keine Karten zum Stechen.
  final bool automatic;

  @override
  KronePassed seenBy(int viewer, int players) =>
      KronePassed((player - viewer) % players, automatic: automatic);

  @override
  List<Object?> toJson() => ['pass', player, automatic];
}

class KroneTrickWon extends KroneEvent {
  const KroneTrickWon(this.player);
  final int player;

  @override
  KroneTrickWon seenBy(int viewer, int players) =>
      KroneTrickWon((player - viewer) % players);

  @override
  List<Object?> toJson() => ['trick', player];
}

class KroneFinished extends KroneEvent {
  const KroneFinished(this.player, this.place);
  final int player;

  /// 0 = erster Platz.
  final int place;

  @override
  KroneFinished seenBy(int viewer, int players) =>
      KroneFinished((player - viewer) % players, place);

  @override
  List<Object?> toJson() => ['done', player, place];
}

List<int> _ids(List<Card> cards) => [for (final c in cards) c.id];

/// Was nach [events] zu stechen ist; `null`, wenn neu angespielt wird.
KronePlayed? kroneToBeat(List<KroneEvent> events) {
  for (final e in events.reversed) {
    if (e is KroneTrickWon) return null;
    if (e is KronePlayed) return e;
  }
  return null;
}
