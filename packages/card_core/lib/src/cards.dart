import 'dart:math';

import 'language.dart';

/// Rang einer Karte, aufsteigend nach Spielstärke sortiert.
///
/// Bei Präsident ist die 2 die zweithöchste Karte, der Joker die höchste.
enum Rank {
  three('3', '3'),
  four('4', '4'),
  five('5', '5'),
  six('6', '6'),
  seven('7', '7'),
  eight('8', '8'),
  nine('9', '9'),
  ten('10', '10'),
  jack('B', 'J'),
  queen('D', 'Q'),
  king('K', 'K'),
  ace('A', 'A'),
  two('2', '2'),
  joker('Joker', 'Joker');

  const Rank(this._german, this._english);

  /// Kurzbezeichnung für Anzeige und Logs (deutsche Bildkarten: B, D, K, englische: J, Q, K).
  final String _german;
  final String _english;
  String get label => tr(_german, _english);

  /// Spielstärke; höher schlägt niedriger.
  int get strength => index;

  bool operator >(Rank other) => index > other.index;
  bool operator <(Rank other) => index < other.index;
}

/// Farbe einer Karte. Spielt bei Präsident keine Rolle, nur für die Anzeige.
enum Suit {
  clubs('♣'),
  spades('♠'),
  hearts('♥'),
  diamonds('♦'),
  none('');

  const Suit(this.symbol);
  final String symbol;
}

/// Eine Karte aus irgendeinem Blatt. Damit kommt aus, was nur mit Karten
/// umgeht, ohne ihre Werte zu kennen: Hand, Tisch und Protokoll.
abstract class TableCard {
  const TableCard(this.id);

  /// Eindeutig innerhalb einer Partie. Nur diese Zahl geht übers Netz.
  final int id;

  /// Ihre Farbe; [Suit.none], wenn sie zu keiner gehört.
  Suit get suit;

  /// Nummer ihres Bilds im Blatt. Gleiche Karten aus verschiedenen Päckchen
  /// haben dieselbe.
  int get face;
}

/// Eine Karte aus dem Rommé-Blatt. Durch [id] sind gleiche Karten aus
/// verschiedenen Päckchen unterscheidbar.
class Card extends TableCard implements Comparable<Card> {
  const Card(super.id, this.rank, this.suit);

  final Rank rank;
  @override
  final Suit suit;

  bool get isJoker => rank == Rank.joker;

  @override
  int get face => isJoker ? 0 : 1 + suit.index * 13 + rank.index;

  @override
  int compareTo(Card other) {
    final byRank = rank.index.compareTo(other.rank.index);
    if (byRank != 0) return byRank;
    final bySuit = suit.index.compareTo(other.suit.index);
    if (bySuit != 0) return bySuit;
    return id.compareTo(other.id);
  }

  @override
  bool operator ==(Object other) => other is Card && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => isJoker ? 'Joker' : '${suit.symbol}${rank.label}';
}

/// Karten pro Päckchen: 52 Standardkarten + 3 Joker.
const int cardsPerPack = 55;
const int jokersPerPack = 3;

/// Erzeugt [packs] Rommé-Päckchen zu je 55 Karten (52 + 3 Joker).
List<Card> buildPacks(int packs) {
  if (packs < 1) {
    throw ArgumentError.value(packs, 'packs', 'mindestens 1 Päckchen');
  }
  final cards = <Card>[];
  var id = 0;
  const colouredSuits = [Suit.clubs, Suit.spades, Suit.hearts, Suit.diamonds];
  for (var p = 0; p < packs; p++) {
    for (final suit in colouredSuits) {
      for (final rank in Rank.values) {
        if (rank == Rank.joker) continue;
        cards.add(Card(id++, rank, suit));
      }
    }
    for (var j = 0; j < jokersPerPack; j++) {
      cards.add(Card(id++, Rank.joker, Suit.none));
    }
  }
  return cards;
}

/// Mischt eine Kopie von [cards].
List<Card> shuffled(List<Card> cards, Random random) =>
    List<Card>.of(cards)..shuffle(random);

/// Sortiert Karten aufsteigend (für Anzeige und KI).
List<Card> sortedCards(Iterable<Card> cards) => cards.toList()..sort();

/// Die [count] stärksten Karten aus [hand] (Joker zuerst, dann 2, A, ...).
List<Card> bestCards(Iterable<Card> hand, int count) {
  final sorted = sortedCards(hand).reversed.toList();
  return sorted.take(count).toList();
}
