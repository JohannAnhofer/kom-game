import 'dart:math';

import 'package:card_core/card_core.dart';

import 'rules.dart';

/// Einstellbare Regeln einer Partie Solo-Whist.
class SoloRules {
  const SoloRules({this.rounds = 8});

  factory SoloRules.fromJson(Map<String, Object?> json) {
    final rounds = json['rounds']! as int;
    if (!lengths.contains(rounds)) {
      throw FormatException('unbekannte Rundenzahl: $rounds');
    }
    return SoloRules(rounds: rounds);
  }

  /// Vielfache von vier, damit jeder gleich oft gibt.
  static const lengths = [4, 8, 12];

  /// So viele Runden dauert die Partie. Runden, in denen alle passen, zählen
  /// nicht mit.
  final int rounds;

  Map<String, Object?> toJson() => {'rounds': rounds};
}

/// Was man in der Ansage sagen kann, in aufsteigender Reihenfolge.
enum SoloCall {
  pass(0, 0),

  /// „Prop“: sucht jemanden, der für acht gemeinsame Stiche mitgeht.
  prop(1, 8),

  /// „Cop“: geht beim Vorschlag mit. Danach steht das Spiel weiter als
  /// [prop], jetzt mit Partner.
  cop(1, 8),
  solo(1, 5),
  misere(2, 0),

  /// Neun Stiche mit einer eigenen Trumpffarbe.
  abundance(3, 9),

  /// Neun Stiche mit der aufgedeckten Trumpffarbe.
  abundanceTurned(3, 9),

  /// Wie [misere], aber nach dem ersten Stich liegt die Hand offen.
  openMisere(4, 0),

  /// Alle 13 Stiche ohne Trumpf.
  slam(6, whistTricks);

  const SoloCall(this.units, this.goal);

  /// Punkte, die jeder Gegner zahlt oder bekommt.
  final int units;

  /// So viele Stiche sind nötig; bei Misère ist es keiner.
  final int goal;

  bool get isMisere => this == misere || this == openMisere;

  /// Die aufgedeckte Karte bestimmt den Trumpf.
  bool get usesTurnUp =>
      this == prop || this == solo || this == abundanceTurned;
}

/// Ein Ereignis beim Solo-Whist.
sealed class SoloEvent {
  const SoloEvent(this.player);
  final int player;
}

class SoloCalled extends SoloEvent {
  const SoloCalled(super.player, this.call);
  final SoloCall call;
}

/// Hat bei [SoloCall.abundance] den Trumpf bestimmt.
class SoloTrumpNamed extends SoloEvent {
  const SoloTrumpNamed(super.player, this.suit);
  final Suit suit;
}

class SoloPlayed extends SoloEvent {
  const SoloPlayed(super.player, this.card);
  final Card card;
}

class SoloTrickWon extends SoloEvent {
  const SoloTrickWon(super.player);
}

enum SoloStep {
  call,
  nameTrump,
  play,

  /// Die Runde ist entschieden, oder alle haben gepasst.
  done,
}

/// Der offene Stand einer Runde: alles, was jeder sieht. Entsteht aus den
/// Ereignissen, auf jedem Gerät gleich.
class SoloBoard {
  SoloBoard({required this.dealer, required this.turnUp})
      : toMove = (dealer + 1) % whistPlayers;

  /// Der Stand nach [events].
  factory SoloBoard.after({
    required int dealer,
    required Card turnUp,
    required Iterable<SoloEvent> events,
  }) =>
      events.fold(
        SoloBoard(dealer: dealer, turnUp: turnUp),
        (board, e) => board..apply(e),
      );

  final int dealer;

  /// Die letzte ausgeteilte Karte. Sie gehört dem Geber.
  final Card turnUp;

  SoloStep step = SoloStep.call;

  /// Wer dran ist; `null`, wenn der Stich voll oder die Runde vorbei ist.
  int? toMove;

  /// Das höchste gebotene Spiel; `null`, solange niemand etwas geboten hat
  /// und wenn am Ende alle passen.
  SoloCall? contract;
  int? bidder;

  /// Wer beim Vorschlag mitgeht.
  int? partner;

  /// Die letzte Ansage jedes Spielers.
  final List<SoloCall?> calls = List.filled(whistPlayers, null);
  final Set<int> _passed = {};
  bool _eldestPassedTwice = false;

  /// [Suit.none], wenn ohne Trumpf gespielt wird; `null`, solange der Trumpf
  /// noch nicht feststeht.
  Suit? trump;

  /// Der laufende Stich.
  final List<SoloPlayed> trick = [];
  final List<int> tricks = List.filled(whistPlayers, 0);
  int tricksDone = 0;

  /// Ob das Spiel gewonnen ist; `null`, solange es offen ist.
  bool? made;

  /// Links vom Geber: sagt zuerst an und spielt meistens aus.
  int get eldest => (dealer + 1) % whistPlayers;

  Suit? get led => trick.firstOrNull?.card.suit;

