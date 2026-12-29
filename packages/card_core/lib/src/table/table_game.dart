import 'dart:math';

import 'protocol.dart';

/// Ein Spiel mit seinen Regeln, wie es die Tischleitung braucht.
abstract class TableGame {
  const TableGame();

  /// Kennung in den Nachrichten; darf sich nie ändern.
  String get id;

  int get minSize;
  int get maxSize;

  /// Je zwei gegenüberliegende Plätze spielen zusammen.
  bool get hasPartners => false;

  /// Die Regeln der Partie für den Warteraum.
  Map<String, Object?> get rules;

  /// Dasselbe Spiel, passend eingestellt für [size] Plätze.
  TableGame resized(int size) => this;

  TableMatch begin(int size, Random random);
}

/// Eine laufende Partie aus Sicht der Tischleitung. Kennt alle Karten.
abstract class TableMatch {
  /// Teilt für die nächste Runde aus.
  void nextRound();

  /// Die Runde ist vorbei, es folgt aber noch eine.
  bool get isRoundOver;

  /// Die ganze Partie ist vorbei.
  bool get isOver;

  /// Zeitpunkt, auf den sich gültige Züge gerade beziehen.
  MoveTime get time;

  /// Plätze, auf die der Tisch gerade wartet.
  Iterable<int> get awaited;

  /// Der Platz, der regulär am Zug ist; `null` zwischen den Runden und in
  /// Phasen, die [settle] für die KI erledigt.
  int? get toMove;

  /// Führt einen Zug von [seat] aus. Bei unerlaubten Zügen wirft es
  /// [IllegalMoveException], [ArgumentError] oder [StateError] und ändert
  /// nichts.
  void move(int seat, MoveMessage message);

  /// Erledigt nach jeder Änderung, was ohne Bedenkzeit geschieht, z. B. das
  /// Auswerten der Runde.
  void settle(bool Function(int seat) isBot) {}

  /// Zeit, die Geräte zum Abspielen der Ereignisse ab Nummer [from] brauchen.
  Duration displayTime(int from);

  /// So viel länger wartet die KI mit ihrem Zug, damit ihr ein Mensch
  /// zuvorkommen kann.
  Duration hesitation(bool Function(int seat) isBot) => Duration.zero;

  /// Berechnet den Zug der KI für [seat]; das Ergebnis führt ihn aus.
  Future<void Function()> think(int seat);

  /// Was [seat] von der Partie sehen darf. [seats] ist nicht gedreht. Der Platz
  /// hinter dem letzten gehört dem Zuschauer: Er sieht nur, was alle sehen, und
  /// auch für ihn ist nichts gedreht.
  Map<String, Object?> view(int seat, List<SeatInfo> seats);
}

/// Fehler bei einem unerlaubten Zug.
class IllegalMoveException implements Exception {
  IllegalMoveException(this.message);
  final String message;
  @override
  String toString() => 'IllegalMoveException: $message';
}
