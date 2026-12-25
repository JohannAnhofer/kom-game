import 'package:card_core/card_core.dart';

import 'abilities.dart';
import 'events.dart';
import 'moves.dart';

/// Was ein Spieler gerade legen darf.
class KroneSituation {
  KroneSituation({
    this.toBeat,
    this.spent = const {},
    this.bans = const [],
    this.copyable = const [],
    this.dragonOnly = false,
  });

  /// Die zu stechenden Karten; `null`, wenn neu angespielt wird.
  final KronePlayed? toBeat;

  /// Karten, deren Fähigkeit verbraucht ist.
  final Set<Card> spent;

  /// Karten, die der Spieler nicht legen darf, siehe [kroneSameCard].
  final List<Card> bans;

  /// Was der Gestaltwandler sein kann, siehe [kroneCopyable].
  final List<Card> copyable;

  /// Der Spieler ist gesperrt oder übersprungen: Nur der Drache hilft.
  final bool dragonOnly;

  /// Fähigkeiten, die beim Legen etwas auslösen. Alle anderen ändern nur, als
  /// was die Karten zählen.
  static const _acting = {
    KroneAbility.huntress,
    KroneAbility.guard,
    KroneAbility.thief,
    KroneAbility.judge,
    KroneAbility.revenant,
  };

  /// Die Fähigkeit, die [card] jetzt noch hat.
  KroneAbility? abilityOf(Card card) =>
      spent.contains(card) ? null : kroneAbilityOf(card);

  bool isBanned(Card card) => bans.any((b) => kroneSameCard(b, card));

  /// Karten, die sich zu anderen Höhen legen lassen.
  bool isFlexible(Card card) => switch (abilityOf(card)) {
        KroneAbility.juggler => true,
        KroneAbility.shifter => copyable.isNotEmpty,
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
    final hasDragon = cards.any((c) => abilityOf(c) == KroneAbility.dragon);
    if (dragonOnly && !hasDragon) return const [];
    final shifter =
        cards.where((c) => abilityOf(c) == KroneAbility.shifter).firstOrNull;
    final result = <(Rank, int, KroneAbility?), KronePlay>{};
    for (final copied in [null, if (shifter != null) ...copyable]) {
      final borrowed = copied == null ? null : kroneAbilityOf(copied);
      KroneAbility? abilityIn(Card c) => c == shifter ? borrowed : abilityOf(c);
      bool isWild(Card c) => abilityIn(c) == KroneAbility.juggler;
      bool isOf(Card c, Rank rank) =>
          c == shifter && copied != null && copied.rank == rank ||
          // Mit geborgter Fähigkeit darf er Joker bleiben.
          c.rank == rank &&
              (c != shifter || copied == null || borrowed != null);

      final ranks = {
        for (final c in cards) c.rank,
        if (copied != null) copied.rank,
      };
      for (final rank in ranks) {
        if (!cards.any((c) => isOf(c, rank)) ||
            !cards.every((c) => isOf(c, rank) || isWild(c)) ||
            !_isHigher(rank, hasDragon)) {
          continue;
        }
        final goblins = rank == Rank.jack
            ? cards.where((c) => abilityIn(c) == KroneAbility.goblin).length
            : 0;
        final most = cards.length + goblins;
        final giant =
            cards.length == 1 && abilityIn(cards.single) == KroneAbility.giant;
        final sizes = switch (toBeat?.size) {
          null => [for (var n = cards.length; n <= most; n++) n],
          final n when giant || (n >= cards.length && n <= most) => [n],
          _ => const <int>[],
        };
        final effect = _acting.contains(borrowed) ? borrowed : null;
        for (final size in sizes) {
          result[(rank, size, effect)] ??=
              KronePlay(cards, rank: rank, size: size, copied: copied);
        }
      }
    }
    return result.values.toList();
  }

  /// Ob Karten der Höhe [rank] den Stich gewinnen können.
  bool _isHigher(Rank rank, bool hasDragon) {
    final beat = toBeat;
    if (beat == null) return true;
    if (hasDragon) return true;
    return !beat.unbeatable && rank > beat.rank;
  }

  /// Ob [play] erlaubt ist.
  bool allows(KronePlay play) => readings(play.cards).any(
        (r) =>
            r.rank == play.rank &&
            r.size == play.size &&
            r.copied == play.copied,
      );

  /// Eine Auswahl erlaubter Züge aus [hand]. Jede Karte, die sich überhaupt
  /// legen lässt, kommt in mindestens einem vor.
  List<KronePlay> plays(List<Card> hand) {
    final free = sortedCards(hand.where((c) => !isBanned(c)));
    final extras = free.where(isFlexible).toList();
    final result = <String, KronePlay>{};
    void add(Iterable<Card> cards, Rank rank) {
      for (final play in readings(sortedCards(cards.toSet()))) {
        if (play.rank == rank) result['$play ${_ids(play.cards)}'] ??= play;
      }
    }

    final beat = toBeat;
    for (final rank in Rank.values) {
      if (beat != null && rank < beat.rank) continue;
      final own = free.where((c) => c.rank == rank).toList()
        // Karten mit Fähigkeit zuletzt, außer nur der Drache hilft.
        ..sort((a, b) => _worth(a).compareTo(_worth(b)));
      final wild = extras.where((c) => c.rank != rank).toList();
      final sizes = beat == null
          ? [for (var n = 1; n <= own.length + wild.length; n++) n]
          : [beat.size];
      for (final n in sizes) {
        for (final must in [if (n > 1 || beat != null) null, ...own, ...wild]) {
          final base = {if (must != null) must, ...own};
          final before = result.length;
          add(base.take(n), rank);
          if (must != null && beat != null) add([must], rank);
          if (result.length > before) continue;
          // Es fehlen Karten: mit Gauklerin und Gestaltwandler auffüllen.
          for (final some in [
            for (final w in wild) [w],
            wild,
          ]) {
            add({...base, ...some}.take(n), rank);
          }
        }
      }
    }
    return result.values.toList();
  }

  int _worth(Card card) => switch (abilityOf(card)) {
        KroneAbility.dragon when dragonOnly || needsDragon => 0,
        null => 1,
        _ => 2,
      };

  /// Den Stich kann nur noch der Drache gewinnen.
  bool get needsDragon =>
      toBeat != null && (toBeat!.unbeatable || toBeat!.rank == Rank.joker);

  static String _ids(List<Card> cards) => cards.map((c) => c.id).join(',');
}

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
