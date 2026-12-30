import 'package:card_core/card_core.dart';

const int kroneMinPlayers = 4;
const int kroneMaxPlayers = 8;

/// So viele verschiedene Packs gibt es.
const int kronePackCount = 10;

/// Alle Karten aller Packs. Die Stelle einer Karte ist ihre [Card.id].
final List<Card> kroneDeck = List.unmodifiable(buildPacks(kronePackCount));

/// Nummer des Packs, aus dem [card] stammt, von 1 bis [kronePackCount].
int kronePackOf(Card card) => card.id ~/ cardsPerPack + 1;

/// Das Pack mit der Startkarte.
const int kroneStartPack = 2;

/// Die Pik-Dame aus Pack [kroneStartPack]: Wer sie hat, legt sie zu Beginn der
/// Runde ab und spielt an.
bool isStartCard(Card card) =>
    card.rank == Rank.queen &&
    card.suit == Suit.spades &&
    kronePackOf(card) == kroneStartPack;

/// Einstellbare Regeln einer Partie.
class KroneRules {
  /// [packs] sind Nummern von 1 bis [kronePackCount].
  KroneRules({Iterable<int> packs = const [1, 3], this.rounds = 4})
      : packs = List.unmodifiable(packs.toSet().toList()..sort()) {
    if (this.packs.isEmpty ||
        this.packs.first < 1 ||
        this.packs.last > kronePackCount) {
      throw ArgumentError.value(packs, 'packs');
    }
    if (!lengths.contains(rounds)) throw ArgumentError.value(rounds, 'rounds');
  }

  /// Wirft [FormatException], wenn [json] nicht verständlich ist.
  factory KroneRules.fromJson(Map<String, Object?> json) => parseMessage(
        () => KroneRules(
          packs: (json['packs']! as List).cast<int>(),
          rounds: json['rounds']! as int,
        ),
      );

  /// So viele Runden kann eine Partie dauern.
  static const lengths = [3, 4, 5];

  /// Die Packs im Spiel, aufsteigend.
  final List<int> packs;
  final int rounds;

  /// Die Karten der gewählten Packs.
  List<Card> get deck => [
        for (final pack in packs)
          ...kroneDeck.getRange(
            (pack - 1) * cardsPerPack,
            pack * cardsPerPack,
          ),
      ];

  KroneRules copyWith({Iterable<int>? packs, int? rounds}) => KroneRules(
        packs: packs ?? this.packs,
        rounds: rounds ?? this.rounds,
      );

  Map<String, Object?> toJson() => {'packs': packs, 'rounds': rounds};
}

/// Rang nach einer Runde.
enum KroneTitle {
  king('König', 'King', 4),
  prince('Prinz', 'Prince', 2),
  citizen('Bürger', 'Citizen', 1),
  jester('Hofnarr', 'Jester', 0),
  outcast('Verstoßener', 'Outcast', 0);

  const KroneTitle(this._german, this._english, this.points);
  final String _german;
  final String _english;
  String get label => tr(_german, _english);
  final int points;
}

/// Rang jedes Spielers nach der Platzierung [order] (Platz 1 zuerst).
List<KroneTitle> kroneTitles(List<int> order) {
  final result = List.filled(order.length, KroneTitle.citizen);
  result[order[0]] = KroneTitle.king;
  result[order[1]] = KroneTitle.prince;
  result[order[order.length - 2]] = KroneTitle.jester;
  result[order.last] = KroneTitle.outcast;
  return result;
}
