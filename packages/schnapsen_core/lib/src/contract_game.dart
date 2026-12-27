import 'dart:math';

import 'package:card_core/card_core.dart';

import 'contract.dart';
import 'contract_board.dart';
import 'contract_bots.dart';
import 'contract_match.dart';
import 'contract_snapshot.dart';
import 'match.dart' show SchnapsenPhase;
import 'rules.dart';

/// Berechnet den Zug eines Bots.
typedef ContractThinking = Future<ContractMove> Function(
  ContractBot bot,
  ContractView view,
);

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
class ContractGame extends TableGame {
  const ContractGame(
    this.seats, {
    required this.createBot,
    this.think = _thinkNow,
    this.resume,
    this.other,
  });

  static const threeId = 'schnapsen3';
  static const fourId = 'schnapsen4';

  static Future<ContractMove> _thinkNow(
    ContractBot bot,
    ContractView view,
  ) async =>
      bot.chooseMove(view);

  final ContractSeats seats;
  final ContractBot Function() createBot;
  final ContractThinking think;

  /// Setzt eine gespeicherte Partie fort, statt eine neue zu beginnen.
  final ContractMatch Function(Random random)? resume;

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
  TableMatch begin(int size, Random random) => _ContractTableMatch(
        resume?.call(random) ??
            ContractMatch(
              seats,
              firstDealer: random.nextInt(seats.players),
              random: random,
            ),
        [for (var i = 0; i < seats.players; i++) createBot()],
        think,
      );
}

class _ContractTableMatch extends TableMatch {
  _ContractTableMatch(this._match, this._bots, this._think);

  final ContractMatch _match;
  final List<ContractBot> _bots;
  final ContractThinking _think;

  @override
  void nextRound() => _match.startNextRound();

  @override
  bool get isRoundOver => _match.phase == SchnapsenPhase.roundOver;

  @override
  bool get isOver => _match.phase == SchnapsenPhase.matchOver;

  @override
  MoveTime get time => (_match.roundNumber, _match.events.length);

  @override
  int? get toMove => _match.toMove;

  @override
  Iterable<int> get awaited => [if (_match.toMove case final p?) p];

  @override
  void move(int seat, MoveMessage message) =>
      ContractMoveMessage.parse(message).applyTo(_match, seat);

  @override
  Duration displayTime(int from) => _match.events
      .skip(from)
      .fold(Duration.zero, (time, e) => time + contractShowTime(e));

  @override
  Future<void Function()> think(int seat) async {
    final move = await _think(_bots[seat], ContractView.of(_match, seat));
    return () => move.applyTo(_match, seat);
  }

  @override
  Map<String, Object?> view(int seat, List<SeatInfo> seats) =>
      ContractSnapshot.of(_match, seats, seat).toJson();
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
