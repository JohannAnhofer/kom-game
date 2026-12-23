import 'package:card_core/card_core.dart';

import 'settings.dart';

/// Eine gelegte Kombination: 1 oder mehrere Karten gleichen Rangs.
class Combination {
  Combination._(this.cards, this.rank);

  /// Prüft [cards] und liefert die Kombination oder `null`, wenn sie nach
  /// den [settings] nicht erlaubt ist.
  static Combination? tryCreate(List<Card> cards, RuleSettings settings) {
    if (cards.isEmpty) return null;
    if (cards.toSet().length != cards.length) return null;
    final natural = cards.where((c) => !c.isJoker).toList();
    if (natural.isEmpty) {
      return Combination._(List.unmodifiable(cards), Rank.joker);
    }
    final rank = natural.first.rank;
    if (natural.any((c) => c.rank != rank)) return null;
    final hasJokers = natural.length != cards.length;
    if (hasJokers && !settings.jokersAreWild) return null;
    return Combination._(List.unmodifiable(cards), rank);
  }

  final List<Card> cards;

  /// Der Rang, den die Kombination darstellt (Joker als Platzhalter
  /// übernehmen den Rang der übrigen Karten).
  final Rank rank;

  int get size => cards.length;

  /// Nur Joker: höher geht es nicht, der Stich endet sofort. Als Platzhalter
  /// zählt ein Joker dagegen wie der Rang, den er ersetzt.
  bool get endsTrick => rank == Rank.joker;

  int get jokerCount => cards.where((c) => c.isJoker).length;

  /// Ob diese Kombination [other] schlägt: gleiche Anzahl, höherer Rang.
  bool beats(Combination other) => size == other.size && rank > other.rank;

  @override
  String toString() => '${size}x ${rank.label} $cards';
}
