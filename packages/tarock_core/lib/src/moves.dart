import 'package:card_core/card_core.dart';

import 'cards.dart';
import 'match.dart';
import 'rules.dart';

/// Ein Zug mit seinen Zahlen, so wie er auch übers Netz geht: die Nummer des
/// Spiels, der Farbe oder der Hälfte, die Ansagen oder die Ids der Karten.
class TarockMove {
  const TarockMove(this.action, this.cards);

  /// `null` heißt „Weiter“.
  TarockMove.bid(TarockContract? contract)
      : this(_bid, [if (contract != null) contract.index]);
  TarockMove.callKing(Suit suit) : this(_king, [suit.index]);
  TarockMove.takeHalf(int half) : this(_take, [half]);
  const TarockMove.giveUp() : this(_giveUp, const []);
  TarockMove.discard(Iterable<TarockCard> cards)
      : this(_discard, [for (final c in cards) c.id]);
  TarockMove.announce(Iterable<TarockSay> says)
      : this(_announce, [for (final s in says) s.code]);
  TarockMove.play(TarockCard card) : this(_play, [card.id]);

  static const _bid = 'bid';
  static const _king = 'king';
  static const _take = 'take';
  static const _giveUp = 'giveUp';
  static const _discard = 'discard';
  static const _announce = 'announce';
  static const _play = 'play';

  final String action;
  final List<int> cards;

  /// Wirft [IllegalMoveException], wenn der Zug nicht erlaubt ist.
  void applyTo(TarockMatch match, int seat) {
    T one<T>(List<T> values) {
      final index = cards.singleOrNull ?? -1;
      if (index < 0 || index >= values.length) {
        throw IllegalMoveException('Unbekannte Wahl: $cards');
      }
      return values[index];
    }

    switch (action) {
      case _bid:
        match.bid(seat, cards.isEmpty ? null : one(TarockContract.values));
      case _king:
        match.callKing(seat, one(Suit.values));
      case _take:
        match.takeHalf(seat, one(const [0, 1]));
      case _giveUp:
        match.giveUp(seat);
      case _discard:
        if (cards.any((id) => id < 0 || id >= tarockDeck.length)) {
          throw IllegalMoveException('Unbekannte Karten: $cards');
        }
        match.discard(seat, [for (final id in cards) tarockDeck[id]]);
      case _announce:
        match.announce(seat, [for (final c in cards) TarockSay.fromCode(c)]);
      case _play:
        match.play(seat, one(tarockDeck));
      default:
        throw IllegalMoveException('Unbekannter Zug: $action');
    }
  }

  @override
  String toString() => '$action $cards';
}
