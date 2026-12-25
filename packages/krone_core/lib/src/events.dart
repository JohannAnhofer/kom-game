import 'package:card_core/card_core.dart';

import 'abilities.dart';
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
      [
        'play',
        final int p,
        final List<Object?> ids,
        final int rank,
        final int size,
        final int? copied,
        final bool unbeatable,
      ] =>
        KronePlayed(
          p,
          cards(ids)!,
          rank: Rank.values[rank],
          size: size,
          copied: copied == null ? null : kroneDeck[copied],
          unbeatable: unbeatable,
        ),
      ['pass', final int p, final bool automatic] =>
        KronePassed(p, automatic: automatic),
      ['locked', final int p] => KroneSatOut(p),
      ['idle'] => const KroneIdle(),
      ['declined', final int p] => KroneDeclined(p),
      ['skip', final int p, final List<Object?> skipped] =>
        KroneSkipped(p, skipped.cast<int>()),
      ['jail', final int p, final int target, final int roll] =>
        KroneJailed(p, target, roll),
      ['ban', final int p, final int id, final int roll] =>
        KroneBanned(p, kroneDeck[id], roll),
      ['dragon', final int p] => KroneShattered(p),
      ['taken', final int p, final String ability, final List<Object?> ids] =>
        KroneTaken(p, KroneAbility.values.byName(ability), cards(ids)!),
      [
        'demand',
        final int from,
        final int to,
        final int count,
        final c,
        final int id,
      ] =>
        KroneDemanded(from, to, count, cards(c), kroneDeck[id]),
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

/// Der Zöllner [collector] geht an [from], dafür bekommt [to] die höchste
/// Karte.
class KroneDemanded extends KroneGift {
  const KroneDemanded(
    super.from,
    super.to,
    super.count,
    super.cards,
    this.collector,
  );

  final Card collector;

  @override
  KroneDemanded seenBy(int viewer, int players) => KroneDemanded(
        (from - viewer) % players,
        (to - viewer) % players,
        count,
        _cardsFor(viewer),
        collector,
      );

  @override
  List<Object?> toJson() => [..._json('demand'), collector.id];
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

/// Eine oder mehrere Karten wurden gelegt. Mit Fähigkeiten zählen sie
/// vielleicht als etwas anderes, als auf ihnen steht.
class KronePlayed extends KroneEvent {
  KronePlayed(
    this.player,
    this.cards, {
    Rank? rank,
    int? size,
    this.copied,
    this.unbeatable = false,
  })  : rank = rank ?? cards.first.rank,
        size = size ?? cards.length;

  final int player;
  final List<Card> cards;

  /// Als diese Höhe und so viele Karten zählen sie.
  final Rank rank;
  final int size;

  /// Als diese Karte liegt der Gestaltwandler da.
  final Card? copied;

  /// Die Wächterin ist dabei.
  final bool unbeatable;

  @override
  KronePlayed seenBy(int viewer, int players) => KronePlayed(
        (player - viewer) % players,
        cards,
        rank: rank,
        size: size,
        copied: copied,
        unbeatable: unbeatable,
      );

  @override
  List<Object?> toJson() => [
        'play',
        player,
        _ids(cards),
        rank.index,
        size,
        copied?.id,
        unbeatable,
      ];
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

/// Der Spieler ist gesperrt und setzt in diesem Stich aus.
class KroneSatOut extends KroneEvent {
  const KroneSatOut(this.player);
  final int player;

  @override
  KroneSatOut seenBy(int viewer, int players) =>
      KroneSatOut((player - viewer) % players);

  @override
  List<Object?> toJson() => ['locked', player];
}

/// Niemand kann anspielen: Eine Runde vergeht ohne Stich.
class KroneIdle extends KroneEvent {
  const KroneIdle();

  @override
  KroneIdle seenBy(int viewer, int players) => this;

  @override
  List<Object?> toJson() => ['idle'];
}

/// Der Spieler nutzt eine Fähigkeit nicht. Welche, bleibt offen.
class KroneDeclined extends KroneEvent {
  const KroneDeclined(this.player);
  final int player;

  @override
  KroneDeclined seenBy(int viewer, int players) =>
      KroneDeclined((player - viewer) % players);

  @override
  List<Object?> toJson() => ['declined', player];
}

/// Jägerin: [skipped] sind in diesem Stich nicht mehr dran und in der Runde
/// darauf gesperrt.
class KroneSkipped extends KroneEvent {
  const KroneSkipped(this.player, this.skipped);
  final int player;
  final List<int> skipped;

  @override
  KroneSkipped seenBy(int viewer, int players) => KroneSkipped(
        (player - viewer) % players,
        [for (final p in skipped) (p - viewer) % players],
      );

  @override
  List<Object?> toJson() => ['skip', player, skipped];
}

/// Kerkermeister: [target] ist [roll] Runden gesperrt.
class KroneJailed extends KroneEvent {
  const KroneJailed(this.player, this.target, this.roll);
  final int player;
  final int target;

  /// Augenzahl des Sechser-Würfels.
  final int roll;

  @override
  KroneJailed seenBy(int viewer, int players) => KroneJailed(
        (player - viewer) % players,
        (target - viewer) % players,
        roll,
      );

  @override
  List<Object?> toJson() => ['jail', player, target, roll];
}

/// Richter: [card] darf [roll] Runden lang niemand legen, siehe
/// [kroneSameCard].
class KroneBanned extends KroneEvent {
  const KroneBanned(this.player, this.card, this.roll);
  final int player;
  final Card card;

  /// Augenzahl des Achter-Würfels.
  final int roll;

  @override
  KroneBanned seenBy(int viewer, int players) =>
      KroneBanned((player - viewer) % players, card, roll);

  @override
  List<Object?> toJson() => ['ban', player, card.id, roll];
}

/// Drache: Was die anderen in diesem Stich bewirkt haben, ist vorbei.
class KroneShattered extends KroneEvent {
  const KroneShattered(this.player);
  final int player;

  @override
  KroneShattered seenBy(int viewer, int players) =>
      KroneShattered((player - viewer) % players);

  @override
  List<Object?> toJson() => ['dragon', player];
}

/// Karten kommen durch [ability] aus dem Stich zurück auf die Hand.
class KroneTaken extends KroneEvent {
  const KroneTaken(this.player, this.ability, this.cards);
  final int player;
  final KroneAbility ability;
  final List<Card> cards;

  @override
  KroneTaken seenBy(int viewer, int players) =>
      KroneTaken((player - viewer) % players, ability, cards);

  @override
  List<Object?> toJson() => ['taken', player, ability.name, _ids(cards)];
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
