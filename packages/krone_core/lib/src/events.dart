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
        final int? mimicked,
        final bool unbeatable,
      ] =>
        KronePlayed(
          p,
          cards(ids)!,
          rank: Rank.values[rank],
          size: size,
          copied: copied == null ? null : kroneDeck[copied],
          mimicked: mimicked == null ? null : kroneDeck[mimicked],
          unbeatable: unbeatable,
        ),
      ['height', final int p, final int rank] =>
        KroneHeight(p, Rank.values[rank]),
      ['pass', final int p, final bool automatic] =>
        KronePassed(p, automatic: automatic),
      ['locked', final int p, final bool resting] =>
        KroneSatOut(p, resting: resting),
      ['idle'] => const KroneIdle(),
      ['declined', final int p] => KroneDeclined(p),
      ['skip', final int p, final List<Object?> skipped] =>
        KroneSkipped(p, skipped.cast<int>()),
      [
        'jail',
        final int p,
        final int target,
        final int roll,
        final String ability,
        final int rounds,
      ] =>
        KroneJailed(
          p,
          target,
          roll,
          ability: KroneAbility.values.byName(ability),
          rounds: rounds,
        ),
      ['ban', final int p, final int id, final int roll, final int rounds] =>
        KroneBanned(p, kroneDeck[id], roll, rounds: rounds),
      ['ward', final int p, final bool attack, final int roll, final int n] =>
        KroneWard(p, roll, attack: attack, rounds: n),
      ['throw', final int p, final String ability, final List<Object?> dice] =>
        KroneThrown(p, KroneAbility.values.byName(ability), dice.cast<int>()),
      [
        'shift',
        final int p,
        final int target,
        final int amount,
        final int rounds,
      ] =>
        KroneShifted(p, target, amount, rounds),
      ['shield', final int p, final String against, final int roll] =>
        KroneShielded(p, KroneAbility.values.byName(against), roll),
      ['blocked', final int p, final String against] =>
        KroneBlocked(p, KroneAbility.values.byName(against)),
      ['laid', final int p, final int id] => KroneLaid(p, kroneDeck[id]),
      ['gone', final int p, final int id, final String? doubled] => KroneGone(
          p,
          kroneDeck[id],
          doubled: doubled == null ? null : KroneAbility.values.byName(doubled),
        ),
      ['move', final int p, final int id] => KroneMoved(p, kroneDeck[id]),
      ['strip', final int p, final List<Object?> ids] =>
        KroneStripped(p, cards(ids)!),
      ['discard', final int p, final String ability, final List<Object?> ids] =>
        KroneDiscarded(p, KroneAbility.values.byName(ability), cards(ids)!),
      [
        'hand',
        final int from,
        final int to,
        final int count,
        final c,
        final String ability,
      ] =>
        KroneHanded(
          from,
          to,
          count,
          cards(c),
          KroneAbility.values.byName(ability),
        ),
      [
        'claim',
        final int p,
        final int target,
        final int id,
        final bool hit,
        final String ability,
      ] =>
        KroneClaimed(
          p,
          target,
          kroneDeck[id],
          hit: hit,
          ability: KroneAbility.values.byName(ability),
        ),
      [
        'cast',
        final int p,
        final String ability,
        final int roll,
        final int rounds,
        final int? target,
        final int? id,
        final int? value,
      ] =>
        KroneCast(
          p,
          KroneAbility.values.byName(ability),
          roll,
          rounds: rounds,
          target: target,
          card: id == null ? null : kroneDeck[id],
          value: value,
        ),
      ['gifts', final int p, final List<Object?> rolls] => KroneGiftsRolled(p, {
          for (final r in rolls) (r! as List)[0] as int: (r as List)[1] as int,
        }),
      [
        'feat',
        final int p,
        final String ability,
        final int? target,
        final List<Object?> ids,
        final String? other,
      ] =>
        KroneFeat(
          p,
          KroneAbility.values.byName(ability),
          target: target,
          cards: cards(ids)!,
          other: other == null ? null : KroneAbility.values.byName(other),
        ),
      ['announced', final int p, final String ability, final int? target] =>
        KroneAnnounced(p, KroneAbility.values.byName(ability), target),
      ['item', final int p, final int id, final int left] =>
        KroneItemUsed(p, kroneDeck[id], left),
      ['seats', final int p, final List<Object?> seating, final String by] =>
        KroneReseated(
          p,
          seating.cast<int>(),
          ability: KroneAbility.values.byName(by),
        ),
      ['contest', final List<Object?> rolls] => KroneContest({
          for (final r in rolls) (r! as List)[0] as int: (r as List)[1] as int,
        }),
      ['puppet', final int p, final int target, final c, final int tricks] =>
        KronePuppet(p, target, cards(c), tricks: tricks),
      ['retreat', final int p, final int id] => KroneRetreat(p, kroneDeck[id]),
      ['risen', final int id] => KroneRisen(kroneDeck[id]),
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
    this.mimicked,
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

  /// Die Fähigkeit dieser Karte nutzt der Doppelgänger.
  final Card? mimicked;

  /// Die Wächterin ist dabei.
  final bool unbeatable;

  /// Dieselben Karten, wenn sie als [rank] zählen.
  KronePlayed at(Rank rank) => KronePlayed(
        player,
        cards,
        rank: rank,
        size: size,
        copied: copied,
        mimicked: mimicked,
        unbeatable: unbeatable,
      );

  @override
  KronePlayed seenBy(int viewer, int players) => KronePlayed(
        (player - viewer) % players,
        cards,
        rank: rank,
        size: size,
        copied: copied,
        mimicked: mimicked,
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
        mimicked?.id,
        unbeatable,
      ];
}

