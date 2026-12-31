import 'dart:math';

import 'package:card_core/card_core.dart';

import 'rules.dart';

const int knockoutMinPlayers = 2;
const int knockoutMaxPlayers = 7;

/// Karten je Spieler in der ersten Runde. Danach wird es je Runde eine
/// weniger, nach so vielen Runden ist also spätestens Schluss.
const int knockoutFirstHand = 7;

/// Ein Ereignis beim Knock-out-Whist.
sealed class KnockoutEvent {
  const KnockoutEvent(this.player);
  final int player;
}

/// Hat den Trumpf bestimmt.
class KnockoutTrumpNamed extends KnockoutEvent {
  const KnockoutTrumpNamed(super.player, this.suit);
  final Suit suit;
}

class KnockoutPlayed extends KnockoutEvent {
  const KnockoutPlayed(super.player, this.card);
  final Card card;
}

/// Hebt die Gnadenkarte für einen späteren Stich auf.
class KnockoutHeld extends KnockoutEvent {
  const KnockoutHeld(super.player);
}

class KnockoutTrickWon extends KnockoutEvent {
  const KnockoutTrickWon(super.player);
}

/// Womit eine Runde beginnt. Das wissen alle am Tisch.
class KnockoutStart {
  const KnockoutStart({
    required this.handSize,
    required this.dealer,
    required this.handSizes,
    required this.graceUsed,
    this.turnUp,
    this.chooser,
    this.tied = const [],
  });

  /// Karten je Spieler, außer bei einer Gnadenkarte.
  final int handSize;
  final int dealer;

  /// Karten jedes Platzes: 0, wer schon draußen ist.
  final List<int> handSizes;

  /// Gnadenkarten sind schon vergeben. Wer jetzt keinen Stich macht, fliegt.
  final bool graceUsed;

  /// Die aufgedeckte Karte, die in der ersten Runde den Trumpf bestimmt.
  final Card? turnUp;

  /// Wer ab der zweiten Runde den Trumpf bestimmt.
  final int? chooser;

  /// Wer zuletzt gleich viele Stiche hatte, wenn das Los über [chooser]
  /// entschieden hat.
  final List<int> tied;

  int get players => handSizes.length;
  bool isIn(int player) => handSizes[player] > 0;

  /// Hat nur eine Gnadenkarte. In der letzten Runde hat jeder nur eine.
  bool hasGrace(int player) => handSize > 1 && handSizes[player] == 1;

  bool get isLast => handSize == 1;

  /// Der Nächste im Uhrzeigersinn nach [player], der noch dabei ist.
  int after(int player) {
    var p = (player + 1) % players;
    while (!isIn(p)) {
      p = (p + 1) % players;
    }
    return p;
  }

  /// Dieselbe Runde, gesehen von Platz [seat].
  KnockoutStart turned(int seat) {
    int t(int p) => (p - seat) % players;
    return KnockoutStart(
      handSize: handSize,
      dealer: t(dealer),
      handSizes: [
        for (var i = 0; i < players; i++) handSizes[(i + seat) % players],
      ],
      graceUsed: graceUsed,
      turnUp: turnUp,
      chooser: chooser == null ? null : t(chooser!),
      tied: [for (final p in tied) t(p)],
    );
  }
}

/// Der offene Stand einer Runde: alles, was jeder sieht. Entsteht aus den
/// Ereignissen, auf jedem Gerät gleich.
class KnockoutBoard {
  KnockoutBoard(this.start)
      : trump = start.turnUp?.suit,
        cardsLeft = List.of(start.handSizes),
        tricks = List.filled(start.players, 0),
        _leader = start.after(start.dealer);

  /// Der Stand nach [events].
  factory KnockoutBoard.after(
    KnockoutStart start,
    Iterable<KnockoutEvent> events,
  ) =>
      events.fold(KnockoutBoard(start), (board, e) => board..apply(e));

  final KnockoutStart start;

  /// `null`, bis der Trumpf bestimmt ist.
  Suit? trump;
  final List<int> cardsLeft;
  final List<int> tricks;

  /// Der laufende Stich.
  final List<KnockoutPlayed> trick = [];

  /// Wer in diesem Stich schon gelegt oder seine Karte aufgehoben hat.
  final Set<int> _acted = {};
  int _leader;
  int _done = 0;

  Suit? get led => trick.firstOrNull?.card.suit;

