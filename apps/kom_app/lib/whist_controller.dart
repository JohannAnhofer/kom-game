import 'dart:collection';

import 'package:whist_core/whist_core.dart';

import 'card_table_controller.dart';

String suitName(Suit suit) => switch (suit) {
  Suit.clubs => 'Kreuz',
  Suit.spades => 'Pik',
  Suit.hearts => 'Herz',
  Suit.diamonds => 'Karo',
  Suit.none => '',
};

/// Ein Tisch mit Whist. Die Partie führt immer eine Tischleitung, auf diesem
/// Gerät oder bei einem Gastgeber im WLAN; hier werden ihre Stände
/// nacheinander abgespielt und die eigenen Züge verschickt.
class WhistController extends CardTableController implements HostedTable {
  WhistController({
    required WhistSnapshot first,
    required this.send,
    this.onNextRound,
    this.onRoundEnd,
    super.pace = CardTableController.normalPace,
  }) {
    _received = first;
    _shown = first;
    _update(first);
  }

  static const int human = CardTableController.human;
  static const int partner = 2;

  final void Function(PlayerMessage) send;

  /// Startet die nächste Runde; nur beim Gastgeber gesetzt.
  final void Function()? onNextRound;

  /// Wird aufgerufen, sobald das Ende einer Runde zu sehen ist. Kommt dabei
  /// noch ein neuer Stand, auch mehrmals.
  final void Function(WhistSnapshot table)? onRoundEnd;

  /// Der neueste Stand, der schon in Arbeit ist.
  late WhistSnapshot _received;

  /// Der neueste fertig abgespielte Stand. Punkte kommen von hier, damit sie
  /// nichts verraten, was noch nicht zu sehen war.
  late WhistSnapshot _shown;

  final Queue<WhistSnapshot> _waiting = Queue();
  bool _busy = false;
  int? _round;
  int _seenEvents = 0;

  /// Verbindungsstand der Plätze, gilt sofort.
  List<SeatInfo> _seats = const [];

  /// Abgespielte Stiche des eigenen und des gegnerischen Paars.
  final List<int> tricks = [0, 0];

  /// Der Geber hat die offene Trumpfkarte auf die Hand genommen.
  bool trumpTaken = false;

  WhistRules get rules => _shown.rules;

  /// Punkte des eigenen und des gegnerischen Paars.
  List<int> get scores => _shown.scores;

  Card get trumpCard => _received.trumpCard;
  Suit get trump => trumpCard.suit;
  int get dealer => _received.dealer;

  @override
  int get playerCount => whistPlayers;

  @override
  int get roundNumber => _received.roundNumber;

  @override
  List<Card> get hand => _received.hand;

  @override
  List<Card> get sortedHand => whistSorted(hand);

  @override
  Object handGroup(Card card) => card.suit;

  @override
  Set<Card> get playableCards =>
      stage == TableStage.yourTurn ? _received.legalCards.toSet() : const {};

  @override
  bool get canSelect => stage == TableStage.yourTurn;

  /// Die Farbe, die zu bedienen ist; `null` beim Anspielen.
  Suit? get led => pile.firstOrNull?.cards.single.suit;

  /// Die Karte, die den Stich gerade gewinnt.
  TablePlay? get winning => pile.isEmpty
      ? null
      : pile[whistWinner([for (final p in pile) p.cards.single], trump)];

  @override
  String nameOf(int player) => player == human ? 'Du' : _seats[player].name;

  @override
  String? noteOf(int player) => switch (_seats[player].status) {
    SeatStatus.away => 'offline',
    SeatStatus.replaced => 'KI spielt',
    SeatStatus.present || SeatStatus.bot => null,
  };

  @override
  bool isBot(int player) => _seats[player].status == SeatStatus.bot;

  /// Zu sehen ist der Spruch erst, wenn die Tischleitung ihn an alle schickt.
  @override
  void taunt(Taunt taunt) => send(TauntMessage(taunt));

  /// Der erste Tipp wählt eine Karte, der zweite legt sie.
  @override
  void toggle(Card card) {
    if (!playableCards.contains(card)) return;
    if (selected.contains(card)) {
      playSelected();
      return;
    }
    selected
      ..clear()
      ..add(card);
    notifyListeners();
  }

