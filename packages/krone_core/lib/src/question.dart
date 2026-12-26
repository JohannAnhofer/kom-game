import 'package:card_core/card_core.dart';

import 'abilities.dart';
import 'rules.dart';

/// Jemand muss etwas entscheiden, meist wegen einer Fähigkeit. Zur Wahl stehen
/// entweder Spieler oder Karten.
class KroneQuestion {
  const KroneQuestion.players(
    this.player,
    KroneAbility this.ability,
    this.players,
  )   : cards = const [],
        single = const {},
        to = null,
        count = 0;

  /// Von den Karten in [single] darf höchstens eine gewählt werden.
  const KroneQuestion.cards(
    this.player,
    KroneAbility this.ability,
    this.cards, {
    required this.single,
  })  : players = const [],
        to = null,
        count = 0;

  /// [player] muss [to] genau [count] der gleich hohen [cards] geben, wegen
  /// [ability] oder ohne sie als Tribut.
  const KroneQuestion.gift(
    this.player,
    this.ability,
    this.cards, {
    required int this.to,
    required this.count,
  })  : players = const [],
        single = const {};

  factory KroneQuestion.fromJson(Map<String, Object?> json) {
    final player = json['player']! as int;
    final ability = switch (json['ability']) {
      null => null,
      final name => KroneAbility.values.byName(name as String),
    };
    List<Card> cards(String key) =>
        [for (final id in json[key]! as List) kroneDeck[id as int]];
    if (json['to'] case final int to) {
      return KroneQuestion.gift(
        player,
        ability,
        cards('cards'),
        to: to,
        count: json['count']! as int,
      );
    }
    if (json['players'] case final List<Object?> players) {
      return KroneQuestion.players(player, ability!, players.cast<int>());
    }
    return KroneQuestion.cards(
      player,
      ability!,
      cards('cards'),
      single: cards('single').toSet(),
    );
  }

  /// Wer entscheidet.
  final int player;

  /// Worum es geht; `null` beim Tribut.
  final KroneAbility? ability;

  /// Bei der Jägerin die Spieler nach ihr in Sitzreihenfolge: Wer gewählt
  /// wird, ist samt allen davor übersprungen.
  final List<int> players;
  final List<Card> cards;
  final Set<Card> single;

  /// Wer die gewählten Karten bekommt; `null`, wenn nichts abzugeben ist.
  final int? to;

  /// So viele Karten sind abzugeben. Ablehnen kann man das nicht.
  final int count;

  bool get isGift => to != null;

  /// Ob [choices] eine erlaubte Antwort ist.
  bool allows(List<int> choices) {
    final options = players.isEmpty ? cards.length : players.length;
    if (choices.toSet().length != choices.length ||
        choices.any((i) => i < 0 || i >= options)) {
      return false;
    }
    if (isGift) return choices.length == count;
    return players.isNotEmpty
        ? choices.length <= 1
        : choices.where((i) => single.contains(cards[i])).length <= 1;
  }

  /// Die Frage, wie sie Platz [viewer] von [size] sieht.
  KroneQuestion seenBy(int viewer, int size) {
    int turned(int p) => (p - viewer) % size;
    if (to case final to?) {
      return KroneQuestion.gift(
        turned(player),
        ability,
        cards,
        to: turned(to),
        count: count,
      );
    }
    return players.isEmpty
        ? KroneQuestion.cards(turned(player), ability!, cards, single: single)
        : KroneQuestion.players(
            turned(player),
            ability!,
            players.map(turned).toList(),
          );
  }

  Map<String, Object?> toJson() => {
        'player': player,
        'ability': ability?.name,
        if (players.isNotEmpty)
          'players': players
        else ...{
          'cards': [for (final c in cards) c.id],
          'single': [for (final c in single) c.id],
        },
        if (isGift) ...{'to': to, 'count': count},
      };
}
