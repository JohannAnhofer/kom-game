import 'dart:math';

import 'package:card_core/card_core.dart';

import 'board.dart';
import 'cards.dart';
import 'result.dart';
import 'rules.dart';

/// Eine Partie Königrufen über eine feste Zahl von Runden. Die Plätze sind in
/// der Reihenfolge gezählt, in der gespielt wird, also gegen den Uhrzeigersinn.
class TarockMatch implements CardMatch {
  TarockMatch({
    this.rules = const TarockRules(),
    int firstDealer = 0,
    Random? random,
  })  : _random = random ?? Random(),
        _dealer = (firstDealer - 1) % tarockPlayers;

  /// Setzt eine Partie nach [completedRounds] gespielten Runden fort. Danach
  /// geht es mit [startNextRound] weiter.
  factory TarockMatch.resume({
    required TarockRules rules,
    required int completedRounds,
    required int lastDealer,
    required List<int> scores,
    Random? random,
  }) {
    if (completedRounds < 0 || completedRounds >= rules.rounds) {
      throw ArgumentError.value(completedRounds, 'completedRounds');
    }
    if (lastDealer < 0 || lastDealer >= tarockPlayers) {
      throw ArgumentError.value(lastDealer, 'lastDealer');
    }
    if (scores.length != tarockPlayers || scores.reduce((a, b) => a + b) != 0) {
      throw ArgumentError.value(scores, 'scores');
    }
    final match = TarockMatch(rules: rules, random: random)
      .._dealer = lastDealer
      ..roundNumber = completedRounds;
    match.scores.setAll(0, scores);
    return match;
  }

  final TarockRules rules;
  final Random _random;

  /// Punkte je Spieler, auch unter null. Zusammen immer null.
  final List<int> scores = List.filled(tarockPlayers, 0);

  @override
  int roundNumber = 0;
  @override
  MatchPhase phase = MatchPhase.roundOver;

  int _dealer;
  int get dealer => _dealer;

  late TarockBoard board;
  @override
  int? get toMove => phase == MatchPhase.playing ? board.toMove : null;

  List<List<TarockCard>> _hands = const [];
  List<TarockCard> _talon = const [];
  List<TarockCard> _discards = const [];

  /// Wer den gerufenen König hat; `null`, wenn der Spieler allein ist. Das
  /// wissen die anderen noch nicht.
  int? _partner;
  final List<TarockEvent> _events = [];

  List<TarockCard> hand(int player) => List.unmodifiable(_hands[player]);

  /// Alle Ereignisse, auch mit den verdeckt verlegten Karten. Was ein Spieler
  /// davon sehen darf, sagt [eventsFor].
  @override
  List<TarockEvent> get events => List.unmodifiable(_events);

  /// Die Ereignisse, wie [player] sie sieht.
  List<TarockEvent> eventsFor(int player) => [
        for (final e in _events)
          e is TarockDiscarded && e.player != player && board.result == null
              ? e.open
              : e,
      ];

  @override
  void startNextRound() {
    if (phase != MatchPhase.roundOver) throw StateError('Runde läuft noch');
    deal(List.of(tarockDeck)..shuffle(_random));
  }

  /// Wie [startNextRound], aber mit vorgegebenem Stapel [deck]. Ab der Vorhand
  /// bekommt jeder sechs Karten, dann der Talon, dann jeder noch einmal sechs.
  void deal(List<TarockCard> deck) {
    if (deck.toSet().length != tarockDeck.length) {
      throw ArgumentError.value(deck, 'deck');
    }
    roundNumber++;
    _dealer = (_dealer + 1) % tarockPlayers;
    _hands = List.generate(tarockPlayers, (_) => []);
    const packet = tarockTricks ~/ 2;
    const first = packet * tarockPlayers;
    for (var i = 0; i < tarockPlayers; i++) {
      _hands[(_dealer + 1 + i) % tarockPlayers]
        ..addAll(deck.skip(i * packet).take(packet))
        ..addAll(deck.skip(first + tarockTalon + i * packet).take(packet));
    }
    _talon = deck.sublist(first, first + tarockTalon);
    _discards = const [];
    _partner = null;
    board = TarockBoard(dealer: _dealer);
    _events.clear();
    phase = MatchPhase.playing;
  }