/// Das Irrlicht liegt jetzt als [rank] da.
class KroneHeight extends KroneEvent {
  const KroneHeight(this.player, this.rank);
  final int player;
  final Rank rank;

  @override
  KroneHeight seenBy(int viewer, int players) =>
      KroneHeight((player - viewer) % players, rank);

  @override
  List<Object?> toJson() => ['height', player, rank.index];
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

/// Der Spieler setzt in diesem Stich aus.
class KroneSatOut extends KroneEvent {
  const KroneSatOut(this.player, {this.resting = false});
  final int player;

  /// Freiwillig wegen Klabautermann oder Vampirin, sonst gesperrt.
  final bool resting;

  @override
  KroneSatOut seenBy(int viewer, int players) =>
      KroneSatOut((player - viewer) % players, resting: resting);

  @override
  List<Object?> toJson() => ['locked', player, resting];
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

/// [target] ist [rounds] Runden gesperrt, durch [ability] von [player].
class KroneJailed extends KroneEvent {
  const KroneJailed(
    this.player,
    this.target,
    this.roll, {
    this.ability = KroneAbility.jailer,
    int? rounds,
  }) : rounds = rounds ?? roll;

  final int player;
  final int target;

  /// Augenzahl des Würfels; 0, wenn keiner nötig war.
  final int roll;
  final KroneAbility ability;
  final int rounds;

  @override
  KroneJailed seenBy(int viewer, int players) => KroneJailed(
        (player - viewer) % players,
        (target - viewer) % players,
        roll,
        ability: ability,
        rounds: rounds,
      );

  @override
  List<Object?> toJson() =>
      ['jail', player, target, roll, ability.name, rounds];
}

/// Richter: [card] darf [rounds] Runden lang niemand legen, siehe
/// [kroneSameCard].
class KroneBanned extends KroneEvent {
  const KroneBanned(this.player, this.card, this.roll, {int? rounds})
      : rounds = rounds ?? roll;
  final int player;
  final Card card;

  /// Augenzahl des Achter-Würfels.
  final int roll;
  final int rounds;

  @override
  KroneBanned seenBy(int viewer, int players) =>
      KroneBanned((player - viewer) % players, card, roll, rounds: rounds);

  @override
  List<Object?> toJson() => ['ban', player, card.id, roll, rounds];
}

/// Bannkreis: [rounds] Runden lang nutzen die anderen keine Fähigkeiten
/// ([attack]), oder negative treffen [player] nicht.
class KroneWard extends KroneEvent {
  const KroneWard(this.player, this.roll, {required this.attack, int? rounds})
      : rounds = rounds ?? roll;
  final int player;

  /// Augenzahl des Vierer-Würfels.
  final int roll;
  final bool attack;
  final int rounds;

  @override
  KroneWard seenBy(int viewer, int players) => KroneWard(
        (player - viewer) % players,
        roll,
        attack: attack,
        rounds: rounds,
      );

  @override
  List<Object?> toJson() => ['ward', player, attack, roll, rounds];
}

/// Zwei Vierer-Würfel für [ability]. Was sie bedeuten, sucht [player] aus.
class KroneThrown extends KroneEvent {
  const KroneThrown(this.player, this.ability, this.dice);
  final int player;
  final KroneAbility ability;
  final List<int> dice;