  void playSelected() {
    if (stage != TableStage.yourTurn || selected.isEmpty) return;
    final card = selected.single;
    selected.clear();
    // Bis zur Antwort der Tischleitung ist kein zweiter Zug möglich.
    stage = TableStage.watching;
    notifyListeners();
    send(
      WhistPlayMessage((_received.roundNumber, _received.events.length), card),
    );
  }

  @override
  void nextRound() {
    if (stage == TableStage.roundOver) onNextRound?.call();
  }

  @override
  void receive(Map<String, Object?> body) =>
      _update(WhistSnapshot.fromJson(body));

  void _update(WhistSnapshot table) {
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
    if (table.roundNumber != _round) _beginRound(table);
    table.events.skip(_seenEvents).forEach(_enqueue);
    _seenEvents = table.events.length;
    runSteps();
  }

  void _beginRound(WhistSnapshot table) {
    final joinedMidRound = _round == null && table.events.isNotEmpty;
    _round = table.roundNumber;
    clearTable();
    _shown = table;
    _seenEvents = 0;
    tricks.fillRange(0, 2, 0);
    trumpTaken = false;
    beginTalk(table.roundNumber);
    dealtHandSize = whistTricks;
    handSizes = List.filled(whistPlayers, whistTricks);
    if (joinedMidRound) {
      table.events.forEach(_enqueue);
      skipSteps();
      _seenEvents = table.events.length;
      return;
    }
    active = (table.dealer + 1) % whistPlayers;
    message = table.dealer == human
        ? 'Du gibst, ${suitName(trump)} ist Trumpf'
        : '${nameOf(table.dealer)} gibt, ${suitName(trump)} ist Trumpf';
    addStep(700, () {});
  }

  void _enqueue(WhistEvent event) {
    final p = event.player;
    switch (event) {
      case WhistPlayed(:final card):
        addStep(whistPlayTime.inMilliseconds, () {
          active = p;
          message = null;
          if (p == _received.dealer) trumpTaken = true;
          addToPile(p, [card]);
          _remarkOnCard(p, card);
        });
      case WhistTrickWon():
        addStep(800, () {
          active = null;
          tricks[p % 2]++;
          message = switch (p) {
            human => 'Dein Stich',
            partner => 'Stich für euch durch ${nameOf(p)}',
            _ => 'Stich für ${nameOf(p)}',
          };
          _remarkOnTrick(p);
        });
        addStep(480, () => sweepTo = p);
        addStep(120, () {
          pile.clear();
          sweepTo = null;
          message = null;
        });
    }
  }

  void _remarkOnCard(int p, Card card) {
    notePlay([card]);
    if (led != trump && card.suit == trump && winning!.player == p) {
      remark(TauntOccasion.trumped, [p]);
    }
  }

  void _remarkOnTrick(int p) {
    final partner = (p + 2) % whistPlayers;
    if (tricks[p % 2] == whistTricks ~/ 2 + 1) {
      remark(TauntOccasion.roundWon, [p, partner]);
      remark(TauntOccasion.roundLost, othersThan(p).where((o) => o != partner));
    } else {
      remark(TauntOccasion.trickWon, [p]);
      remark(TauntOccasion.partnerTrick, [partner]);
    }
  }

  @override
  void onPlayedOut() {
    final table = _received;
    _shown = table;
    _busy = false;
    if (_waiting.isNotEmpty) {
      _next();
      return;
    }
    switch (table.phase) {
      case WhistPhase.playing:
        active = table.toMove;
        final yours = active == human;
        stage = yours ? TableStage.yourTurn : TableStage.watching;
        if (table.events.isNotEmpty) message = null;
      case WhistPhase.roundOver || WhistPhase.matchOver:
        final over = table.phase == WhistPhase.matchOver;
        stage = over ? TableStage.matchOver : TableStage.roundOver;
        active = null;
        message = null;
        onRoundEnd?.call(table);
    }
    notifyListeners();
  }
}
