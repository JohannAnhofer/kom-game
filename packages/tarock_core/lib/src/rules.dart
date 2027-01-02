import 'package:card_core/card_core.dart';

import 'cards.dart';

const int tarockPlayers = 4;

/// Karten je Spieler und damit auch Stiche je Runde.
const int tarockTricks = 12;

/// Karten im Talon, in zwei Hälften zu dreien.
const int tarockTalon = 6;
const int tarockHalf = tarockTalon ~/ 2;

/// Gezählt wird in Dritteln: Das Blatt hat 210, das sind 70 Punkte. So viele
/// braucht der Spieler, also 35 und zwei Drittel.
const int tarockNeeded = 107;

/// Einstellbare Regeln einer Partie Königrufen.
class TarockRules {
  const TarockRules({this.rounds = 8});

  factory TarockRules.fromJson(Map<String, Object?> json) {
    final rounds = json['rounds']! as int;
    if (!lengths.contains(rounds)) {
      throw FormatException('unbekannte Rundenzahl: $rounds');
    }
    return TarockRules(rounds: rounds);
  }

  /// Vielfache von vier, damit jeder gleich oft Vorhand ist.
  static const lengths = [4, 8, 12, 16];

  final int rounds;

  Map<String, Object?> toJson() => {'rounds': rounds};
}

/// Die Spiele beim Königrufen, aufsteigend nach Rang.
enum TarockContract {
  /// Ruft einen König und nimmt eine Hälfte des Talons.
  rufer('Rufer', 1, calls: true, exchange: tarockHalf, forehandOnly: true),

  /// Jeder für sich, möglichst wenig Punkte.
  trischaken('Trischaken', 1, negative: true, forehandOnly: true),

  /// Allein mit dem ganzen Talon; verloren zählt es doppelt.
  sechserdreier('Sechserdreier', 4, exchange: tarockTalon, forehandOnly: true),

  /// Allein genau einen Stich machen.
  piccolo('Piccolo', 2, solo: true, negative: true, goal: 1),

  /// Allein keinen Stich machen.
  bettler('Bettler', 2, solo: true, negative: true, goal: 0),

  /// Ein Rufer ohne Talon.
  solorufer('Solorufer', 2, calls: true, solo: true),

  /// Allein mit einer Hälfte des Talons.
  dreier('Dreier', 4, exchange: tarockHalf),

  /// Allein ohne Talon, und Tarock sticht die Farben nicht.
  farbensolo('Farbensolo', 5, solo: true, suitsOnly: true),

  /// Wie [piccolo], aber ab dem zweiten Stich liegen alle Hände offen.
  piccoloOuvert(
    'Piccolo ouvert',
    6,
    solo: true,
    negative: true,
    goal: 1,
    open: true,
  ),

  /// Wie [bettler], aber ab dem zweiten Stich liegen alle Hände offen.
  bettlerOuvert(
    'Bettler ouvert',
    7,
    solo: true,
    negative: true,
    goal: 0,
    open: true,
  ),

  /// Allein ohne Talon.
  solodreier('Solodreier', 8, solo: true);

  const TarockContract(
    this.label,
    this.value, {
    this.calls = false,
    this.exchange = 0,
    this.forehandOnly = false,
    this.solo = false,
    this.negative = false,
    this.goal,
    this.open = false,
    this.suitsOnly = false,
  });

  /// Die Spiele heißen in allen Sprachen gleich.
  final String label;

  /// Punkte, die jeder Gegner zahlt oder bekommt.
  final int value;

  /// Ob ein König gerufen wird.
  final bool calls;

  /// So viele Karten kommen aus dem Talon und werden wieder verlegt.
  final int exchange;

  /// Nur die Vorhand darf es spielen, und nur, wenn alle anderen passen.
  final bool forehandOnly;

  /// Ohne Talon. Prämien zählen dann doppelt.
  final bool solo;

  /// Es gilt Stichzwang, und der Pagat bleibt bis zuletzt.
  final bool negative;

  /// So viele Stiche muss der Spieler genau machen; `null`, wenn die
  /// Kartenpunkte zählen.
  final int? goal;

  /// Ob alle ihre Karten auflegen, sobald die erste zum zweiten Stich liegt.
  final bool open;

  /// Tarock sticht die Farben nicht und darf erst angespielt werden, wenn man
  /// sonst nichts mehr hat.
  final bool suitsOnly;

  /// Ob es einen Spieler gibt, gegen den die anderen spielen. Beim Trischaken
  /// spielt jeder für sich.
  bool get hasDeclarer => this != trischaken;

  /// Wenn es um Stiche geht, spielt der Spieler aus, sonst die Vorhand.
  bool get declarerLeads => goal != null;

  /// Ob das Spiel mit [tricks] Stichen des Spielers schon verloren ist.
  bool isLostWith(int tricks) => goal != null && tricks > goal!;

  /// Punkte je Gegner, wenn das Spiel verloren geht.
  int get lostValue => this == sechserdreier ? 2 * value : value;
}

