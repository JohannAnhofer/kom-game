import 'package:praesident_core/praesident_core.dart';

var _nextId = 10000;

/// Erzeugt Karten nach Rang, z. B. `cards([Rank.three, Rank.three])`.
List<Card> cards(List<Rank> ranks) => [
      for (final r in ranks)
        Card(_nextId++, r, r == Rank.joker ? Suit.none : Suit.hearts),
    ];

List<Card> n(Rank rank, int count) => cards(List.filled(count, rank));
