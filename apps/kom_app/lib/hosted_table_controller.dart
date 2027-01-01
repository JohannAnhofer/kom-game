import 'dart:collection';

import 'package:card_core/card_core.dart';
import 'package:flutter/foundation.dart';

import 'card_table_controller.dart';

/// Ein Tisch, dessen Partie immer eine Tischleitung führt, auf diesem Gerät
/// oder bei einem Gastgeber im WLAN. Hier werden ihre Stände [S] nacheinander
/// abgespielt und die eigenen Züge verschickt.
abstract class HostedTableController<
  S extends MatchSnapshot,
  C extends TableCard
>
    extends CardTableController<C> {
  HostedTableController({
    required S first,
    required this.send,
    this.onNextRound,
    this.onRoundEnd,
    super.pace = CardTableController.normalPace,
    super.quickSelect = CardTableController.always,
    super.watching,
  }) {
    received = first;
    shown = first;
    _update(first);
  }

  final void Function(PlayerMessage) send;

  /// Startet die nächste Runde; nur beim Gastgeber gesetzt.
  final void Function()? onNextRound;

  /// Wird aufgerufen, sobald das Ende einer Runde zu sehen ist. Kommt dabei
  /// noch ein neuer Stand, auch mehrmals.
  final void Function(MatchSnapshot table)? onRoundEnd;

  /// Der neueste Stand, der schon in Arbeit ist.
  @protected
  late S received;

  /// Der neueste fertig abgespielte Stand. Punkte kommen von hier, damit sie
  /// nichts verraten, was noch nicht zu sehen war.
  @protected
  late S shown;

  /// Der letzte Stand jeder fertigen Runde dieser Partie.
  final Map<int, S> _finished = {};

  /// Alle bisher miterlebten Runden, die laufende zuletzt. Sie enthält nur, was
  /// schon abgespielt ist.
  List<S> get playedRounds => [
    for (final MapEntry(:key, :value) in _finished.entries)
      if (key != shown.roundNumber) value,
    shown,
  ];

  final Queue<S> _waiting = Queue();
  bool _busy = false;

  /// Alles ist abgespielt, und seither ging kein eigener Zug hinaus.
  @protected
  bool get isUpToDate => !_busy && !_sent;
  bool _sent = false;
  int? _round;

  /// Der Anfang der Runde wurde schon angesagt.
  bool _introduced = false;

  /// Der Mensch hat bestätigt, was in dieser Runde vor dem Spielen kam.
  bool _confirmed = false;

  /// Die Karten sind schon ausgeteilt, auch wenn die Runde noch nicht läuft.
  bool _dealt = false;
  int _seenEvents = 0;

  /// Verbindungsstand der Plätze, gilt sofort.
  List<SeatInfo> _seats = const [];

  // --- Was das Spiel festlegt ----------------------------------------------

  /// Wirft [FormatException], wenn [body] nicht verständlich ist.
  @protected
  S parse(Map<String, Object?> body);

  /// Richtet den schon abgeräumten Tisch für eine neue Runde ein.
  @protected
  void setUpRound(S table);

  /// Ob erst noch etwas zu sehen ist, bis der Mensch es schließt, siehe
  /// [release]. Stellt es in diesem Fall gleich auf den Tisch.
  @protected
  bool holdsBack(S table) => false;

  /// Sagt an, wie die neue Runde beginnt, sobald alle Karten verteilt sind.
  /// Entfällt, wenn sie schon läuft.
  @protected
  void introduceRound(S table);

  /// Reiht die Schritte ein, die [event] zeigen.
  @protected
  void enqueue(covariant Object event);

  /// Ob die Runde in [table] schon läuft. Wer dann dazukommt, sieht sofort den
  /// jetzigen Stand statt des ganzen Verlaufs.
  @protected
  bool isUnderWay(S table) => table.events.isNotEmpty;

  /// Alles ist abgespielt: Ruft [awaitMove] oder [endRound] auf.
  @protected
  void settle(S table) {
    if (table.phase == MatchPhase.playing) {
      awaitMove(table.toMove);
      if (table.events.isNotEmpty) message = null;
    } else {
      endRound(matchOver: table.phase == MatchPhase.matchOver);
    }
  }

  // --- Gemeinsames ---------------------------------------------------------

  @override
  int get playerCount => _seats.length;

  @override
  int get roundNumber => received.roundNumber;

  @override
  String nameOf(int player) =>
      player == human ? tr('Du', 'You') : _seats[player].name;

  @override
  String? pictureOf(int player) => _seats[player].picture;

  @override
  String? noteOf(int player) => switch (_seats[player].status) {
    SeatStatus.away => 'offline',
    SeatStatus.replaced => tr('KI spielt', 'AI is playing'),
    SeatStatus.present || SeatStatus.bot => null,
  };

  @override
  bool isBot(int player) => _seats[player].status == SeatStatus.bot;

  /// Zu sehen ist der Spruch erst, wenn die Tischleitung ihn an alle schickt.
  @override
  void taunt(Taunt taunt) => send(TauntMessage(taunt));

  /// Der Zeitpunkt, auf den sich ein Zug gerade bezieht.
  @protected
  MoveTime get now => (received.roundNumber, received.events.length);

  /// Verschickt einen Zug. Bis zur Antwort der Tischleitung ist kein zweiter
  /// möglich.
  @protected
  void submit(MoveMessage Function(MoveTime at) move) {
    stage = TableStage.watching;
    _sent = true;
    notifyListeners();
    send(move(now));
  }

  @override
  void nextRound() {
    if (stage == TableStage.roundOver) onNextRound?.call();
  }

  void receive(Map<String, Object?> body) => _update(parse(body));

  void _update(S table) {
    _seats = table.seats;
    _waiting.add(table);
    if (_busy) {
      notifyListeners();
    } else {
      _next();
    }
  }

  void _next() {
    final table = _waiting.removeFirst();
    received = table;
    _busy = true;
    _sent = false;
    if (table.roundNumber != _round) _beginRound(table);
    if (!_confirmed && holdsBack(table)) {
      _dealt = true;
      notifyListeners();
      return;
    }
    if (table.phase == MatchPhase.exchange) {
      _dealt = true;
    } else if (!_introduced) {
      _introduced = true;
      introduceRound(table);
      addDealSteps(shuffle: !_dealt);
    }
    table.events.skip(_seenEvents).forEach(enqueue);
    _seenEvents = table.events.length;
    runSteps();
  }

  /// Schließt, was [holdsBack] gezeigt hat, und macht mit demselben Stand
  /// weiter.
  @protected
  void release() {
    _confirmed = true;
    freshCards = const {};
    _waiting.addFirst(received);
    _next();
  }

  void _beginRound(S table) {
    final joinedMidRound = _round == null && isUnderWay(table);
    _round = table.roundNumber;
    _introduced = _confirmed = joinedMidRound;
    _dealt = false;
    clearTable();
    shown = table;
    _seenEvents = 0;
    beginTalk(table.roundNumber);
    setUpRound(table);
    if (joinedMidRound) {
      table.events.forEach(enqueue);
      skipSteps();
      _seenEvents = table.events.length;
    }
  }

  @protected
  void awaitMove(int? player) {
    active = player;
    stage = player == human ? TableStage.yourTurn : TableStage.watching;
  }

  @protected
  void endRound({required bool matchOver}) {
    stage = matchOver ? TableStage.matchOver : TableStage.roundOver;
    active = null;
    message = null;
    _finished[received.roundNumber] = received;
    onRoundEnd?.call(received);
  }

  @override
  void onPlayedOut() {
    shown = received;
    _busy = false;
    if (_waiting.isNotEmpty) {
      _next();
      return;
    }
    settle(received);
    notifyListeners();
  }
}
