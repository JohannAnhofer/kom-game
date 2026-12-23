import 'package:card_core/card_core.dart';

import 'combination.dart';
import 'settings.dart';

/// Alle erlaubten Kombinationen aus [hand], die [current] schlagen
/// (oder, wenn [current] `null` ist, alle möglichen Anspiel-Kombinationen).
///
/// Gleichwertige Kombinationen (gleicher Rang, gleiche Größe, gleich viele
/// Joker) werden nur einmal geliefert, mit Karten in aufsteigender Ordnung.
List<Combination> legalCombinations(
  List<Card> hand,
  Combination? current,
  RuleSettings settings,
) {
  final byRank = <Rank, List<Card>>{};
  for (final c in sortedCards(hand)) {
    byRank.putIfAbsent(c.rank, () => []).add(c);
  }
  final jokers = byRank[Rank.joker] ?? const <Card>[];
  final result = <Combination>[];

  void addIfLegal(List<Card> cards) {
    final combo = Combination.tryCreate(cards, settings);
    if (combo == null) return;
    if (current != null && !combo.beats(current)) return;
    result.add(combo);
  }

  for (final entry in byRank.entries) {
    final rank = entry.key;
    final cards = entry.value;
    if (current != null && !(rank > current.rank)) continue;
    final sizes = current == null
        ? [for (var s = 1; s <= cards.length; s++) s]
        : [current.size];
    for (final size in sizes) {
      if (rank == Rank.joker) {
        if (size <= cards.length) addIfLegal(cards.take(size).toList());
        continue;
      }
      final maxJokers = settings.jokersAreWild ? jokers.length : 0;
      for (var j = 0; j <= maxJokers && j < size; j++) {
        final naturals = size - j;
        if (naturals > cards.length) continue;
        addIfLegal([...cards.take(naturals), ...jokers.take(j)]);
      }
    }
  }
  return result;
}