  /// Wer dran ist; `null`, wenn der Stich voll oder die Runde vorbei ist.
  int? get toMove {
    if (trump == null) return start.chooser;
    for (var i = 0; i < start.players; i++) {
      final p = (_leader + i) % start.players;
      if (cardsLeft[p] > 0 && !_acted.contains(p)) return p;
    }
    return null;
  }

  /// Der letzte Stich der Runde.
  bool get isLastTrick => _done == start.handSize - 1;

  /// Ob [player] seine Gnadenkarte noch aufheben darf.
  bool mayHold(int player) =>
      trump != null &&
      start.hasGrace(player) &&
      cardsLeft[player] > 0 &&
      !isLastTrick;

  /// Wer den Stich gerade gewinnt.
  KnockoutPlayed? get winning => trick.isEmpty
      ? null
      : trick[whistWinner([for (final p in trick) p.card], trump!)];

  bool get isOver => _done == start.handSize;

  /// Wer in dieser Runde bisher die meisten Stiche hat.
  List<int> get leaders {
    final most = tricks.reduce(max);
    return [
      for (var p = 0; p < start.players; p++)
        if (start.isIn(p) && tricks[p] == most) p,
    ];
  }

  void apply(KnockoutEvent event) {
    final p = event.player;
    switch (event) {
      case KnockoutTrumpNamed(:final suit):
        trump = suit;
      case KnockoutPlayed():
        trick.add(event);
        _acted.add(p);
        cardsLeft[p]--;
      case KnockoutHeld():
        _acted.add(p);
      case KnockoutTrickWon():
        trick.clear();
        _acted.clear();
        tricks[p]++;
        _done++;
        // Wer mit der Gnadenkarte sticht, hat nichts mehr zum Anspielen.
        // Dann findet [toMove] den Nächsten.
        _leader = p;
    }
  }
}

/// Eine Partie Knock-out-Whist: Wer in einer Runde keinen Stich macht, fliegt
/// raus. Beim ersten Mal in der Partie gibt es dafür noch eine Gnadenkarte.
class KnockoutMatch implements CardMatch {
  KnockoutMatch({required this.players, int firstDealer = 0, Random? random})
      : _random = random ?? Random(),
        _dealer = (firstDealer - 1) % players,
        standing = List.filled(players, KnockoutStanding.full) {
    if (players < knockoutMinPlayers || players > knockoutMaxPlayers) {
      throw ArgumentError.value(players, 'players');
    }
  }

  /// Setzt eine Partie nach [completedRounds] Runden fort. Danach geht es mit
  /// [startNextRound] weiter.
  factory KnockoutMatch.resume({
    required int completedRounds,
    required int lastDealer,
    required List<KnockoutStanding> standing,
    required List<int> lastTricks,
    required bool graceUsed,
    Random? random,
  }) {
    final players = standing.length;
    final match = KnockoutMatch(players: players, random: random);
    if (completedRounds < 1 || completedRounds >= knockoutFirstHand) {
      throw ArgumentError.value(completedRounds, 'completedRounds');
    }
    if (lastDealer < 0 || lastDealer >= players) {
      throw ArgumentError.value(lastDealer, 'lastDealer');
    }
    if (standing.where((s) => s.isIn).length < 2 ||
        (standing.any((s) => s == KnockoutStanding.grace) && !graceUsed)) {
      throw ArgumentError.value(standing, 'standing');
    }
    if (lastTricks.length != players || lastTricks.reduce(max) < 1) {
      throw ArgumentError.value(lastTricks, 'lastTricks');
    }
    match
      .._dealer = lastDealer
      ..roundNumber = completedRounds
      ..graceUsed = graceUsed
      ..standing.setAll(0, standing)
      .._lastTricks = List.of(lastTricks);
    return match;
  }

  final int players;
  final Random _random;

  /// Wie es für jeden in der nächsten Runde weitergeht.
  final List<KnockoutStanding> standing;
  bool graceUsed = false;
  @override
  int roundNumber = 0;
  @override
  MatchPhase phase = MatchPhase.roundOver;

  int _dealer;
  int get dealer => _dealer;

  List<int> _lastTricks = const [];

  /// Stiche je Platz in der letzten abgeschlossenen Runde.
  List<int> get lastTricks => List.unmodifiable(_lastTricks);

  late KnockoutStart start;
  late KnockoutBoard board;
  @override
  int? get toMove => phase == MatchPhase.playing ? board.toMove : null;

  /// Wer die Partie gewonnen hat, sobald sie vorbei ist.
  int? get winner =>
      phase != MatchPhase.matchOver ? null : standing.indexWhere((s) => s.isIn);

