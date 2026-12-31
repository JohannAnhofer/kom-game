import 'package:card_core/card_core.dart';

const int whistPlayers = 4;
const int whistTricks = 13;

/// So viele gewonnene Partien entscheiden einen Robber.
const int whistRubberGames = 2;

/// Einstellbare Regeln einer Partie.
class WhistRules {
  const WhistRules(
      {this.target = 5, this.honours = false, this.rubber = false});

  factory WhistRules.fromJson(Map<String, Object?> json) {
    final target = json['target']! as int;
    if (!targets.contains(target)) {
      throw FormatException('unbekanntes Punkteziel: $target');
    }
    return WhistRules(
      target: target,
      // Fehlt in Spielständen vor Version 0.14.
      honours: json['honours'] as bool? ?? false,
      // Fehlt in Spielständen vor Version 0.15.
      rubber: json['rubber'] as bool? ?? false,
    );
  }

  /// Übliche Ziele: 5 (kurzes Whist), 7 (amerikanisch), 10 (langes Whist).
  static const targets = [5, 7, 10];

  /// So viele Punkte braucht ein Paar zum Sieg.
  final int target;

  /// Ob zu viert die Honneurs zählen, siehe [whistHonourPoints].
  final bool honours;

  /// Ob zu viert ein Robber gespielt wird: Es gewinnt, wer zuerst
  /// [whistRubberGames] Partien gewonnen hat.
  final bool rubber;

  WhistRules copyWith({int? target, bool? honours, bool? rubber}) => WhistRules(
        target: target ?? this.target,
        honours: honours ?? this.honours,
        rubber: rubber ?? this.rubber,
      );

  Map<String, Object?> toJson() =>
      {'target': target, 'honours': honours, 'rubber': rubber};
}

/// Die 52 Karten eines Whistspiels. Die Ids zählen von 0 bis 51.
final List<Card> whistDeck = List.unmodifiable([
  for (final c in buildPacks(1))
    if (!c.isJoker) c,
]);

/// Stärke innerhalb einer Farbe: 2 = 0 bis Ass = 12. Anders als bei der
/// Reihenfolge von [Rank] ist die 2 hier die niedrigste Karte.
int whistStrength(Rank rank) => rank == Rank.two ? 0 : rank.index + 1;

/// Ob [card] die bisher beste Karte [best] sticht.
bool whistBeats(Card card, Card best, Suit trump) => card.suit == best.suit
    ? whistStrength(card.rank) > whistStrength(best.rank)
    : card.suit == trump;

/// Index der Karte, die den [trick] gerade gewinnt.
int whistWinner(List<Card> trick, Suit trump) {
  var best = 0;
  for (var i = 1; i < trick.length; i++) {
    if (whistBeats(trick[i], trick[best], trump)) best = i;
  }
  return best;
}

/// Erlaubte Karten: Die angespielte Farbe muss bedient werden. Wer sie nicht
/// hat, darf alles legen.
List<Card> whistLegal(List<Card> hand, Suit? led) {
  final following = [
    for (final c in hand)
      if (c.suit == led) c,
  ];
  return following.isEmpty ? List.of(hand) : following;
}

/// Reihenfolge der Farben auf der Hand: schwarz und rot im Wechsel.
const _handOrder = [Suit.spades, Suit.hearts, Suit.clubs, Suit.diamonds];

/// Sortiert nach Farben und darin aufsteigend.
List<Card> whistSorted(Iterable<Card> cards) => cards.toList()
  ..sort((a, b) {
    final bySuit = _handOrder.indexOf(a.suit) - _handOrder.indexOf(b.suit);
    return bySuit != 0 ? bySuit : whistStrength(a.rank) - whistStrength(b.rank);
  });

/// Punkte für [tricks] Stiche: einer für jeden Stich über sechs.
int whistPoints(int tricks) => tricks > 6 ? tricks - 6 : 0;

/// Die Honneurs sind die vier höchsten Trümpfe: Ass, König, Dame und Bube.
bool isWhistHonour(Card card, Suit trump) =>
    card.suit == trump && whistStrength(card.rank) >= whistStrength(Rank.jack);

/// Punkte für ein Paar, das [count] Honneurs ausgeteilt bekommen hat.
int whistHonourPoints(int count) => switch (count) {
      4 => 4,
      3 => 2,
      _ => 0,
    };

/// Wirft [IllegalMoveException], wenn [card] nicht zu [legal] gehört, den
/// erlaubten Karten aus [hand].
void checkWhistCard(Card card, List<Card> hand, List<Card> legal) {
  if (!hand.contains(card)) {
    throw IllegalMoveException('Karte $card ist nicht auf der Hand');
  }
  if (!legal.contains(card)) {
    throw IllegalMoveException('$card bedient die Farbe nicht');
  }
}

/// Bitmaske mit allen 13 Stärken einer Farbe.
const int allRanks = (1 << 13) - 1;
