import 'dart:math';

import 'package:card_core/card_core.dart';

import 'contract.dart';
import 'contract_board.dart';
import 'match.dart' show SchnapsenPhase;
import 'rules.dart';

/// Eine Partie Schnapsen zu dritt mit Ansagen bis [contractTarget] Punkte.
///
/// Einer spielt gegen zwei. Verliert er, bekommen beide Gegner die Punkte.
class ContractMatch {
  ContractMatch({int firstDealer = 0, Random? random})
      : _random = random ?? Random(),
        _dealer = (firstDealer + players - 1) % players;

  /// Setzt eine Partie nach [completedRounds] Runden fort. Danach geht es mit
  /// [startNextRound] weiter.
  factory ContractMatch.resume({
    required int completedRounds,
    required int lastDealer,
    required List<int> scores,
    Random? random,
  }) {
    if (completedRounds < 1) {
      throw ArgumentError.value(completedRounds, 'completedRounds');
    }
    if (lastDealer < 0 || lastDealer >= players) {
      throw ArgumentError.value(lastDealer, 'lastDealer');
    }
    if (scores.length != players ||
        scores.any((s) => s < 0 || s >= contractTarget)) {
      throw ArgumentError.value(scores, 'scores');
    }
    final match = ContractMatch(random: random)
      .._dealer = lastDealer
      ..roundNumber = completedRounds;
    match.scores.setAll(0, scores);
    return match;
  }

  static const int players = ContractBoard.players;

  final Random _random;
  final List<int> scores = List.filled(players, 0);
  int roundNumber = 0;
  SchnapsenPhase phase = SchnapsenPhase.roundOver;

  int _dealer;
  int get dealer => _dealer;

  late ContractBoard board;
  int? get toMove => phase == SchnapsenPhase.playing ? board.toMove : null;

  /// Je sechs Karten in der Reihenfolge des Austeilens.
  List<List<Card>> _dealt = const [];
  List<Card> _talon = const [];
  List<List<Card>> _hands = const [];
  final List<ContractEvent> _events = [];

  /// Die Hand von [player]. Bis der Trumpf feststeht, sind nur die ersten
  /// drei Karten ausgeteilt.
  List<Card> hand(int player) => List.unmodifiable(
        board.step == ContractStep.nameTrump
            ? _hands[player].take(ContractBoard.firstCards)
            : _hands[player],
      );

  /// Alle bisher an [player] ausgeteilten Karten ohne Talon.
  List<Card> dealt(int player) => List.unmodifiable(
        board.step == ContractStep.nameTrump
            ? _dealt[player].take(ContractBoard.firstCards)
            : _dealt[player],
      );

  List<ContractEvent> get events => List.unmodifiable(_events);

  /// Die Ereignisse, wie [player] sie sehen darf.
  List<ContractEvent> eventsFor(int player) => [
        for (final e in _events)
          switch (e) {
            ContractTalonTaken() when e.player != player =>
              ContractTalonTaken(e.player, null),
            ContractDiscarded() when e.player != player =>
              ContractDiscarded(e.player, null),
            _ => e,
          },
      ];

  void startNextRound() {
    if (phase != SchnapsenPhase.roundOver) throw StateError('Runde läuft noch');
    deal(shuffled(schnapsenDeck, _random));
  }

  /// Wie [startNextRound], aber mit vorgegebenem Stapel [deck]: je 3 Karten
  /// vom Rufer an, 2 für den Talon, je 3 Karten.
  void deal(List<Card> deck) {
    roundNumber++;
    _dealer = ContractBoard.next(_dealer);
    final caller = ContractBoard.next(_dealer);
    _dealt = List.generate(players, (p) {
      final i = (p - caller + players) % players * 3;
      return [...deck.skip(i).take(3), ...deck.skip(11 + i).take(3)];
    });
    _talon = deck.sublist(9, 11);
    _hands = [
      for (final cards in _dealt) [...cards],
    ];
    board = ContractBoard(caller: caller);
    _events.clear();
    phase = SchnapsenPhase.playing;
  }

  void _add(ContractEvent event) {
    _events.add(event);
    board.apply(event);
  }

  void _check(int player, ContractStep step) {
    if (phase != SchnapsenPhase.playing || board.step != step) {
      throw IllegalMoveException('Das ist gerade nicht an der Reihe');
    }
    if (player != board.toMove) {
      throw IllegalMoveException('Spieler $player ist nicht am Zug');
    }
  }

