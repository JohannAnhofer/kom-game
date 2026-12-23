import 'package:card_core/card_core.dart';

const int schnapsenPlayers = 2;
const int schnapsenHand = 5;

/// So viele Augen beenden eine Runde.
const int schnapsenGoal = 66;

/// So viele Punkte beenden die Partie (ein Bummerl).
const int schnapsenTarget = 7;

/// Ränge von niedrig nach hoch. Anders als bei [Rank] sticht der Zehner den
/// König.
const schnapsenRanks = [
  Rank.jack,
  Rank.queen,
  Rank.king,
  Rank.ten,
  Rank.ace,
];

const _suits = [Suit.clubs, Suit.spades, Suit.hearts, Suit.diamonds];

/// Die 20 Karten. [Card.id] ist die Stelle in dieser Liste: Farbe mal 5 plus
/// Stärke.
final List<Card> schnapsenDeck = List.unmodifiable([
  for (final (s, suit) in _suits.indexed)
    for (final (r, rank) in schnapsenRanks.indexed) Card(s * 5 + r, rank, suit),
]);

Card schnapsenCard(Suit suit, Rank rank) =>
    schnapsenDeck[suit.index * 5 + schnapsenStrength(rank)];

/// Stärke innerhalb einer Farbe: Bube = 0 bis Ass = 4.
int schnapsenStrength(Rank rank) => schnapsenRanks.indexOf(rank);

/// Augen einer Karte.
int schnapsenEyes(Rank rank) => switch (rank) {
      Rank.ace => 11,
      Rank.ten => 10,
      Rank.king => 4,
      Rank.queen => 3,
      Rank.jack => 2,
      _ => throw ArgumentError.value(rank, 'rank'),
    };

/// Ob [card] die Karte [best] sticht.
bool schnapsenBeats(Card card, Card best, Suit trump) => card.suit == best.suit
    ? schnapsenStrength(card.rank) > schnapsenStrength(best.rank)
    : card.suit == trump;

/// Erlaubte Karten auf die angespielte Karte [led].
///
/// Solange vom Talon gezogen wird, ist alles erlaubt. Danach ([strict]) gilt
/// der Reihe nach: Farbe bedienen und stechen, Farbe bedienen, trumpfen.
List<Card> schnapsenLegal(
  List<Card> hand,
  Card? led,
  Suit trump, {
  required bool strict,
}) {
  if (led == null || !strict) return List.of(hand);
  final same = hand.where((c) => c.suit == led.suit);
  for (final choice in [
    same.where((c) => schnapsenBeats(c, led, trump)),
    same,
    hand.where((c) => c.suit == trump),
  ]) {
    if (choice.isNotEmpty) return choice.toList();
  }
  return List.of(hand);
}

/// Die andere Karte des Paars aus König und Dame; `null` bei anderen Rängen.
Card? schnapsenMate(Card card) => switch (card.rank) {
      Rank.king => schnapsenCard(card.suit, Rank.queen),
      Rank.queen => schnapsenCard(card.suit, Rank.king),
      _ => null,
    };

/// Augen für eine Ansage, wenn [card] aus [hand] angespielt wird: 20, in
/// Trumpf 40, ohne Paar 0.
int schnapsenMeld(Card card, List<Card> hand, Suit trump) {
  if (!hand.contains(schnapsenMate(card))) return 0;
  return card.suit == trump ? 40 : 20;
}

/// Reihenfolge der Farben auf der Hand: schwarz und rot im Wechsel.
const _handOrder = [Suit.spades, Suit.hearts, Suit.clubs, Suit.diamonds];

/// Sortiert nach Farben und darin aufsteigend.
List<Card> schnapsenSorted(Iterable<Card> cards) => cards.toList()
  ..sort((a, b) {
    final bySuit = _handOrder.indexOf(a.suit) - _handOrder.indexOf(b.suit);
    return bySuit != 0 ? bySuit : a.id - b.id;
  });
