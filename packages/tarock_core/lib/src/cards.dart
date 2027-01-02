import 'package:card_core/card_core.dart';

/// So viele Tarock gibt es, mit dem Sküs.
const int tarockCount = 22;

/// Eine Karte aus dem Tarockblatt: eines der 22 Tarock oder eine von acht
/// Karten in jeder der vier Farben.
class TarockCard extends TableCard {
  const TarockCard._(super.id, this.suit, this.strength);

  /// [Suit.none] bei den Tarock.
  @override
  final Suit suit;

  /// Höher schlägt niedriger, aber nur innerhalb einer Farbe oder der Tarock:
  /// bei den Farben 1 bis 8 (König), bei den Tarock 1 (Pagat) bis 22 (Sküs).
  final int strength;

  bool get isTarock => suit == Suit.none;

  bool get isPagat => isTarock && strength == 1;
  bool get isMond => isTarock && strength == 21;
  bool get isSkues => isTarock && strength == 22;

  /// Pagat, Mond und Sküs.
  bool get isTrull => isPagat || isMond || isSkues;

  bool get isKing => !isTarock && strength == 8;

  /// Bube, Kavall, Dame oder König.
  bool get isCourt => !isTarock && strength > 4;

  /// Augen beim Zählen, bevor für je drei Karten zwei abgezogen werden.
  int get points => isTrull
      ? 5
      : isCourt
          ? strength - 3
          : 1;

  /// Pagat, Uhu, Kakadu oder Quapil.
  bool get isBird => isTarock && strength <= 4;

  /// Die römische Zahl eines Tarock; der Sküs hat keine.
  String get numeral => isSkues ? '' : _roman(strength);

  /// Aufschrift in der Ecke. Die Tarock stehen hier mit arabischen Zahlen, weil
  /// lange römische auf einer schmalen Karte nicht lesbar sind.
  String get label {
    if (isSkues) return '';
    if (isTarock) return '$strength';
    return switch (strength) {
      8 => Rank.king.label,
      7 => Rank.queen.label,
      6 => 'C',
      5 => Rank.jack.label,
      // In Rot sticht die 1 die 4, in Schwarz die 10 die 7.
      _ => '${_isRed(suit) ? 5 - strength : 6 + strength}',
    };
  }

  @override
  int get face => id;

  @override
  bool operator ==(Object other) => other is TarockCard && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => isSkues
      ? 'Sküs'
      : isTarock
          ? numeral
          : '${suit.symbol}$label';
}

bool _isRed(Suit suit) => suit == Suit.hearts || suit == Suit.diamonds;

String _roman(int n) {
  final out = StringBuffer();
  for (final (value, sign) in const [
    (10, 'X'),
    (9, 'IX'),
    (5, 'V'),
    // Auf Tarockkarten steht IIII statt IV, aber XIV und XIX.
    (4, 'IV'),
    (1, 'I'),
  ]) {
    while (n >= value) {
      out.write(sign);
      n -= value;
    }
  }
  final text = out.toString();
  return text == 'IV' ? 'IIII' : text;
}

/// Reihenfolge auf der Hand: zuerst die Tarock, dann schwarz und rot im
/// Wechsel. Die Ids folgen derselben Ordnung.
const _handOrder = [Suit.spades, Suit.hearts, Suit.clubs, Suit.diamonds];

/// Alle 54 Karten, geordnet wie auf der Hand; die Id ist die Stelle im Blatt.
final List<TarockCard> tarockDeck = List.unmodifiable([
  for (var n = 1; n <= tarockCount; n++) TarockCard._(n - 1, Suit.none, n),
  for (final (i, suit) in _handOrder.indexed)
    for (var n = 1; n <= 8; n++)
      TarockCard._(tarockCount + i * 8 + n - 1, suit, n),
]);

/// Die Karte von [suit] mit dieser [strength]; ohne Farbe ein Tarock.
TarockCard tarockCard(Suit suit, int strength) =>
    tarockDeck.firstWhere((c) => c.suit == suit && c.strength == strength);

/// Sortiert für die Hand: Tarock, dann nach Farben, jeweils aufsteigend.
List<TarockCard> tarockSorted(Iterable<TarockCard> cards) =>
    cards.toList()..sort((a, b) => a.id - b.id);