  @override
  KroneThrown seenBy(int viewer, int players) =>
      KroneThrown((player - viewer) % players, ability, dice);

  @override
  List<Object?> toJson() => ['throw', player, ability.name, dice];
}

/// Die Karten von [target] sind [rounds] Runden lang um [amount] höher, unter 0
/// niedriger.
class KroneShifted extends KroneEvent {
  const KroneShifted(this.player, this.target, this.amount, this.rounds);
  final int player;
  final int target;
  final int amount;
  final int rounds;

  @override
  KroneShifted seenBy(int viewer, int players) => KroneShifted(
        (player - viewer) % players,
        (target - viewer) % players,
        amount,
        rounds,
      );

  @override
  List<Object?> toJson() => ['shift', player, target, amount, rounds];
}

/// Die Galionsfigur wehrt [against] ab und schützt danach [rounds] Runden.
class KroneShielded extends KroneEvent {
  const KroneShielded(this.player, this.against, this.roll);
  final int player;
  final KroneAbility against;

  /// Augenzahl des Vierer-Würfels.
  final int roll;

  int get rounds => kroneOneAsFive(roll);

  @override
  KroneShielded seenBy(int viewer, int players) =>
      KroneShielded((player - viewer) % players, against, roll);

  @override
  List<Object?> toJson() => ['shield', player, against.name, roll];
}

/// [against] trifft [player] nicht, weil er gerade geschützt ist.
class KroneBlocked extends KroneEvent {
  const KroneBlocked(this.player, this.against);
  final int player;
  final KroneAbility against;

  @override
  KroneBlocked seenBy(int viewer, int players) =>
      KroneBlocked((player - viewer) % players, against);

  @override
  List<Object?> toJson() => ['blocked', player, against.name];
}

/// [card] liegt jetzt offen vor [player].
class KroneLaid extends KroneEvent {
  const KroneLaid(this.player, this.card);
  final int player;
  final Card card;

  @override
  KroneLaid seenBy(int viewer, int players) =>
      KroneLaid((player - viewer) % players, card);

  @override
  List<Object?> toJson() => ['laid', player, card.id];
}

/// [card] vor [player] ist aufgebraucht.
class KroneGone extends KroneEvent {
  const KroneGone(this.player, this.card, {this.doubled});
  final int player;
  final Card card;

  /// Was [card] als Schwarzmagierin gerade verdoppelt.
  final KroneAbility? doubled;

  @override
  KroneGone seenBy(int viewer, int players) =>
      KroneGone((player - viewer) % players, card, doubled: doubled);

  @override
  List<Object?> toJson() => ['gone', player, card.id, doubled?.name];
}

/// Der Ort [card] ist jetzt der aktive von [player].
class KroneMoved extends KroneEvent {
  const KroneMoved(this.player, this.card);
  final int player;
  final Card card;

  @override
  KroneMoved seenBy(int viewer, int players) =>
      KroneMoved((player - viewer) % players, card);

  @override
  List<Object?> toJson() => ['move', player, card.id];
}

/// Wellenbrecher: [cards] haben keine Fähigkeit mehr.
class KroneStripped extends KroneEvent {
  const KroneStripped(this.player, this.cards);
  final int player;
  final List<Card> cards;

  @override
  KroneStripped seenBy(int viewer, int players) =>
      KroneStripped((player - viewer) % players, cards);

  @override
  List<Object?> toJson() => ['strip', player, _ids(cards)];
}

/// [player] legt wegen [ability] Handkarten offen ab.
class KroneDiscarded extends KroneEvent {
  const KroneDiscarded(this.player, this.ability, this.cards);
  final int player;
  final KroneAbility ability;
  final List<Card> cards;

  @override
  KroneDiscarded seenBy(int viewer, int players) =>
      KroneDiscarded((player - viewer) % players, ability, cards);

  @override
  List<Object?> toJson() => ['discard', player, ability.name, _ids(cards)];
}

/// Wegen [ability] wechseln Karten den Besitzer.
class KroneHanded extends KroneGift {
  const KroneHanded(
    super.from,
    super.to,
    super.count,
    super.cards,
    this.ability,
  );

  final KroneAbility ability;

