import 'dart:math';

import 'package:test/test.dart';
import 'package:whist_core/whist_core.dart';

/// Eigene Stiche von Paar [side], wenn es mit [bot] gegen [other] spielt.
int _tricks(List<Card> deck, int side, WhistBot bot, WhistBot other) {
  final match = WhistMatch()..deal(deck);
  while (match.toMove != null) {
    final p = match.toMove!;
    final card =
        (p % 2 == side ? bot : other).chooseCard(WhistView.of(match, p));
    expect(match.legalCards(), contains(card));
    match.play(p, card);
  }
  return match.tricks[side];
}

/// Durchschnittliche Stiche je Runde, jede Verteilung von beiden Seiten.
double _average(int deals, WhistBot bot, WhistBot other) {
  final random = Random(11);
  var sum = 0;
  for (var i = 0; i < deals; i++) {
    final deck = shuffled(whistDeck, random);
    sum += _tricks(deck, 0, bot, other) + _tricks(deck, 1, bot, other);
  }
  return sum / deals / 2;
}

Card c(Suit suit, Rank rank) =>
    whistDeck.firstWhere((c) => c.suit == suit && c.rank == rank);

void main() {
  test('„Mittel“ ist deutlich besser als „Leicht“', () {
    expect(
      _average(200, WhistMediumBot(), WhistEasyBot(random: Random(2))),
      greaterThan(7.1),
    );
  });

  test('„Schwer“ ist besser als „Mittel“', () {
    expect(
      _average(
          50, WhistHardBot(random: Random(3), deals: 80), WhistMediumBot()),
      greaterThan(6.6),
    );
  });

  test('sticht den Partner nicht ab und trumpft gegen Gegner', () {
    WhistView view(List<WhistEvent> events) => WhistView(
          seat: 0,
          dealer: 3,
          trumpCard: c(Suit.clubs, Rank.nine),
          hand: [c(Suit.clubs, Rank.four), c(Suit.diamonds, Rank.three)],
          events: events,
        );
    final partnerWins = view([
      WhistPlayed(1, c(Suit.hearts, Rank.four)),
      WhistPlayed(2, c(Suit.hearts, Rank.ace)),
      WhistPlayed(3, c(Suit.hearts, Rank.five)),
    ]);
    final opponentWins = view([
      WhistPlayed(1, c(Suit.hearts, Rank.four)),
      WhistPlayed(2, c(Suit.hearts, Rank.six)),
      WhistPlayed(3, c(Suit.hearts, Rank.king)),
    ]);
    expect(WhistMediumBot().chooseCard(opponentWins).suit, Suit.clubs);
    expect(WhistMediumBot().chooseCard(partnerWins).suit, Suit.diamonds);
  });
}
