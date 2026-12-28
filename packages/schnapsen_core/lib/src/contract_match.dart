import 'dart:math';

import 'package:card_core/card_core.dart';

import 'contract.dart';
import 'contract_board.dart';
import 'contract_proof.dart';
import 'match.dart' show SchnapsenPhase;
import 'rules.dart';

/// Eine Partie Schnapsen mit Ansagen bis [contractTarget] Punkte.
///
/// Zu dritt spielt einer gegen zwei. Verliert er, bekommen beide Gegner die
/// Punkte. Zu viert spielen zwei Paare; Partner haben immer gleich viele
/// Punkte.
class ContractMatch {
  ContractMatch(this.seats, {int firstDealer = 0, Random? random})
      : _random = random ?? Random(),
        scores = List.filled(seats.players, 0),
        _dealer = (firstDealer + seats.players - 1) % seats.players;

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
    final seats = ContractSeats.of(scores.length);
    if (lastDealer < 0 || lastDealer >= seats.players) {
      throw ArgumentError.value(lastDealer, 'lastDealer');
    }
    if (scores.any((s) => s < 0 || s >= contractTarget) ||
        seats.pairs && (scores[0] != scores[2] || scores[1] != scores[3])) {
      throw ArgumentError.value(scores, 'scores');
    }
    final match = ContractMatch(seats, random: random)
      .._dealer = lastDealer
      ..roundNumber = completedRounds;
    match.scores.setAll(0, scores);
    return match;
  }

  final ContractSeats seats;
  final Random _random;
  final List<int> scores;
  int roundNumber = 0;
  SchnapsenPhase phase = SchnapsenPhase.roundOver;

  int _dealer;
  int get dealer => _dealer;

  late ContractBoard board;
  int? get toMove => phase == SchnapsenPhase.playing ? board.toMove : null;

  /// Die Karten jedes Spielers in der Reihenfolge des Austeilens.
  List<List<Card>> _dealt = const [];
  List<Card> _talon = const [];
  List<List<Card>> _hands = const [];
  final List<ContractEvent> _events = [];

  /// Die Hand von [player]. Bis der Trumpf feststeht, sind nur die ersten
  /// drei Karten ausgeteilt.
  List<Card> hand(int player) => List.unmodifiable(
        board.step == ContractStep.nameTrump
            ? _hands[player].take(ContractSeats.firstCards)
            : _hands[player],
      );

  /// Alle bisher an [player] ausgeteilten Karten ohne Talon.
  List<Card> dealt(int player) => List.unmodifiable(
        board.step == ContractStep.nameTrump
            ? _dealt[player].take(ContractSeats.firstCards)
            : _dealt[player],
      );

  List<ContractEvent> get events => List.unmodifiable(_events);

  /// Was nach dem Austeilen im Talon lag, auch wenn ihn jemand genommen hat;
  /// zu viert leer. Erst nach der Runde zu sehen, bis dahin `null`.
  List<Card>? get revealedTalon =>
      phase == SchnapsenPhase.playing ? null : List.unmodifiable(_talon);

  /// Die Ereignisse, wie [player] sie sehen darf. Talon und Abgelegtes der
  /// anderen bleiben bis zum Ende der Runde verdeckt.
  List<ContractEvent> eventsFor(int player) {
    if (phase != SchnapsenPhase.playing) return events;
    return [
      for (final e in _events)
        switch (e) {
          ContractTalonTaken() when e.player != player =>
            ContractTalonTaken(e.player, null),
          ContractDiscarded() when e.player != player =>
            ContractDiscarded(e.player, null),
          _ => e,
        },
    ];
  }

  void startNextRound() {
    if (phase != SchnapsenPhase.roundOver) throw StateError('Runde läuft noch');
    deal(shuffled(schnapsenDeck, _random));
  }

  /// Wie [startNextRound], aber mit vorgegebenem Stapel [deck]: je 3 Karten
  /// vom Rufer an, dann der Talon, dann der Rest.
  void deal(List<Card> deck) {
    roundNumber++;
    _dealer = seats.next(_dealer);
    final caller = seats.next(_dealer);
    const first = ContractSeats.firstCards;
    final rest = seats.handSize - first;
    final talonAt = seats.players * first;
    final restAt = talonAt + seats.talonSize;
    _dealt = List.generate(seats.players, (p) {
      final i = (p - caller + seats.players) % seats.players;
      return [
        ...deck.skip(i * first).take(first),
        ...deck.skip(restAt + i * rest).take(rest),
      ];
    });
    _talon = deck.sublist(talonAt, restAt);
    _hands = [
      for (final cards in _dealt) [...cards],
    ];
    board = ContractBoard(seats, caller: caller);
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

  /// Sagt ein Spiel an, ohne [call] „weiter“. Mit dem Talon auf der Hand
  /// erhöht der Alleinspieler damit vor dem Ablegen auf ein höheres Spiel.
  void bid(int player, [ContractCall? call]) {
    final raises = call != null && board.step == ContractStep.discard;
    _check(player, raises ? ContractStep.discard : ContractStep.bid);
    if (call != null && !biddable(player).contains(call)) {
      throw IllegalMoveException('${call.label} geht jetzt nicht');
    }
    _add(ContractBid(player, call));
    if (raises) return;
    if (board.result case final result?) _endRound(result);
    if (board.step != ContractStep.discard) return;
    _hands[board.declarer].addAll(_talon);
    _add(ContractTalonTaken(board.declarer, _talon));
  }

  /// Was [player] gerade ansagen dürfte.
  List<ContractCall> biddable(int player) =>
      contractBiddable(board, player, _hands[player]);

  /// Legt zwei Karten ab. Sie zählen für niemanden.
  void discard(int player, List<Card> cards) {
    _check(player, ContractStep.discard);
    if (cards.toSet().length != seats.talonSize ||
        !contractDiscardable(board, _hands[player]).toSet().containsAll(
              cards,
            )) {
      throw IllegalMoveException('Diese Karten lassen sich nicht ablegen');
    }
    _hands[player].removeWhere(cards.contains);
    _add(ContractDiscarded(player, List.of(cards)));
  }

  /// Spritzt oder spritzt zurück; ohne [said] „weiter“.
  void kontra(int player, {required bool said}) {
    _check(player, ContractStep.kontra);
    _add(ContractDoubled(player, said: said));
  }

  /// Meldet 66 Augen und beendet damit die Runde. Mit [card] wird zugleich ein
  /// Paar angesagt, dessen Augen schon mitzählen.
  void claim(int player, [Card? card]) {
    _check(player, ContractStep.play);
    if (!board.canClaim(player)) {
      throw IllegalMoveException('66 melden geht jetzt nicht');
    }
    if (card != null) {
      if (!_hands[player].contains(card) ||
          contractMeld(board, card, _hands[player]) == 0) {
        throw IllegalMoveException('$card gehört zu keinem Paar');
      }
      play(player, card);
      // Ein Schnapser kann mit der Ansage schon gewonnen sein.
      if (phase != SchnapsenPhase.playing) return;
    }
    _add(ContractClaimed(player));
    _endRound(board.result!);
  }

  /// Ruft „Aufgelegt“ und beendet damit die Runde: Ist das Spiel gegen die
  /// Karten der anderen nicht zu verlieren, ist es gewonnen, sonst verloren.
  void layDown(int player) {
    _check(player, ContractStep.play);
    if (!board.canLayDown(player)) {
      throw IllegalMoveException('Auflegen geht bei diesem Spiel nicht');
    }
    final proof = ContractProof(board, _hands);
    _add(
      ContractLaidDown(
        player,
        [for (final hand in _hands) List.of(hand)],
        holds: proof.holds,
        beatenBy: proof.beatenBy,
      ),
    );
    _endRound(board.result!);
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
    if (board.result == null && board.trick.length == board.trickSize) {
      final best = board.contract.winner(board.trickCards, board.trump);
      _add(ContractTrickWon(board.trick[best].player));
    }
    if (board.result case final result?) _endRound(result);
  }

  void _endRound(ContractResult result) {
    for (var p = 0; p < seats.players; p++) {
      if (board.withDeclarer(p) == result.declarerWon) {
        scores[p] += result.points;
      }
    }
    phase = scores.any((s) => s >= contractTarget)
        ? SchnapsenPhase.matchOver
        : SchnapsenPhase.roundOver;
  }
}