  @override
  KroneHanded seenBy(int viewer, int players) => KroneHanded(
        (from - viewer) % players,
        (to - viewer) % players,
        count,
        _cardsFor(viewer),
        ability,
      );

  @override
  List<Object?> toJson() => [..._json('hand'), ability.name];
}

/// [player] nennt wegen [ability] genau eine Karte: Als Totenbeschwörer fordert
/// er sie von [target], nach der Doppelklinge muss [target] sie ablegen.
class KroneClaimed extends KroneEvent {
  const KroneClaimed(
    this.player,
    this.target,
    this.card, {
    required this.hit,
    this.ability = KroneAbility.necromancer,
  });
  final int player;
  final int target;
  final Card card;
  final KroneAbility ability;

  /// Er hatte sie.
  final bool hit;

  @override
  KroneClaimed seenBy(int viewer, int players) => KroneClaimed(
        (player - viewer) % players,
        (target - viewer) % players,
        card,
        hit: hit,
        ability: ability,
      );

  @override
  List<Object?> toJson() =>
      ['claim', player, target, card.id, hit, ability.name];
}

/// [player] hat für [ability] einen Würfel geworfen. Bei den meisten zeigt er,
/// wie viele Runden sie wirkt.
class KroneCast extends KroneEvent {
  const KroneCast(
    this.player,
    this.ability,
    this.roll, {
    this.rounds = 0,
    this.target,
    this.card,
    this.value,
  });

  final int player;
  final KroneAbility ability;
  final int roll;

  /// So viele Runden wirkt sie; 0, wenn der Würfel etwas anderes sagt.
  final int rounds;

  /// Wen Zauberfessel oder Verlies treffen.
  final int? target;

  /// Die Karte, um die es bei Zauberfessel, Goldzepter und Intrigant geht.
  final Card? card;

  /// Beim Falschmünzer die Nummer der Farbe, beim Bannsiegel die der Höhe. Beim
  /// Wirtshaus 1 für höher, 2 für eine Karte mehr, 3 für beides.
  final int? value;

  @override
  KroneCast seenBy(int viewer, int players) => KroneCast(
        (player - viewer) % players,
        ability,
        roll,
        rounds: rounds,
        target: target == null ? null : (target! - viewer) % players,
        card: card,
        value: value,
      );

  @override
  List<Object?> toJson() =>
      ['cast', player, ability.name, roll, rounds, target, card?.id, value];
}

/// Füllhorn von [player]: So viele Karten schenken ihm die Mitspieler.
class KroneGiftsRolled extends KroneEvent {
  const KroneGiftsRolled(this.player, this.rolls);
  final int player;

  /// Mitspieler und ihre Augenzahl.
  final Map<int, int> rolls;

  @override
  KroneGiftsRolled seenBy(int viewer, int players) => KroneGiftsRolled(
        (player - viewer) % players,
        {
          for (final MapEntry(key: p, value: roll) in rolls.entries)
            (p - viewer) % players: roll,
        },
      );

  @override
  List<Object?> toJson() => [
        'gifts',
        player,
        [
          for (final MapEntry(key: p, value: roll) in rolls.entries) [p, roll],
        ],
      ];
}

/// [player] bewirkt mit [ability] etwas, das ohne Würfel feststeht.
class KroneFeat extends KroneEvent {
  const KroneFeat(
    this.player,
    this.ability, {
    this.target,
    this.cards = const [],
    this.other,
  });

  final int player;
  final KroneAbility ability;

  /// Wen der Drahtzieher lenkt, wessen Fähigkeit der Runenschild verhindert
  /// oder wessen Ort der Baumeister abreißt. Ohne ihn baut er den eigenen aus.
  final int? target;

  /// Die beiden Karten, die beim Hütchenspieler die Fähigkeit tauschen, oder
  /// die, der sie das Kloster nimmt.
  final List<Card> cards;

  /// Die gelenkte oder verhinderte Fähigkeit, die der Gelehrte gerade lernt,
  /// oder der Ort, um den es beim Baumeister geht.
  final KroneAbility? other;

  @override
  KroneFeat seenBy(int viewer, int players) => KroneFeat(
        (player - viewer) % players,
        ability,
        target: target == null ? null : (target! - viewer) % players,
        cards: cards,
        other: other,
      );

