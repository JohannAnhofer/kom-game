import 'dart:math';

import 'package:card_core/card_core.dart';

import 'abilities.dart';
import 'events.dart';
import 'moves.dart';
import 'rules.dart';

/// Was ein Spieler gerade legen darf.
class KroneSituation {
  KroneSituation({
    this.toBeat,
    this.spent = const {},
    this.bans = const [],
    this.copyable = const [],
    this.lastUsed = const [],
    this.risen = const {},
    this.shift = 0,
    this.dragonOnly = false,
    this.silenced = false,
    this.mustBeat = false,
  });

  /// Der Stand aus [toJson]. Was auf dem Tisch liegt und lag, steht schon in
  /// den [events] der Runde.
  factory KroneSituation.fromJson(
    Map<String, Object?> json,
    List<KroneEvent> events,
  ) {
    List<Card> cards(String key) =>
        [for (final id in json[key]! as List) kroneDeck[id as int]];
    return KroneSituation(
      toBeat: kroneToBeat(events),
      spent: cards('spent').toSet(),
      bans: cards('bans'),
      copyable: kroneCopyable(events),
      lastUsed: cards('lastUsed'),
      risen: cards('risen').toSet(),
      shift: json['shift']! as int,
      dragonOnly: json['dragonOnly']! as bool,
      silenced: json['silenced']! as bool,
      mustBeat: json['mustBeat']! as bool,
    );
  }

  /// Die zu stechenden Karten; `null`, wenn neu angespielt wird.
  final KronePlayed? toBeat;

  /// Karten, deren Fähigkeit verbraucht ist.
  final Set<Card> spent;

  /// Karten, die der Spieler nicht legen darf, siehe [kroneSameCard] und
  /// [kroneStuck].
  final List<Card> bans;

  /// Was der Gestaltwandler sein kann, siehe [kroneCopyable].
  final List<Card> copyable;

  /// Karten, deren Fähigkeit der Doppelgänger hat.
  final List<Card> lastUsed;

  /// Karten, die inzwischen Joker sind.
  final Set<Card> risen;

  /// Um so viel sind alle Karten höher, unter 0 niedriger.
  final int shift;

  /// Der Spieler ist gesperrt oder übersprungen: Nur der Drache hilft.
  final bool dragonOnly;

  /// Der Spieler kann keine Fähigkeiten nutzen, negative wirken trotzdem.
  final bool silenced;

  /// Wer stechen kann, darf nicht passen.
  final bool mustBeat;

  Map<String, Object?> toJson() {
    List<int> ids(Iterable<Card> cards) => [for (final c in cards) c.id];
    return {
      'spent': ids(spent),
      'bans': ids(bans),
      'lastUsed': ids(lastUsed),
      'risen': ids(risen),
      'shift': shift,
      'dragonOnly': dragonOnly,
      'silenced': silenced,
      'mustBeat': mustBeat,
    };
  }

  /// Die Fähigkeit, die [card] jetzt noch hat.
  KroneAbility? abilityOf(Card card) {
    if (spent.contains(card)) return null;
    final ability = kroneAbilityOf(card);
    return silenced && !(ability?.isPurelyNegative ?? false) ? null : ability;
  }

  /// Die Höhe, die [card] in dieser Runde von sich aus hat.
  Rank rankOf(Card card) => risen.contains(card) ? Rank.joker : card.rank;

  bool isBanned(Card card) => bans.any((b) => kroneSameCard(b, card));

  /// [card] schadet nur dem, der sie hat oder legt.
  bool isBurden(Card card) => abilityOf(card)?.isPurelyNegative ?? false;

  /// Karten, die sich zu anderen Höhen legen lassen.
  bool isFlexible(Card card) => switch (abilityOf(card)) {
        KroneAbility.juggler => true,
        KroneAbility.shifter => copyable.isNotEmpty,
        KroneAbility.doppelganger => _mimicable.any(
            (c) => const {KroneAbility.juggler, KroneAbility.necromancer}
                .contains(kroneAbilityOf(c)),
          ),
        KroneAbility.necromancer => true,
        _ => risen.contains(card),
      };