/// Prämien, die man auch ohne Ansage bekommt.
enum TarockBonus {
  trull(1),
  kings(1),
  kingUltimo(1),
  pagat(1),
  uhu(2),
  kakadu(3),
  quapil(4),

  /// Alle Stiche. Zählt das Vierfache des Spiels.
  valat(0);

  const TarockBonus(this.value);
  final int value;

  String get label => switch (this) {
        trull => 'Trull',
        kings => tr('Vier Könige', 'Four kings'),
        kingUltimo => tr('König ultimo', 'King ultimo'),
        pagat => 'Pagat ultimo',
        uhu => 'Uhu',
        kakadu => 'Kakadu',
        quapil => 'Quapil',
        valat => 'Valat',
      };

  /// Die vier Vögel. Der Pagat muss den letzten Stich machen, der Uhu (II) den
  /// vorletzten und so weiter.
  static const birds = [pagat, uhu, kakadu, quapil];
}

/// Drittelpunkte von [cards], siehe [tarockNeeded].
int tarockThirds(Iterable<TarockCard> cards) =>
    cards.fold(0, (sum, c) => sum + 3 * c.points - 2);

/// Ganze Punkte zum Anzeigen: Ein Drittel fällt weg, zwei werden aufgerundet.
int tarockPoints(int thirds) => (thirds + 1) ~/ 3;

/// Ob [card] die bisher beste Karte [best] sticht.
bool tarockBeats(TarockCard card, TarockCard best, {bool suitsOnly = false}) =>
    card.suit == best.suit
        ? card.strength > best.strength
        : card.isTarock && !suitsOnly;

/// Index der Karte, die den [trick] gerade gewinnt. Liegen Pagat, Mond und
/// Sküs beisammen, sticht der Pagat (Kaiserstich). Mit [suitsOnly] sticht Tarock
/// nur, wenn es angespielt ist.
int tarockWinner(List<TarockCard> trick, {bool suitsOnly = false}) {
  if (trick.where((c) => c.isTrull).length == 3 &&
      (!suitsOnly || trick.first.isTarock)) {
    return trick.indexWhere((c) => c.isPagat);
  }
  var best = 0;
  for (var i = 1; i < trick.length; i++) {
    if (tarockBeats(trick[i], trick[best], suitsOnly: suitsOnly)) best = i;
  }
  return best;
}

/// Erlaubte Karten: Farbe bedienen, sonst Tarock, sonst beliebig. Bei einem
/// negativen Spiel muss man außerdem stechen, wenn es geht, und den Pagat als
/// letztes Tarock behalten. Beim Farbensolo spielt man Tarock erst an, wenn
/// keine Farbe mehr da ist.
List<TarockCard> tarockLegal(
  List<TarockCard> hand,
  List<TarockCard> trick,
  TarockContract contract,
) {
  var cards = hand;
  if (trick.isNotEmpty) {
    for (final suit in [trick.first.suit, Suit.none]) {
      final same = [
        for (final c in hand)
          if (c.suit == suit) c,
      ];
      if (same.isEmpty) continue;
      cards = same;
      break;
    }
  } else if (contract.suitsOnly && !hand.every((c) => c.isTarock)) {
    return [
      for (final c in hand)
        if (!c.isTarock) c,
    ];
  }
  if (!contract.negative) return List.of(cards);
  if (hand.where((c) => c.isTarock).length > 1) {
    cards = [
      for (final c in cards)
        if (!c.isPagat) c,
    ];
  }
  if (trick.isEmpty) return List.of(cards);
  final best = trick[tarockWinner(trick)];
  final beating = [
    for (final c in cards)
      if (tarockBeats(c, best)) c,
  ];
  return beating.isEmpty ? List.of(cards) : beating;
}

/// Was von [hand] verlegt werden darf, wenn [count] Karten wegmüssen: keine
/// Könige und keine Trull, andere Tarock nur, wenn die Farben nicht reichen.
List<TarockCard> tarockDiscardable(List<TarockCard> hand, int count) {
  final plain = [
    for (final c in hand)
      if (!c.isTarock && !c.isKing) c,
  ];
  if (plain.length >= count) return plain;
  return [
    for (final c in hand)
      if (c.isTarock && !c.isTrull) c,
    ...plain,
  ];
}

/// Warum [cards] so nicht verlegt werden dürfen; `null`, wenn es geht.
String? tarockDiscardError(
  List<TarockCard> hand,
  List<TarockCard> cards,
  int count,
) {
  if (cards.toSet().length != count || cards.length != count) {
    return 'Genau $count Karten verlegen';
  }
  final allowed = tarockDiscardable(hand, count);
  if (!cards.every(allowed.contains)) {
    return 'Könige und Trull darf man nicht verlegen, Tarock nur zur Not';
  }
  final tarocks = cards.where((c) => c.isTarock).length;
  final plain = allowed.where((c) => !c.isTarock).length;
  if (tarocks > 0 && count - tarocks < plain) {
    return 'Zuerst alle Farbkarten verlegen';
  }
  return null;
}
