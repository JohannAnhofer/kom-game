import 'dart:async';
import 'dart:collection';

import 'package:card_core/card_core.dart';
import 'package:flutter/foundation.dart';

/// Karten, die ein Spieler zusammen auf den Tisch gelegt hat.
class TablePlay {
  const TablePlay(this.id, this.player, this.cards);
  final int id;
  final int player;
  final List<Card> cards;
}

/// Was der Spieler gerade tun kann.
enum TableStage {
  /// Andere spielen oder eine Animation läuft.
  watching,
  yourTurn,

  /// Die anderen tauschen noch Karten.
  exchanging,

  /// Als Präsident oder Vize Karten zurückgeben.
  returnCards,

  /// Als Letzter oder Vorletzter sehen, was getauscht wurde.
  exchangeResult,
  roundOver,
  matchOver,
}

/// Ein Tisch, dessen Partie eine Tischleitung führt.
abstract interface class HostedTable implements CardTableController {
  /// Ein neuer Stand. Wirft [FormatException], wenn er unlesbar ist.
  void receive(Map<String, Object?> body);
}

/// Was jeder Kartentisch der Oberfläche bietet, unabhängig vom Spiel. Der
/// Mensch vor dem Gerät sitzt immer auf Platz 0.
///
/// Züge stehen sofort fest. Damit man ihnen folgen kann, werden sie als
/// Schritte nacheinander abgespielt; [pile] und [handSizes] zeigen immer den
/// schon abgespielten Stand.
abstract class CardTableController extends ChangeNotifier {
  CardTableController({required this.pace});

  static double normalPace() => 1;

  static const int human = 0;

  /// Faktor für alle Wartezeiten, 0 = ohne Wartezeit.
  final double Function() pace;

  TableStage stage = TableStage.watching;

  // Abgespielter Stand des Tisches.
  final List<TablePlay> pile = [];
  List<int> handSizes = const [];

  /// Wer gerade am Zug ist (hervorgehoben), sonst `null`.
  int? active;

  /// Der Stich wandert gerade zu diesem Spieler.
  int? sweepTo;

  /// Kurzer Hinweis über der Hand.
  String? message;

  /// Karten, die neu auf die Hand gekommen sind.
  Set<Card> freshCards = const {};

  /// Eigene Handkarten vor dem ersten Zug, bestimmt den Platz für die Hand.
  int dealtHandSize = 0;

  /// Vom Menschen ausgewählte Karten.
  final Set<Card> selected = {};

  final Queue<(Duration, VoidCallback)> _steps = Queue();
  Timer? _timer;
  int _nextPlayId = 0;

  @protected
  bool disposed = false;

  int get playerCount;
  int get roundNumber;
  List<Card> get hand;

  /// Die Hand in der Reihenfolge, in der sie gezeigt wird.
  List<Card> get sortedHand;

  /// Karten mit gleichem Schlüssel liegen auf der Hand beisammen.
  Object handGroup(Card card);

  /// Handkarten, die gerade gelegt werden dürfen.
  Set<Card> get playableCards;

  /// Ob ein Tipp auf die Hand gerade etwas bewirkt.
  bool get canSelect;

  String nameOf(int player);

  /// Zusatz unter dem Namen, z. B. wenn die Verbindung weg ist.
  String? noteOf(int player) => null;

  /// Tipp auf eine Handkarte.
  void toggle(Card card);

  void nextRound();

  // --- Abspielen -----------------------------------------------------------

  /// Räumt den Tisch für eine neue Runde ab.
  @protected
  @mustCallSuper
  void clearTable() {
    pile.clear();
    selected.clear();
    sweepTo = null;
    active = null;
    message = null;
    freshCards = const {};
  }

  /// Reiht einen Schritt ein: [show] ändert den Tisch, danach vergeht [ms].
  @protected
  void addStep(int ms, VoidCallback show) =>
      _steps.add((Duration(milliseconds: ms), show));

  @protected
  void addToPile(int player, List<Card> cards) {
    pile.add(TablePlay(_nextPlayId++, player, cards));
    handSizes[player] -= cards.length;
  }

  /// Spielt die eingereihten Schritte ab und ruft danach [onPlayedOut] auf.
  @protected
  void runSteps() {
    stage = TableStage.watching;
    notifyListeners();
    _runSteps();
  }

  /// Übernimmt die eingereihten Schritte ohne Animation, z. B. nach einer
  /// Neuverbindung.
  @protected
  void skipSteps() {
    while (_steps.isNotEmpty) {
      _steps.removeFirst().$2();
    }
    message = null;
  }

  /// Alles ist abgespielt: Wie geht es weiter?
  @protected
  void onPlayedOut();

  @protected
  Duration scaled(Duration d) => d * pace();

  void _runSteps() {
    if (disposed) return;
    if (_steps.isEmpty) {
      onPlayedOut();
      return;
    }
    final (wait, show) = _steps.removeFirst();
    show();
    notifyListeners();
    _timer = Timer(scaled(wait), _runSteps);
  }

  @override
  void dispose() {
    disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