  /// Was der Doppelgänger beim Ausspielen übernehmen kann.
  late final List<Card> _mimicable = [
    for (final c in lastUsed)
      if (_canMimic(kroneAbilityOf(c)!)) c,
  ];

  static bool _canMimic(KroneAbility ability) => switch (ability.use) {
        KroneUse.acts => true,
        KroneUse.counts => const {
            KroneAbility.juggler,
            KroneAbility.giant,
            KroneAbility.necromancer,
          }.contains(ability),
        _ => false,
      };

  /// Alles, was genau die Karten [cards] jetzt bedeuten dürfen. Leer, wenn sie
  /// nicht gelegt werden dürfen.
  List<KronePlay> readings(List<Card> cards) {
    if (cards.isEmpty ||
        cards.toSet().length != cards.length ||
        cards.any(isBanned)) {
      return const [];
    }
    Card? withAbility(KroneAbility ability) =>
        cards.where((c) => abilityOf(c) == ability).firstOrNull;
    final shifter = withAbility(KroneAbility.shifter);
    final mimic = withAbility(KroneAbility.doppelganger);
    final result = <Object, KronePlay>{};
    for (final copied in [null, if (shifter != null) ...copyable]) {
      for (final mimicked
          in mimic == null || _mimicable.isEmpty ? [null] : _mimicable) {
        _read(cards, shifter, copied, mimic, mimicked, result);
      }
    }
    return result.values.toList();
  }

  void _read(
    List<Card> cards,
    Card? shifter,
    Card? copied,
    Card? mimic,
    Card? mimicked,
    Map<Object, KronePlay> result,
  ) {
    final borrowed = switch (copied == null ? null : kroneAbilityOf(copied)) {
      // Vom Doppelgänger bleibt nur die Gestalt.
      KroneAbility.doppelganger => null,
      final ability => ability,
    };
    KroneAbility? abilityIn(Card c) {
      if (c == shifter) return borrowed;
      if (c == mimic) return mimicked == null ? null : kroneAbilityOf(mimicked);
      return abilityOf(c);
    }

    Iterable<Card> having(KroneAbility ability) =>
        cards.where((c) => abilityIn(c) == ability);
    bool isWild(Card c) => abilityIn(c) == KroneAbility.juggler;
    final hasDragon = having(KroneAbility.dragon).isNotEmpty;
    if (dragonOnly && !hasDragon) return;
    final beatsAll = hasDragon || having(KroneAbility.willOWisp).isNotEmpty;

    bool isOf(Card c, Rank rank) =>
        c == shifter && copied != null && copied.rank == rank ||
        // Mit geborgter Fähigkeit darf er Joker bleiben.
        rankOf(c) == rank &&
            (c != shifter || copied == null || borrowed != null) ||
        // Die Vampirin passt weiter zu den Damen.
        c.rank == rank && risen.contains(c);

    final ranks = {
      for (final c in cards) ...[rankOf(c), c.rank],
      if (copied != null) copied.rank,
    };
    final effects = (
      borrowed?.use == KroneUse.acts ? borrowed : null,
      mimicked == null ? null : kroneAbilityOf(mimicked),
    );

    /// Die Karten zählen als [from], um [up] erhöht, und mindestens als
    /// [sizes.first] Karten.
    void add(
      Rank from,
      int up,
      int least,
      int most,
      Iterable<Card> Function(int size) used,
    ) {
      final rank = _shifted(from, up + shift);
      if (!_isHigher(rank, beatsAll)) return;
      final beat = toBeat?.size;
      for (var size = least; size <= most; size++) {
        if (beat != null && size != beat) continue;
        result[(rank, size, effects)] ??= KronePlay(
          cards,
          rank: rank,
          size: size,
          copied: copied,
          mimicked: mimicked,
          used: used(size).toSet(),
        );
      }
    }

    for (final rank in ranks) {
      if (!cards.any((c) => isOf(c, rank)) ||
          !cards.every((c) => isOf(c, rank) || isWild(c))) {
        continue;
      }
      final guests = cards.where((c) => isWild(c) && !isOf(c, rank));
      final n = cards.length;
      if (rank == Rank.jack) {
        final goblins = having(KroneAbility.goblin).toList();
        final wolves = having(KroneAbility.sailor);
        final imps = having(KroneAbility.skeleton).toList();
        for (final double in [0, if (imps.isNotEmpty) 1]) {
          final pairs = (imps.length - double) ~/ 2;
          add(
            rank,
            wolves.length + pairs,
            n + double,
            n + double + goblins.length,
            (size) => [
              ...guests,
              ...wolves,
              ...imps.take(double + 2 * pairs),
              ...goblins.take(size - n - double),
            ],
          );
        }
        continue;
      }
      // Eine Vampirin macht die Damen neben ihr zu Jokern.
      final up = rank == Rank.queen && cards.any(risen.contains)
          ? Rank.joker.index - rank.index
          : 0;
      final giant = n == 1 && abilityIn(cards.single) == KroneAbility.giant;
      final beat = toBeat?.size ?? 1;
      if (giant && beat > 1) {
        add(rank, up, beat, beat, (_) => cards);
      } else {
        add(rank, up, n, n, (_) => guests);
      }
    }
    final knights = having(KroneAbility.necromancer);
    if (knights.isEmpty) return;
    for (final others in const [Rank.king, Rank.two]) {
      if (cards.every(
        (c) => knights.contains(c) || isOf(c, others) || isWild(c),
      )) {
        add(
          Rank.two,
          0,
          cards.length,
          cards.length,
          (_) => [
            ...knights,
            ...cards.where((c) => isWild(c) && !isOf(c, others)),
          ],
        );
      }
    }
  }

