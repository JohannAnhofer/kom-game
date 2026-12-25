import 'package:card_core/card_core.dart';

import 'abilities.dart';
import 'rules.dart';

/// Eine Fähigkeit braucht eine Entscheidung. Zur Wahl stehen entweder Spieler
/// oder Karten.
class KroneQuestion {
  const KroneQuestion.players(this.player, this.ability, this.players)
      : cards = const [],
        single = const {};

  /// Von den Karten in [single] darf höchstens eine gewählt werden.
  const KroneQuestion.cards(
    this.player,
    this.ability,
    this.cards, {
    required this.single,
  }) : players = const [];

  factory KroneQuestion.fromJson(Map<String, Object?> json) {
    final player = json['player']! as int;
    final ability = KroneAbility.values.byName(json['ability']! as String);
    if (json['players'] case final List<Object?> players) {
      return KroneQuestion.players(player, ability, players.cast<int>());
    }
    List<Card> cards(String key) =>
        [for (final id in json[key]! as List) kroneDeck[id as int]];
    return KroneQuestion.cards(
      player,
      ability,
      cards('cards'),
      single: cards('single').toSet(),
    );
  }

  /// Wer entscheidet.
  final int player;
  final KroneAbility ability;

  /// Bei der Jägerin die Spieler nach ihr in Sitzreihenfolge: Wer gewählt
  /// wird, ist samt allen davor übersprungen.
  final List<int> players;
  final List<Card> cards;
  final Set<Card> single;

  /// Ob [choices] eine erlaubte Antwort ist.
  bool allows(List<int> choices) {
    final count = players.isEmpty ? cards.length : players.length;
    if (choices.toSet().length != choices.length ||
        choices.any((i) => i < 0 || i >= count)) {
      return false;
    }
    return players.isNotEmpty
        ? choices.length <= 1
        : choices.where((i) => single.contains(cards[i])).length <= 1;
  }

  /// Die Frage, wie sie Platz [viewer] von [count] sieht.
  KroneQuestion seenBy(int viewer, int count) => players.isEmpty
      ? KroneQuestion.cards(
          (player - viewer) % count,
          ability,
          cards,
          single: single,
        )
      : KroneQuestion.players(
          (player - viewer) % count,
          ability,
          [for (final p in players) (p - viewer) % count],
        );

  Map<String, Object?> toJson() => {
        'player': player,
        'ability': ability.name,
        if (players.isNotEmpty)
          'players': players
        else ...{
          'cards': [for (final c in cards) c.id],
          'single': [for (final c in single) c.id],
        },
      };
}
