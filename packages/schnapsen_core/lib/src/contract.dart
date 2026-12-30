import 'package:card_core/card_core.dart';

import 'rules.dart';

/// So viele Punkte beenden eine Partie mit Ansagen (ein Bummerl).
const int contractTarget = 24;

/// Was ein Alleinspieler schaffen muss.
enum ContractGoal {
  /// 66 Augen oder der letzte Stich.
  normal,

  /// Keinen Stich machen.
  noTrick,

  /// 66 Augen in den ersten Stichen, ohne einen abzugeben.
  quick,

  /// Alle Stiche machen.
  allTricks,
}

/// Wer etwas ansagen darf.
enum ContractBidder { anyone, caller, others }

/// Die Spiele zu dritt und zu viert, nach Wert geordnet.
enum Contract {
  normal('Normales Spiel', 0, ContractGoal.normal, ContractBidder.caller),
  bettler('Bettler', 4, ContractGoal.noTrick, ContractBidder.anyone,
      trumps: false),
  schnapser('Schnapser', 6, ContractGoal.quick, ContractBidder.caller),
  zehnergang('Zehnergang', 8, ContractGoal.allTricks, ContractBidder.anyone,
      trumps: false),
  gang('Gang', 9, ContractGoal.allTricks, ContractBidder.anyone, trumps: false),
  bauernschnapser(
      'Bauernschnapser', 12, ContractGoal.allTricks, ContractBidder.caller),
  kontraschnapser(
      'Kontraschnapser', 12, ContractGoal.quick, ContractBidder.others),
  farbenringerl(
      'Farbenringerl', 18, ContractGoal.allTricks, ContractBidder.anyone,
      trumps: false, wholeSuit: true),
  kontrabauernschnapser('Kontrabauernschnapser', 24, ContractGoal.allTricks,
      ContractBidder.others),
  trumpfringerl(
      'Trumpfringerl', 24, ContractGoal.allTricks, ContractBidder.caller,
      wholeSuit: true);

  const Contract(
    this._name,
    this.points,
    this.goal,
    this.bidder, {
    this.trumps = true,
    this.wholeSuit = false,
  });

  /// Die Spiele heißen auch auf Englisch so, übersetzt kennt sie niemand.
  String get label => this == normal ? tr(_name, 'Normal game') : _name;
  final String _name;

  /// Wert für Sieg und Niederlage; beim normalen Spiel zählt der Verlauf.
  final int points;
  final ContractGoal goal;
  final ContractBidder bidder;

  /// Die Farbe des Rufers ist Trumpf, und er spielt an. Sonst gibt es keinen
  /// Trumpf, und der Alleinspieler spielt an.
  final bool trumps;

  /// Braucht beim Ansagen alle fünf Karten einer Farbe.
  final bool wholeSuit;

  /// Die gewöhnliche Ansage dieses Spiels.
  ContractCall get plain => ContractCall(this);

  /// Dieses Spiel ohne Talon.
  ContractCall get fromHand => ContractCall(this, fromHand: true);

  /// Der Bettler wird offen gespielt: Jeder legt seine Karten in eine Reihe vor
  /// sich, und dort bleiben sie bis zum Ende der Runde liegen.
  bool get open => goal == ContractGoal.noTrick;

  /// Ob der Alleinspieler seine Karten auflegen darf: nur bei einem angesagten
  /// Spiel, das mehr wert ist als ein Bettler.
  bool get canLayDown => points > bettler.points;

  bool get melds => goal == ContractGoal.normal || goal == ContractGoal.quick;

  /// Stärke eines Rangs. Beim Zehnergang ist das Ass die niedrigste Karte.
  int strength(Rank rank) {
    final s = schnapsenStrength(rank);
    return this == zehnergang ? (s + 1) % 5 : s;
  }

  bool beats(Card card, Card best, Suit? trump) => card.suit == best.suit
      ? strength(card.rank) > strength(best.rank)
      : trumps && card.suit == trump;

  /// Index der Karte, die den [trick] gerade gewinnt.
  int winner(List<Card> trick, Suit? trump) {
    var best = 0;
    for (var i = 1; i < trick.length; i++) {
      if (beats(trick[i], trick[best], trump)) best = i;
    }
    return best;
  }

  /// Erlaubte Karten. Farb- und Stichzwang gelten vom ersten Stich an: in der
  /// Farbe stechen, bedienen, übertrumpfen, trumpfen, abwerfen.
  List<Card> legal(List<Card> hand, List<Card> trick, Suit? trump) {
    if (trick.isEmpty) return List.of(hand);
    final best = trick[winner(trick, trump)];
    final same = hand.where((c) => c.suit == trick.first.suit);
    final trumpCards = hand.where((c) => trumps && c.suit == trump);
    for (final choice in [
      same.where((c) => beats(c, best, trump)),
      same,
      trumpCards.where((c) => beats(c, best, trump)),
      trumpCards,
    ]) {
      if (choice.isNotEmpty) return choice.toList();
    }
    return List.of(hand);
  }

  /// Ob ein Spieler mit [hand] dieses Spiel ansagen darf. [withCaller] gilt für
  /// den Rufer und zu viert auch für seinen Partner.
  bool allowedFor(
    List<Card> hand, {
    required bool withCaller,
    required Suit trump,
  }) {
    if (this == normal) return false;
    if (bidder == ContractBidder.caller && !withCaller) return false;
    if (bidder == ContractBidder.others && withCaller) return false;
    if (!wholeSuit) return true;
    return ringSuit(hand, trump) != null;
  }

  /// Die Farbe, von der [hand] für ein Ringerl alle Karten hat.
  Suit? ringSuit(List<Card> hand, Suit trump) => hand
      .map((c) => c.suit)
      .where((s) => (s == trump) == trumps)
      .where((s) => hand.where((c) => c.suit == s).length == 5)
      .firstOrNull;
}

/// Eine Ansage: ein Spiel, zu dritt auf Wunsch von der Hand. Dann bleibt der
/// Talon liegen, und das Spiel ist einen Punkt mehr wert.
class ContractCall {
  const ContractCall(this.contract, {this.fromHand = false});

  final Contract contract;
  final bool fromHand;

  int get bonus => fromHand ? 1 : 0;

  /// Bestimmt die Reihenfolge der Ansagen.
  int get value => contract.points + bonus;

  String get label => fromHand
      ? tr('${contract.label} ohne Talon', '${contract.label} without talon')
      : contract.label;

  @override
  bool operator ==(Object other) =>
      other is ContractCall &&
      other.contract == contract &&
      other.fromHand == fromHand;

  @override
  int get hashCode => Object.hash(contract, fromHand);

  @override
  String toString() => label;
}