  static Rank _shifted(Rank rank, int by) =>
      Rank.values[(rank.index + by).clamp(0, Rank.joker.index)];

  /// Ob Karten der Höhe [rank] den Stich gewinnen können.
  bool _isHigher(Rank rank, bool beatsAll) {
    final beat = toBeat;
    if (beat == null) return true;
    return !beat.unbeatable && (beatsAll || rank > beat.rank);
  }

  /// Der erlaubte Zug, der dasselbe bedeutet wie [play]; sonst `null`.
  KronePlay? find(KronePlay play) =>
      readings(play.cards).where(play.means).firstOrNull;

  bool allows(KronePlay play) => find(play) != null;

  /// Eine Auswahl erlaubter Züge aus [hand]. Jede Karte, die sich überhaupt
  /// legen lässt, kommt in mindestens einem vor.
  List<KronePlay> plays(List<Card> hand) {
    final free = [
      for (final c in hand)
        if (!isBanned(c)) c,
    ]..sort(_byRank);
    final result = <String, KronePlay>{};
    bool add(Iterable<Card> cards) {
      final all = readings(cards.toSet().toList()..sort(_byRank));
      for (final play in all) {
        result['$play ${_ids(play.cards)}'] ??= play;
      }
      return all.isNotEmpty;
    }

    final most = toBeat?.size;
    final wild = free.where(isFlexible).toList();
    for (final rank in Rank.values) {
      final own = [
        for (final c in free)
          if (rankOf(c) == rank) c,
      ]..sort((a, b) => _worth(a).compareTo(_worth(b)));
      if (own.isEmpty && wild.isEmpty) continue;
      if (rank == Rank.jack) _addJacks(own, wild, add);
      final guests = wild.where((c) => rankOf(c) != rank).toList();
      // Karten, mit denen auch andere legbar werden.
      final leaders = [
        null,
        for (final c in own)
          if (_opens(c)) c,
      ];
      for (final must in [null, ...own, ...guests]) {
        for (final leader in leaders) {
          final base = {
            if (must != null) must,
            if (leader != null) leader,
            ...own
          };
          for (var n = 1; n <= (most ?? base.length); n++) {
            if (n <= base.length && add(base.take(n))) continue;
            // Es fehlen Karten: mit Gauklerin und Gestaltwandler auffüllen.
            for (final some in [
              for (final w in guests) [w],
              guests,
            ]) {
              if (n > 1) {
                add({
                  if (must != null) must,
                  ...some,
                  if (leader != null) leader,
                  ...own,
                }.take(n));
              }
              add({...base.take(n - 1), ...some}.take(n));
            }
          }
        }
      }
    }
    return result.values.toList();
  }