  List<List<Card>> _hands = const [];
  final List<KnockoutEvent> _events = [];

  List<Card> hand(int player) => List.unmodifiable(_hands[player]);
  @override
  List<KnockoutEvent> get events => List.unmodifiable(_events);

  @override
  void startNextRound() {
    if (phase != MatchPhase.roundOver) throw StateError('Runde läuft noch');
    deal(shuffled(whistDeck, _random));
  }

  /// Wie [startNextRound], aber mit vorgegebenem Stapel [deck]: jeder bekommt
  /// seine Karten auf einmal, links vom Geber beginnend.
  void deal(List<Card> deck) {
    final handSize = knockoutFirstHand - roundNumber;
    roundNumber++;
    do {
      _dealer = (_dealer + 1) % players;
    } while (!standing[_dealer].isIn);
    _hands = List.generate(players, (_) => []);
    var next = 0;
    for (var i = 1; i <= players; i++) {
      final p = (_dealer + i) % players;
      final size = switch (standing[p]) {
        KnockoutStanding.full => handSize,
        KnockoutStanding.grace => 1,
        KnockoutStanding.out => 0,
      };
      _hands[p] = deck.sublist(next, next += size);
    }
    final leaders = _lastTricks.isEmpty
        ? const <int>[]
        : [
            for (final (p, n) in _lastTricks.indexed)
              if (n == _lastTricks.reduce(max)) p,
          ];
    start = KnockoutStart(
      handSize: handSize,
      dealer: _dealer,
      handSizes: [for (final h in _hands) h.length],
      graceUsed: graceUsed,
      turnUp: leaders.isEmpty ? deck[next] : null,
      chooser:
          leaders.isEmpty ? null : leaders[_random.nextInt(leaders.length)],
      tied: leaders.length > 1 ? leaders : const [],
    );
    board = KnockoutBoard(start);
    _events.clear();
    phase = MatchPhase.playing;
  }

  List<Card> legalCards() => phase == MatchPhase.playing && board.trump != null
      ? whistLegal(_hands[board.toMove!], board.led)
      : const [];

  void _checkTurn(int player) {
    if (phase != MatchPhase.playing) {
      throw IllegalMoveException('Die Runde ist vorbei');
    }
    if (player != board.toMove) {
      throw IllegalMoveException('Spieler $player ist nicht am Zug');
    }
  }

  void nameTrump(int player, Suit suit) {
    _checkTurn(player);
    if (board.trump != null || suit == Suit.none) {
      throw IllegalMoveException('Trumpf bestimmen geht jetzt nicht');
    }
    _add(KnockoutTrumpNamed(player, suit));
  }

  void play(int player, Card card) {
    _checkTurn(player);
    if (!_hands[player].contains(card)) {
      throw IllegalMoveException('Karte $card ist nicht auf der Hand');
    }
    if (!legalCards().contains(card)) {
      throw IllegalMoveException('$card ist gerade nicht erlaubt');
    }
    _hands[player].remove(card);
    _add(KnockoutPlayed(player, card));
    _endTrickIfFull();
  }

  /// Hebt die Gnadenkarte für einen späteren Stich auf.
  void hold(int player) {
    _checkTurn(player);
    if (!board.mayHold(player)) {
      throw IllegalMoveException('Aufheben geht jetzt nicht');
    }
    _add(KnockoutHeld(player));
    _endTrickIfFull();
  }

  void _add(KnockoutEvent event) {
    _events.add(event);
    board.apply(event);
  }

  void _endTrickIfFull() {
    if (board.toMove != null) return;
    _add(KnockoutTrickWon(board.winning!.player));
    if (board.isOver) _endRound();
  }

  void _endRound() {
    _lastTricks = List.of(board.tricks);
    var graceGiven = false;
    for (var p = 0; p < players; p++) {
      if (!standing[p].isIn) continue;
      if (board.tricks[p] > 0) {
        standing[p] = KnockoutStanding.full;
      } else if (graceUsed || start.isLast) {
        standing[p] = KnockoutStanding.out;
      } else {
        standing[p] = KnockoutStanding.grace;
        graceGiven = true;
      }
    }
    graceUsed |= graceGiven;
    phase = standing.where((s) => s.isIn).length == 1
        ? MatchPhase.matchOver
        : MatchPhase.roundOver;
  }
}

/// Wie es für einen Spieler steht.
enum KnockoutStanding {
  full,

  /// Bekommt in der nächsten Runde nur eine Gnadenkarte.
  grace,
  out;

  bool get isIn => this != out;
}