/// Was [player] mit [hand] gerade ansagen dürfte. Nach dem Aufnehmen des Talons
/// sind es die Spiele, auf die er noch erhöhen darf. Nach „weiter“ und nach dem
/// normalen Spiel ist es nichts mehr.
List<ContractCall> contractBiddable(
  ContractBoard board,
  int player,
  List<Card> hand,
) {
  final raises = board.step == ContractStep.discard;
  if (!raises && board.step != ContractStep.bid) return const [];
  if (!board.mayBid(player)) return const [];
  final withTalon = !raises && board.seats.talonSize > 0;
  final withCaller = board.seats.together(player, board.caller);
  return [
    for (final c in Contract.values)
      // Das normale Spiel sagt nur der Rufer von der Hand an.
      if (c == Contract.normal
          ? withTalon && withCaller
          : c.allowedFor(
              hand,
              withCaller: withCaller,
              trump: board.calledSuit!,
            ))
        for (final call in [c.plain, if (withTalon) c.fromHand])
          if (board.outbids(call)) call,
  ];
}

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
/// bleibt. Was bei einem Schnapser nicht mehr zählt, lässt sich auch nicht mehr
/// ansagen.
int contractMeld(ContractBoard board, Card card, List<Card> rest) {
  if (board.trick.isNotEmpty || !board.contract.melds) return 0;
  final meld = schnapsenMeld(card, rest, board.trump!);
  return board.meldCounts(meld) ? meld : 0;
}