  void _check(int player, TarockStep step) {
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

  /// Bietet [contract] oder passt mit `null`.
  void bid(int player, TarockContract? contract) {
    _check(player, TarockStep.bid);
    if (!board.options.contains(contract)) {
      throw IllegalMoveException('Dieses Gebot geht gerade nicht');
    }
    if (!tarockCanBid(contract, _hands[player])) {
      throw IllegalMoveException('Für den Besserrufer braucht man einen Vogel');
    }
    _add(TarockBid(player, contract));
    if (board.step == TarockStep.takeTalon) _openTalon();
  }

  void callKing(int player, Suit suit) {
    _check(player, TarockStep.callKing);
    if (suit == Suit.none) throw IllegalMoveException('Keine Farbe');
    _add(TarockCalled(player, suit));
    final king = board.calledKing;
    for (var p = 0; p < tarockPlayers; p++) {
      if (p != player && _hands[p].contains(king)) _partner = p;
    }
    if (board.step == TarockStep.takeTalon) _openTalon();
  }

  void _openTalon() {
    final p = board.declarer!;
    if (board.contract!.exchange == tarockTalon) {
      _hands[p].addAll(_talon);
      _talon = const [];
      _add(TarockTaken(p, null));
    } else {
      _add(TarockTalonShown(p, List.of(_talon)));
    }
  }

  void takeHalf(int player, int half) {
    _check(player, TarockStep.takeTalon);
    if (half != 0 && half != 1) throw IllegalMoveException('Keine Hälfte');
    _hands[player].addAll(board.halfOf(half));
    _talon = board.halfOf(1 - half);
    _add(TarockTaken(player, half));
  }

  void giveUp(int player) {
    _check(player, TarockStep.takeTalon);
    if (!board.kingInTalon) {
      throw IllegalMoveException('Der gerufene König liegt nicht im Talon');
    }
    _add(TarockGaveUp(player));
    _finish(giveUpTarock(board.contract!, player, _talon));
  }

  void discard(int player, List<TarockCard> cards) {
    _check(player, TarockStep.discard);
    final hand = _hands[player];
    final contract = board.contract!;
    final error = tarockDiscardError(hand, cards, contract.exchange,
        keepBird: contract == TarockContract.besserrufer);
    if (error != null) throw IllegalMoveException(error);
    cards.forEach(hand.remove);
    _discards = tarockSorted(cards);
    _add(TarockDiscarded(player, _discards));
  }

  /// Sagt [says] an oder passt ohne.
  void announce(int player, List<TarockSay> says) {
    _check(player, TarockStep.announce);
    // Ein Kontra kommt zuerst: Danach wissen alle, wer der Gegner ist.
    final sorted = says.toSet().toList()
      ..sort(
          (a, b) => a.level != b.level ? b.level - a.level : a.code - b.code);
    final allowed = board.saysOf(player, _hands[player], says: sorted);
    if (!sorted.every(allowed.contains)) {
      throw IllegalMoveException('Das kann man jetzt nicht ansagen');
    }
    if (board.needsBird && !sorted.any((s) => s.bonus?.isBird ?? false)) {
      throw IllegalMoveException('Beim Besserrufer gehört ein Vogel dazu');
    }
    _add(TarockAnnounced(player, sorted));
  }

  List<TarockCard> legalCards() =>
      phase == MatchPhase.playing && board.step == TarockStep.play
          ? board.legalFor(_hands[board.toMove!])
          : const [];

  void play(int player, TarockCard card) {
    _check(player, TarockStep.play);
    if (!legalCards().contains(card)) {
      throw IllegalMoveException('$card darf man jetzt nicht spielen');
    }
    _hands[player].remove(card);
    _add(TarockPlayed(player, card));
    if (board.contract!.open &&
        board.tricks.length == 1 &&
        board.trick.length == 1) {
      _add(TarockOpened(
        board.declarer!,
        [for (final h in _hands) tarockSorted(h)],
      ));
    }
    if (board.toMove != null) return;
    _add(TarockTrickWon(board.winning!.player));
    if (board.step != TarockStep.done) return;
    _finish(
      !board.contract!.hasDeclarer
          ? countTrischaken(
              forehand: board.forehand,
              tricks: board.tricks,
              talon: _talon,
            )
          : countTarock(
              contract: board.contract!,
              declarer: board.declarer!,
              partner: _partner,
              calledKing: board.calledKing,
              tricks: board.tricks,
              talon: _talon,
              discards: _discards,
              claims: board.claims,
            ),
    );
  }

  void _finish(TarockResult result) {
    _add(TarockCounted(result));
    for (final (p, n) in result.points.indexed) {
      scores[p] += n;
    }
    phase = roundNumber == rules.rounds
        ? MatchPhase.matchOver
        : MatchPhase.roundOver;
  }

  void _add(TarockEvent event) {
    _events.add(event);
    board.apply(event);
  }
}
