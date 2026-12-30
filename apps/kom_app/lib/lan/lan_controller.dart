import 'dart:collection';
import 'dart:math';

import 'package:praesident_core/praesident_core.dart';

import '../table_controller.dart';

/// Eine Partie, die ein Gastgeber leitet: Dieses Gerät zeigt die empfangenen
/// Stände nacheinander an und schickt die eigenen Züge.
class LanController extends TableController implements HostedTable {
  LanController({
    required TableSnapshot first,
    required this.send,
    this.onNextRound,
    required double Function() pace,
    super.quickSelect = TableController.always,
    super.watching,
  }) : super(
         // Langsamer als der Gastgeber darf die Anzeige nicht laufen, sonst
         // hinkt sie immer weiter hinterher.
         pace: (() => min(1, pace())),
       ) {
    _received = first;
    _shown = first;
    update(first);
  }

  final void Function(PlayerMessage) send;

  /// Startet die nächste Runde; nur beim Gastgeber gesetzt.
  final void Function()? onNextRound;

  /// Der neueste Stand, der schon in Arbeit ist.
  late TableSnapshot _received;

  /// Der neueste fertig abgespielte Stand. Punkte und Platzierungen kommen
  /// von hier, damit sie nichts verraten, was noch nicht zu sehen war.
  late TableSnapshot _shown;

  final Queue<TableSnapshot> _waiting = Queue();
  bool _busy = false;
  int? _round;
  int _seenEvents = 0;
  bool _leaderAnnounced = false;
  bool _exchangeConfirmed = false;

  /// Verbindungsstand der Plätze, gilt sofort.
  List<SeatInfo> _seats = const [];

  @override
  RuleSettings get rules => _shown.rules;

  @override
  int get playerCount => _shown.seats.length;

  @override
  int get roundNumber => _shown.roundNumber;

  @override
  List<int> get scores => _shown.scores;

  @override
  List<int>? get lastFinishOrder => _shown.lastFinishOrder;

  @override
  List<Card> get hand => _received.hand;

  @override
  ExchangeView? get exchange => _received.exchange;

  @override
  Combination? get currentCombination => _received.current;

  @override
  List<Combination> get legalPlays => _received.legalPlays;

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

  @override
  void receive(Map<String, Object?> body) =>
      update(parseMessage(() => TableSnapshot.fromJson(body)));

  /// Ein neuer Stand vom Gastgeber.
  void update(TableSnapshot table) {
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
    _received = table;
    _busy = true;
    if (table.roundNumber != _round) {
      _beginRound(table);
    }
    if (table.phase == MatchPhase.exchange) {
      _settle();
      return;
    }
    if (_showsExchangeResult(table)) return;
    if (!_leaderAnnounced) {
      _leaderAnnounced = true;
      freshCards = const {};
      _syncHandSizes(table);
      final leader = table.events.firstOrNull?.player ?? table.toMove;
      if (leader != null) announceLeader(leader);
    }
    final fresh = table.events.skip(_seenEvents).toList();
    _seenEvents = table.events.length;
    playBack(fresh);
  }

  void _beginRound(TableSnapshot table) {
    final joinedMidRound = _round == null && table.events.isNotEmpty;
    _round = table.roundNumber;
    beginTalk(table.roundNumber);
    clearTable();
    _shown = table;
    _seenEvents = 0;
    _leaderAnnounced = joinedMidRound;
    _exchangeConfirmed = joinedMidRound;
    _syncHandSizes(table);
    if (joinedMidRound) {
      skipThrough(table.events);
      _seenEvents = table.events.length;
    }
  }

  /// Kartenzahlen vor dem ersten der [TableSnapshot.events].
  void _syncHandSizes(TableSnapshot table) {
    final sizes = List.of(table.handSizes);
    for (final e in table.events) {
      if (e is PlayedEvent) sizes[e.player] += e.combination.size;
    }
    handSizes = sizes;
    dealtHandSize = watching ? 0 : sizes[human];
  }

  /// Wer abgeben musste, sieht zuerst in Ruhe, was er dafür bekommen hat.
  bool _showsExchangeResult(TableSnapshot table) {
    final ex = table.exchange;
    if (_exchangeConfirmed ||
        ex == null ||
        ex.from != human ||
        ex.returned == null) {
      return false;
    }
    _syncHandSizes(table);
    freshCards = ex.returned!.toSet();
    stage = TableStage.exchangeResult;
    message = null;
    notifyListeners();
    return true;
  }

  @override
  void confirmExchange() {
    if (stage != TableStage.exchangeResult) return;
    _exchangeConfirmed = true;
    freshCards = const {};
    // Der zurückgehaltene Stand ist jetzt an der Reihe.
    _waiting.addFirst(_received);
    _next();
  }

  @override
  void onPlayedOut() => _settle();

  /// Der Stand ist fertig angezeigt.
  void _settle() {
    final table = _received;
    _shown = table;
    if (table.phase == MatchPhase.exchange && _showsExchangeResult(table)) {
      return;
    }
    _busy = false;
    if (_waiting.isNotEmpty) {
      _next();
      return;
    }
    switch (table.phase) {
      case MatchPhase.exchange:
        _showExchange(table);
      case MatchPhase.playing:
        active = table.toMove;
        final yours = active == human;
        stage = yours ? TableStage.yourTurn : TableStage.watching;
        if (yours || table.events.isNotEmpty) message = null;
      case MatchPhase.roundOver || MatchPhase.matchOver:
        stage = table.phase == MatchPhase.matchOver
            ? TableStage.matchOver
            : TableStage.roundOver;
        active = null;
        message = null;
    }
    notifyListeners();
  }

  void _showExchange(TableSnapshot table) {
    _syncHandSizes(table);
    if (table.returning.contains(human)) {
      stage = TableStage.returnCards;
      freshCards = table.exchange!.forced.toSet();
      message = null;
      return;
    }
    stage = TableStage.exchanging;
    freshCards = const {};
    final names = table.returning.map(nameOf).join(tr(' und ', ' and '));
    message = table.returning.length == 1
        ? tr('$names sucht noch Karten aus', '$names is still choosing cards')
        : tr(
            '$names suchen noch Karten aus',
            '$names are still choosing cards',
          );
  }

  MoveTime get _at => (_received.roundNumber, _received.events.length);

  List<int> _ids(List<Card> cards) => [for (final c in cards) c.id];

  /// Bis zur Antwort des Gastgebers ist kein zweiter Zug möglich.
  void _submit(PlayerMessage message) {
    stage = TableStage.watching;
    notifyListeners();
    send(message);
  }

  @override
  void submitPlay(List<Card> cards) => _submit(PlayMessage(_at, _ids(cards)));

  @override
  void submitPass() => _submit(PassMessage(_at));

  @override
  void submitReturn(List<Card> cards) =>
      _submit(ReturnMessage(_at, _ids(cards)));

  @override
  void nextRound() {
    if (stage == TableStage.roundOver) onNextRound?.call();
  }
}