  @override
  List<Object?> toJson() =>
      ['feat', player, ability.name, target, _ids(cards), other?.name];
}

/// [player] nutzt [ability], vielleicht gegen [target]. Das kommt nur, solange
/// jemand den Runenschild hat, und lässt ihm Zeit zu reagieren.
class KroneAnnounced extends KroneEvent {
  const KroneAnnounced(this.player, this.ability, [this.target]);
  final int player;
  final KroneAbility ability;
  final int? target;

  @override
  KroneAnnounced seenBy(int viewer, int players) => KroneAnnounced(
        (player - viewer) % players,
        ability,
        target == null ? null : (target! - viewer) % players,
      );

  @override
  List<Object?> toJson() => ['announced', player, ability.name, target];
}

/// [player] nutzt [card], die vor ihm liegt. Bleibt nichts [left], ist sie fort.
class KroneItemUsed extends KroneEvent {
  const KroneItemUsed(this.player, this.card, this.left);
  final int player;
  final Card card;

  /// So oft geht es noch.
  final int left;

  @override
  KroneItemUsed seenBy(int viewer, int players) =>
      KroneItemUsed((player - viewer) % players, card, left);

  @override
  List<Object?> toJson() => ['item', player, card.id, left];
}

/// Reihum ist jetzt in der Reihenfolge [seating] jeder dran, durch den Mahlstrom
/// für den Rest der Runde, durch den Geheimrat nur in diesem Stich.
class KroneReseated extends KroneEvent {
  const KroneReseated(
    this.player,
    this.seating, {
    this.ability = KroneAbility.maelstrom,
  });
  final int player;
  final List<int> seating;
  final KroneAbility ability;

  @override
  KroneReseated seenBy(int viewer, int players) => KroneReseated(
        (player - viewer) % players,
        [for (final p in seating) (p - viewer) % players],
        ability: ability,
      );

  @override
  List<Object?> toJson() => ['seats', player, seating, ability.name];
}

/// So würfeln alle, die ihn noch nicht gespielt haben, um den Namenlosen.
class KroneContest extends KroneEvent {
  const KroneContest(this.rolls);

  /// Spieler und ihre Augenzahl.
  final Map<int, int> rolls;

  @override
  KroneContest seenBy(int viewer, int players) => KroneContest({
        for (final MapEntry(key: p, value: roll) in rolls.entries)
          (p - viewer) % players: roll,
      });

  @override
  List<Object?> toJson() => [
        'contest',
        [
          for (final MapEntry(key: p, value: roll) in rolls.entries) [p, roll],
        ],
      ];
}

/// Sirene: Bis zum nächsten Stich spielt [player] auch für [target].
class KronePuppet extends KroneEvent {
  const KronePuppet(this.player, this.target, this.cards, {this.tricks = 1});
  final int player;
  final int target;

  /// So viele Stiche lang.
  final int tricks;

  /// Die Hand von [target], die sich [player] ansehen darf; `null` für alle
  /// anderen.
  final List<Card>? cards;

  @override
  KronePuppet seenBy(int viewer, int players) => KronePuppet(
        (player - viewer) % players,
        (target - viewer) % players,
        viewer == player ? cards : null,
        tricks: tricks,
      );

  @override
  List<Object?> toJson() => [
        'puppet',
        player,
        target,
        cards == null ? null : _ids(cards!),
        tricks,
      ];
}

/// [player] zeigt die Vampirin [card] und setzt zwei Stiche aus.
class KroneRetreat extends KroneEvent {
  const KroneRetreat(this.player, this.card);
  final int player;
  final Card card;

  @override
  KroneRetreat seenBy(int viewer, int players) =>
      KroneRetreat((player - viewer) % players, card);

  @override
  List<Object?> toJson() => ['retreat', player, card.id];
}

/// Die Vampirin [card] ist jetzt ein Joker.
class KroneRisen extends KroneEvent {
  const KroneRisen(this.card);
  final Card card;

  @override
  KroneRisen seenBy(int viewer, int players) => this;

  @override
  List<Object?> toJson() => ['risen', card.id];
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

/// Karten kommen durch [ability] aus diesem oder einem früheren Stich auf die
/// Hand von [player].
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
  Rank? height;
  for (final e in events.reversed) {
    if (e is KroneTrickWon) return null;
    if (e is KroneHeight) height ??= e.rank;
    if (e is KronePlayed) return height == null ? e : e.at(height);
  }
  return null;
}

/// Die Dauer, für die ein Vierer-Würfel [roll] zeigt, wo eine 1 als 5 zählt.
int kroneOneAsFive(int roll) => roll == 1 ? 5 : roll;
