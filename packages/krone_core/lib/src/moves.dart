import 'package:card_core/card_core.dart';

import 'match.dart';
import 'round.dart';

/// Ein Zug in Kingsrush.
sealed class KroneMove {
  const KroneMove();

  /// Führt den Zug von Platz [seat] in [match] aus.
  void applyTo(KroneMatch match, int seat);

  /// Dasselbe ohne Partie, zum Vorausdenken.
  void tryOn(KroneRound round, int seat);
}

/// Karten legen. Mit Fähigkeiten können dieselben Karten Verschiedenes
/// bedeuten, darum gehören Höhe und Anzahl dazu.
class KronePlay extends KroneMove {
  const KronePlay(
    this.cards, {
    required this.rank,
    required this.size,
    this.copied,
    this.mimicked,
    this.used = const {},
    this.items = const [],
    this.belts = 0,
    this.sense,
  });

  /// [cards] ohne Fähigkeiten: gleiche Höhe, jede zählt einfach.
  KronePlay.plain(List<Card> cards)
      : this(cards, rank: cards.first.rank, size: cards.length);

  final List<Card> cards;

  /// Als diese Höhe zählen sie.
  final Rank rank;

  /// Als so viele Karten zählen sie.
  final int size;

  /// Als diese Karte wird der Gestaltwandler gelegt.
  final Card? copied;

  /// Die Fähigkeit dieser Karte nutzt der Doppelgänger.
  final Card? mimicked;

  /// Karten, die ihre Fähigkeit schon für Höhe und Anzahl brauchen. Steht nur
  /// in Vorschlägen und gehört nicht zum Zug.
  final Set<Card> used;

  /// Zauberspiegel und Kraftgürtel, die mithelfen, bei zwei Malen doppelt. Auch
  /// das steht nur in Vorschlägen.
  final List<Card> items;

  /// Die letzten so vielen der [items] helfen als Kraftgürtel, die davor als
  /// Zauberspiegel. Der Gelehrte kann beides zugleich sein.
  final int belts;

  /// Der Siebte Sinn, wenn er mithilft. Auch das steht nur in Vorschlägen.
  final Card? sense;

  /// Ob dieselben Karten dasselbe bedeuten.
  bool means(KronePlay other) =>
      rank == other.rank &&
      size == other.size &&
      copied == other.copied &&
      mimicked == other.mimicked;

  @override
  void applyTo(KroneMatch match, int seat) => match.play(seat, this);

  @override
  void tryOn(KroneRound round, int seat) => round.play(seat, this);

  @override
  String toString() => '$cards als $size × ${rank.label}'
      '${copied == null ? '' : ' (Gestalt: $copied)'}'
      '${mimicked == null ? '' : ' (wie $mimicked)'}';
}

class KronePass extends KroneMove {
  const KronePass();

  @override
  void applyTo(KroneMatch match, int seat) => match.pass(seat);

  @override
  void tryOn(KroneRound round, int seat) => round.pass(seat);
}

/// Alle Karten der Höhe [rank] als Almosen geben.
class KroneGiveAlms extends KroneMove {
  const KroneGiveAlms(this.rank);
  final Rank rank;

  @override
  void applyTo(KroneMatch match, int seat) => match.giveAlms(seat, rank);

  @override
  void tryOn(KroneRound round, int seat) => round.giveAlms(seat, rank);
}

/// Antwort auf eine `KroneQuestion`: die Nummern der gewählten Möglichkeiten.
/// Ohne Auswahl bleibt die Fähigkeit ungenutzt.
class KroneAnswer extends KroneMove {
  const KroneAnswer(this.choices);
  final List<int> choices;

  @override
  void applyTo(KroneMatch match, int seat) => match.answer(seat, choices);

  @override
  void tryOn(KroneRound round, int seat) => round.answer(seat, choices);
}