  /// Buben mit Fähigkeiten in allen Mischungen, die etwas bringen.
  void _addJacks(
    List<Card> own,
    List<Card> wild,
    bool Function(Iterable<Card>) add,
  ) {
    List<Card> of(KroneAbility? ability) =>
        own.where((c) => abilityOf(c) == ability).toList();
    final plain = of(null);
    final goblins = of(KroneAbility.goblin);
    final wolves = of(KroneAbility.sailor);
    final imps = of(KroneAbility.skeleton);
    if (goblins.length + wolves.length + imps.length == 0) return;
    final guests = [
      for (final c in wild)
        if (!own.contains(c)) c,
    ];
    final most = toBeat?.size ?? own.length;
    for (final guest in [null, ...guests]) {
      for (var g = 0; g <= goblins.length; g++) {
        for (var w = 0; w <= wolves.length; w++) {
          for (var i = 0; i <= imps.length; i++) {
            final figures = g + w + i + (guest == null ? 0 : 1);
            if (figures > most) break;
            for (var p = 0; p <= min(plain.length, most - figures); p++) {
              // Beim Ausspielen reichen alle übrigen Buben oder keiner.
              if (toBeat == null && p > 0 && p < plain.length) continue;
              // Jede Karte soll einmal vorkommen, darum reihum.
              for (var turn = 0; turn < own.length; turn++) {
                Iterable<Card> some(List<Card> cards, int n) sync* {
                  for (var k = 0; k < n; k++) {
                    yield cards[(turn + k) % cards.length];
                  }
                }

                if (turn > 0 &&
                    turn >=
                        [plain, goblins, wolves, imps]
                            .map((l) => l.length)
                            .reduce(max)) {
                  break;
                }
                add([
                  if (guest != null) guest,
                  ...some(goblins, g),
                  ...some(wolves, w),
                  ...some(imps, i),
                  ...some(plain, p),
                ]);
              }
            }
          }
        }
      }
    }
  }

  /// Mit [card] lassen sich auch andere Karten ihrer Höhe legen, die allein
  /// nicht stechen.
  bool _opens(Card card) =>
      risen.contains(card) ||
      const {
        KroneAbility.dragon,
        KroneAbility.willOWisp,
        KroneAbility.necromancer,
        KroneAbility.doppelganger,
        KroneAbility.shifter,
      }.contains(abilityOf(card));

  int _byRank(Card a, Card b) {
    final byRank = rankOf(a).index.compareTo(rankOf(b).index);
    return byRank != 0 ? byRank : a.compareTo(b);
  }

  /// Karten mit Fähigkeit zuletzt, außer nur der Drache hilft.
  int _worth(Card card) => switch (abilityOf(card)) {
        KroneAbility.dragon when dragonOnly || needsDragon => 0,
        null => 1,
        _ => 2,
      };

  /// Den Stich kann nur noch der Drache gewinnen.
  bool get needsDragon =>
      toBeat != null && !toBeat!.unbeatable && toBeat!.rank == Rank.joker;

  static String _ids(List<Card> cards) => cards.map((c) => c.id).join(',');
}

/// Karten, die ihr Besitzer noch nicht ausspielen darf: der Klabautermann bei
/// einer vollen [hand].
Iterable<Card> kroneStuck(List<Card> hand, Set<Card> spent) =>
    hand.length <= 3 || hand.every((c) => c.rank == Rank.king)
        ? const []
        : hand.where((c) => kroneLiesOpen(c) && !spent.contains(c));

/// Als was sich der Gestaltwandler nach [events] legen lässt: jede gespielte
/// Karte mit Fähigkeit und je Höhe ohne solche eine andere. Joker nie.
List<Card> kroneCopyable(Iterable<KroneEvent> events) {
  final gifted = <Card>{};
  final plain = <Rank, Card>{};
  for (final e in events.whereType<KronePlayed>()) {
    for (final c in e.cards) {
      if (c.isJoker) continue;
      if (kroneAbilityOf(c) != null) {
        gifted.add(c);
      } else {
        plain.putIfAbsent(c.rank, () => c);
      }
    }
  }
  final ranks = {for (final c in gifted) c.rank};
  return sortedCards([
    ...gifted,
    for (final c in plain.values)
      if (!ranks.contains(c.rank)) c,
  ]);
}