  /// Alle haben gepasst, oder niemand ging beim Vorschlag mit.
  bool get isThrownIn => step == SoloStep.done && made == null;

  /// Ob [player] zu denen gehört, die das Spiel gewinnen wollen.
  bool attacks(int player) => player == bidder || player == partner;

  /// Ob [a] und [b] in dieser Runde zusammenhalten.
  bool together(int a, int b) => attacks(a) == attacks(b);

  /// Die gemeinsamen Stiche der Spielerseite.
  int get attackTricks {
    var sum = 0;
    for (var p = 0; p < whistPlayers; p++) {
      if (attacks(p)) sum += tricks[p];
    }
    return sum;
  }

  /// Ob die Hand von [bidder] jetzt für alle offen liegt.
  bool get isOpen =>
      contract == SoloCall.openMisere &&
      tricksDone > 0 &&
      (step == SoloStep.play || step == SoloStep.done);

  /// Wer den Stich gerade gewinnt.
  SoloPlayed? get winning => trick.isEmpty
      ? null
      : trick[whistWinner([for (final p in trick) p.card], trump!)];

  /// Was der Spieler am Zug ansagen darf.
  List<SoloCall> get options {
    final p = toMove;
    if (step != SoloStep.call || p == null) return const [];
    return [
      SoloCall.pass,
      if (contract == null) SoloCall.prop,
      if (_isOpenProp && p != bidder) SoloCall.cop,
      if (!_passed.contains(p))
        for (final call in SoloCall.values.skip(SoloCall.solo.index))
          if (call.index > (contract?.index ?? 0)) call,
    ];
  }

  /// Ein Vorschlag, bei dem noch niemand mitgeht.
  bool get _isOpenProp => contract == SoloCall.prop && partner == null;

  /// Punkte je Spieler am Ende der Runde. Sie ergeben zusammen immer null.
  List<int> get points {
    final units = made == null ? 0 : (made! ? 1 : -1) * contract!.units;
    return [
      for (var p = 0; p < whistPlayers; p++)
        if (!attacks(p))
          -units
        else
          partner == null ? units * (whistPlayers - 1) : units,
    ];
  }

  void apply(SoloEvent event) {
    final p = event.player;
    switch (event) {
      case SoloCalled(:final call):
        _call(p, call);
      case SoloTrumpNamed(:final suit):
        trump = suit;
        _startPlay();
      case SoloPlayed():
        trick.add(event);
        toMove = trick.length < whistPlayers ? (p + 1) % whistPlayers : null;
      case SoloTrickWon():
        trick.clear();
        tricks[p]++;
        tricksDone++;
        made = _decided;
        step = made == null ? SoloStep.play : SoloStep.done;
        toMove = made == null ? p : null;
    }
  }

  void _call(int p, SoloCall call) {
    calls[p] = call;
    switch (call) {
      case SoloCall.pass:
        if (!_passed.add(p)) _eldestPassedTwice = true;
      case SoloCall.cop:
        partner = p;
      default:
        contract = call;
        bidder = p;
        partner = null;
    }
    for (var i = 1; i < whistPlayers; i++) {
      final next = (p + i) % whistPlayers;
      if (_mayStillCall(next)) {
        toMove = next;
        return;
      }
    }
    if (_isOpenProp && !_passed.contains(bidder)) {
      // Niemand geht mit: höher ansagen oder zusammenwerfen.
      toMove = bidder;
    } else if (contract == null || _isOpenProp) {
      contract = null;
      bidder = null;
      step = SoloStep.done;
      toMove = null;
    } else if (contract == SoloCall.abundance) {
      step = SoloStep.nameTrump;
      toMove = bidder;
    } else {
      trump = contract!.usesTurnUp ? turnUp.suit : Suit.none;
      _startPlay();
    }
  }

  /// Wer gepasst hat, ist raus. Nur links vom Geber darf man danach noch bei
  /// einem Vorschlag mitgehen, weil man als Erster dran war.
  bool _mayStillCall(int p) {
    if (attacks(p)) return false;
    if (!_passed.contains(p)) return true;
    return p == eldest && _isOpenProp && !_eldestPassedTwice;
  }

  void _startPlay() {
    step = SoloStep.play;
    toMove = contract == SoloCall.slam ? bidder : eldest;
  }

  /// Steht das Ergebnis fest, ist die Runde vorbei.
  bool? get _decided {
    final own = attackTricks;
    final left = whistTricks - tricksDone;
    if (contract!.isMisere) return own > 0 ? false : (left == 0 ? true : null);
    if (own >= contract!.goal) return true;
    return own + left < contract!.goal ? false : null;
  }
}

/// Eine Partie Solo-Whist über eine feste Zahl von Runden. Jeder spielt für
/// sich, höchstens für eine Runde zu zweit.
class SoloMatch implements CardMatch {
  SoloMatch({
    this.rules = const SoloRules(),
    int firstDealer = 0,
    Random? random,
  })  : _random = random ?? Random(),
        _dealer = (firstDealer - 1) % whistPlayers;

