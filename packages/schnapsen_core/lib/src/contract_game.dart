import 'dart:math';

import 'package:card_core/card_core.dart';

import 'contract.dart';
import 'contract_board.dart';
import 'contract_bots.dart';
import 'contract_match.dart';
import 'contract_snapshot.dart';
import 'rules.dart';

/// Ein Zug im Spiel mit Ansagen. Eine Ansage nennt das Spiel, von der Hand mit
/// [handSuffix], sonst steht dort „pass“.
class ContractMoveMessage extends MoveMessage {
  ContractMoveMessage(MoveTime at, ContractMove move)
      : super(
          at,
          switch (move) {
            ContractMove(:final call?) =>
              '${call.contract.name}${call.fromHand ? handSuffix : ''}',
            ContractMove(action: ContractAction.bid) => pass,
            ContractMove(action: ContractAction.kontra, said: false) =>
              noKontra,
            _ => move.action.name,
          },
          [for (final c in move.cards) c.id],
        );

  static const pass = 'pass';
  static const noKontra = 'noKontra';
  static const handSuffix = '.hand';

  /// Wirft [IllegalMoveException], wenn [message] kein Zug dieses Spiels ist.
  static ContractMove parse(MoveMessage message) {
    if (message.cards.any((id) => id < 0 || id >= schnapsenDeck.length)) {
      throw IllegalMoveException('Unbekannte Karte');
    }
    final cards = [for (final id in message.cards) schnapsenDeck[id]];
    switch (message.action) {
      case 'trump' when cards.length <= 1:
        return ContractMove.trump(cards.firstOrNull);
      case 'discard':
        return ContractMove.discard(cards);
      case 'play' when cards.length == 1:
        return ContractMove.play(cards.single);
      case 'claim' when cards.length <= 1:
        return ContractMove.claim(cards.firstOrNull);
      case 'layDown' when cards.isEmpty:
        return const ContractMove.layDown();
      case 'kontra' || noKontra:
        return ContractMove.kontra(said: message.action != noKontra);
      case pass:
        return const ContractMove.bid();
    }
    final fromHand = message.action.endsWith(handSuffix);
    final name = fromHand
        ? message.action.substring(
            0,
            message.action.length - handSuffix.length,
          )
        : message.action;
    final contract = Contract.values.asNameMap()[name];
    if (contract == null) throw IllegalMoveException('Unbekannter Zug');
    return ContractMove.bid(ContractCall(contract, fromHand: fromHand));
  }
}

/// Schnapsen mit Ansagen am gemeinsamen Tisch, zu dritt oder zu viert.
class ContractGame
    extends CardGame<ContractMatch, ContractBot, ContractView, ContractMove> {
  const ContractGame(
    this.seats, {
    required super.createBot,
    super.think,
    super.resume,
    this.other,
  });

  static const threeId = 'schnapsen3';
  static const fourId = 'schnapsen4';

  final ContractSeats seats;

  /// Das Spiel mit anderer Spielerzahl und denselben Einstellungen; ohne es
  /// bleibt die Zahl der Plätze fest.
  final TableGame Function(int size)? other;

  @override
  String get id => seats.pairs ? fourId : threeId;

  @override
  bool get hasPartners => seats.pairs;

  @override
  int get minSize => other == null ? seats.players : schnapsenPlayers;

  @override
  int get maxSize => other == null ? seats.players : ContractSeats.four.players;

  @override
  TableGame resized(int size) =>
      size == seats.players || other == null ? this : other!(size);

  @override
  Map<String, Object?> get rules => const {};

  @override
  ContractMatch newMatch(int size, Random random) =>
      ContractMatch(seats, firstDealer: random.nextInt(size), random: random);

  @override
  ContractView viewFor(ContractMatch match, int seat, ContractBot bot) =>
      ContractView.of(match, seat);

  @override
  void play(ContractMatch match, int seat, ContractMove move) =>
      move.applyTo(match, seat);

  @override
  void receive(ContractMatch match, int seat, MoveMessage message) =>
      ContractMoveMessage.parse(message).applyTo(match, seat);

  @override
  Duration showTime(ContractEvent event) => contractShowTime(event);

  @override
  ContractSnapshot snapshot(
          ContractMatch match, List<SeatInfo> seats, int seat) =>
      ContractSnapshot.of(match, seats, seat);
}

/// So lange zeigen die Geräte ein Ereignis, bevor es weitergeht.
Duration contractShowTime(ContractEvent event) => Duration(
      milliseconds: switch (event) {
        ContractTrumpNamed() => 1500,
        ContractBid(:final call) => call == null ? 700 : 1700,
        ContractDoubled(:final said) => said ? 1700 : 300,
        ContractClaimed() => 1500,
        // Genug Zeit, um die offenen Karten anzusehen.
        ContractLaidDown() => 3500,
        ContractTalonTaken() => 1400,
        ContractDiscarded() => 500,
        ContractPlayed(:final meld) => meld > 0 ? 1500 : 520,
        ContractTrickWon() => 1400,
      },
    );
