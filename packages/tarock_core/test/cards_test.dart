import 'package:tarock_core/tarock_core.dart';
import 'package:test/test.dart';

void main() {
  test('das Blatt hat 22 Tarock und 32 Farbkarten', () {
    expect(tarockDeck, hasLength(54));
    expect(tarockDeck.where((c) => c.isTarock), hasLength(22));
    for (final (i, card) in tarockDeck.indexed) {
      expect(card.id, i);
    }
    String row(Suit suit) =>
        tarockDeck.where((c) => c.suit == suit).map((c) => c.label).join(' ');
    expect(row(Suit.spades), '7 8 9 10 B C D K');
    expect(row(Suit.clubs), '7 8 9 10 B C D K');
    expect(row(Suit.hearts), '4 3 2 1 B C D K');
    expect(row(Suit.diamonds), '4 3 2 1 B C D K');
  });

  test('Tarock tragen ihre Zahlen', () {
    expect(
      tarockDeck.take(22).join(' '),
      'I II III IIII V VI VII VIII IX X XI XII XIII XIV XV XVI XVII XVIII XIX '
      'XX XXI Sküs',
    );
  });

  test('König und Trull zählen fünf, das ganze Blatt 70 Punkte', () {
    expect(
      tarockDeck.where((c) => c.points == 5).join(' '),
      'I XXI Sküs ♠K ♥K ♣K ♦K',
    );
    expect(
      [for (var s = 5; s <= 8; s++) tarockCard(Suit.hearts, s).points],
      [2, 3, 4, 5],
    );
    // Je drei Karten zählen zwei Punkte weniger.
    final sum = tarockDeck.fold(0, (sum, c) => sum + c.points);
    expect(sum - 2 * 54 ~/ 3, 70);
  });

  test('auf der Hand liegen zuerst die Tarock, dann die Farben', () {
    final hand = [
      tarockCard(Suit.diamonds, 8),
      tarockCard(Suit.none, 22),
      tarockCard(Suit.hearts, 4),
      tarockCard(Suit.none, 1),
      tarockCard(Suit.spades, 5),
      tarockCard(Suit.hearts, 1),
    ];
    expect(tarockSorted(hand).join(' '), 'I Sküs ♠B ♥4 ♥1 ♦K');
  });

  test('eine Tarockkarte ist nie eine Rommé-Karte', () {
    expect(tarockDeck[3] == buildPacks(1)[3], isFalse);
    expect(buildPacks(1)[3] == tarockDeck[3], isFalse);
  });
}