  /// Setzt eine Partie nach [completedRounds] gespielten Runden fort. Danach
  /// geht es mit [startNextRound] weiter.
  factory SoloMatch.resume({
    required SoloRules rules,
    required int completedRounds,
    required int lastDealer,
    required List<int> scores,
    Random? random,
  }) {
    if (completedRounds < 0 || completedRounds >= rules.rounds) {
      throw ArgumentError.value(completedRounds, 'completedRounds');
    }
    if (lastDealer < 0 || lastDealer >= whistPlayers) {
      throw ArgumentError.value(lastDealer, 'lastDealer');
    }
    if (scores.length != whistPlayers || scores.reduce((a, b) => a + b) != 0) {
      throw ArgumentError.value(scores, 'scores');
    }
    final match = SoloMatch(rules: rules, random: random)
      .._dealer = lastDealer
      ..roundNumber = completedRounds
      ..completedRounds = completedRounds;
    match.scores.setAll(0, scores);
    return match;
  }

  final SoloRules rules;
  final Random _random;

  /// Punkte je Spieler, auch unter null.
  final List<int> scores = List.filled(whistPlayers, 0);

  /// Zählt anders als [completedRounds] auch Runden, in denen alle passen.
  @override
  int roundNumber = 0;

  /// Fertige Runden, ohne die, in denen alle gepasst haben.
  int completedRounds = 0;
  @override
  MatchPhase phase = MatchPhase.roundOver;

  int _dealer;
  int get dealer => _dealer;

  late SoloBoard board;
  @override
  int? get toMove => phase == MatchPhase.playing ? board.toMove : null;

  List<List<Card>> _hands = const [];
  final List<SoloEvent> _events = [];

  List<Card> hand(int player) => List.unmodifiable(_hands[player]);
  @override
  List<SoloEvent> get events => List.unmodifiable(_events);

  /// Die offene Hand bei [SoloCall.openMisere], sonst `null`.
  List<Card>? get openHand => board.isOpen ? hand(board.bidder!) : null;

  @override
  void startNextRound() {
    if (phase != MatchPhase.roundOver) throw StateError('Runde läuft noch');
    deal(shuffled(whistDeck, _random));
  }

  /// Wie [startNextRound], aber mit vorgegebenem Stapel [deck].
  void deal(List<Card> deck) {
    roundNumber++;
    _dealer = (_dealer + 1) % whistPlayers;
    _hands = List.generate(whistPlayers, (_) => []);
    for (final (i, c) in deck.indexed) {
      _hands[(_dealer + 1 + i) % whistPlayers].add(c);
    }
    board = SoloBoard(dealer: _dealer, turnUp: deck.last);
    _events.clear();
    phase = MatchPhase.playing;
  }

  List<Card> legalCards() =>
      phase == MatchPhase.playing && board.step == SoloStep.play
          ? whistLegal(_hands[board.toMove!], board.led)
          : const [];

  void _check(int player, SoloStep step) {
    if (phase != MatchPhase.playing) {
      throw IllegalMoveException('Die Runde ist vorbei');
    }
    if (player != board.toMove) {
      throw IllegalMoveException('Spieler $player ist nicht am Zug');
    }
    if (board.step != step) {
      throw IllegalMoveException('Das geht jetzt nicht');
    }
  }

  void call(int player, SoloCall call) {
    _check(player, SoloStep.call);
    if (!board.options.contains(call)) {
      throw IllegalMoveException('${call.name} ist gerade nicht erlaubt');
    }
    _add(SoloCalled(player, call));
  }

  /// Bestimmt den Trumpf. Die aufgedeckte Farbe wäre ein eigenes, höheres
  /// Spiel und ist deshalb nicht erlaubt.
  void nameTrump(int player, Suit suit) {
    _check(player, SoloStep.nameTrump);
    if (suit == Suit.none || suit == board.turnUp.suit) {
      throw IllegalMoveException('Diese Farbe geht nicht als Trumpf');
    }
    _add(SoloTrumpNamed(player, suit));
  }

  void play(int player, Card card) {
    _check(player, SoloStep.play);
    if (!_hands[player].contains(card)) {
      throw IllegalMoveException('Karte $card ist nicht auf der Hand');
    }
    if (!legalCards().contains(card)) {
      throw IllegalMoveException('$card bedient die Farbe nicht');
    }
    _hands[player].remove(card);
    _add(SoloPlayed(player, card));
    if (board.toMove == null) _add(SoloTrickWon(board.winning!.player));
  }

  void _add(SoloEvent event) {
    _events.add(event);
    board.apply(event);
    if (board.step != SoloStep.done) return;
    if (!board.isThrownIn) completedRounds++;
    for (final (p, n) in board.points.indexed) {
      scores[p] += n;
    }
    phase = completedRounds == rules.rounds
        ? MatchPhase.matchOver
        : MatchPhase.roundOver;
  }
}