  /// Bestimmt die Farbe einer der ersten drei Karten zum Trumpf. Ohne [card]
  /// wird aufgeschlagen: Die vierte Karte entscheidet.
  void nameTrump(int player, [Card? card]) {
    _check(player, ContractStep.nameTrump);
    if (card != null && !hand(player).contains(card)) {
      throw IllegalMoveException('Karte $card ist nicht auf der Hand');
    }
    final turned = card == null ? _dealt[player][3] : null;
    _add(ContractTrumpNamed(player, (card ?? turned)!.suit, turned: turned));
  }

  /// Sagt ein Spiel an, ohne [contract] „weiter“.
  void bid(int player, [Contract? contract]) {
    _check(player, ContractStep.bid);
    if (contract != null && !biddable(player).contains(contract)) {
      throw IllegalMoveException('${contract.label} geht jetzt nicht');
    }
    _add(ContractBid(player, contract));
    if (board.step != ContractStep.discard) return;
    _hands[board.declarer].addAll(_talon);
    _add(ContractTalonTaken(board.declarer, _talon));
  }

  /// Was [player] gerade ansagen dürfte.
  List<Contract> biddable(int player) =>
      contractBiddable(board, player, _hands[player]);

  /// Legt zwei Karten ab. Sie zählen für niemanden.
  void discard(int player, List<Card> cards) {
    _check(player, ContractStep.discard);
    if (cards.toSet().length != ContractBoard.talonSize ||
        !contractDiscardable(board, _hands[player]).toSet().containsAll(
              cards,
            )) {
      throw IllegalMoveException('Diese Karten lassen sich nicht ablegen');
    }
    _hands[player].removeWhere(cards.contains);
    _add(ContractDiscarded(player, List.of(cards)));
  }

  List<Card> legalCards() =>
      phase == SchnapsenPhase.playing && board.step == ContractStep.play
          ? board.contract.legal(
              _hands[board.toMove!],
              board.trickCards,
              board.trump,
            )
          : const [];

  void play(int player, Card card) {
    _check(player, ContractStep.play);
    if (!_hands[player].contains(card)) {
      throw IllegalMoveException('Karte $card ist nicht auf der Hand');
    }
    if (!legalCards().contains(card)) {
      throw IllegalMoveException('$card ist gerade nicht erlaubt');
    }
    _hands[player].remove(card);
    _add(
      ContractPlayed(
        player,
        card,
        meld: contractMeld(board, card, _hands[player]),
      ),
    );
    if (board.result == null && board.trick.length == players) {
      final best = board.contract.winner(board.trickCards, board.trump);
      _add(ContractTrickWon(board.trick[best].player));
    }
    if (board.result case final result?) _endRound(result);
  }

  void _endRound(ContractResult result) {
    for (var p = 0; p < players; p++) {
      if ((p == board.declarer) == result.declarerWon) {
        scores[p] += result.points;
      }
    }
    phase = scores.any((s) => s >= contractTarget)
        ? SchnapsenPhase.matchOver
        : SchnapsenPhase.roundOver;
  }
}

/// Was [player] mit [hand] gerade ansagen dürfte.
List<Contract> contractBiddable(
  ContractBoard board,
  int player,
  List<Card> hand,
) =>
    [
      if (board.step == ContractStep.bid)
        for (final c in Contract.values)
          if (board.outbids(c) &&
              c.allowedFor(
                hand,
                isCaller: player == board.caller,
                trump: board.calledSuit!,
              ))
            c,
    ];

/// Karten, die der Alleinspieler ablegen darf. Die Farbe eines Ringerls muss
/// er behalten.
List<Card> contractDiscardable(ContractBoard board, List<Card> hand) {
  if (!board.contract.wholeSuit) return List.of(hand);
  final ring = board.contract.ringSuit(hand, board.calledSuit!);
  return [
    for (final c in hand)
      if (c.suit != ring) c,
  ];
}

/// Augen für die Ansage, wenn [card] ausgespielt wird und [rest] auf der Hand
/// bleibt.
int contractMeld(ContractBoard board, Card card, List<Card> rest) =>
    board.trick.isEmpty && board.contract.melds
        ? schnapsenMeld(card, rest, board.trump!)
        : 0;
