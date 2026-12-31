import 'package:card_core/card_core.dart';

import 'contract.dart';
import 'contract_board.dart';
import 'contract_match.dart';
import 'rules.dart';

/// Alles, was ein Spieler von der laufenden Partie mit Ansagen sehen darf. Der
/// Empfänger ist immer Platz 0.
class ContractSnapshot implements MatchSnapshot {
  ContractSnapshot({
    required this.seats,
    required this.roundNumber,
    required this.phase,
    required this.scores,
    required this.dealer,
    required this.dealt,
    required this.events,
    this.talon,
  });

  /// Der Stand von [match] aus Sicht von Platz [seat], beim Platz hinter dem
  /// letzten für Zuschauer.
  factory ContractSnapshot.of(
    ContractMatch match,
    List<SeatInfo> seats,
    int seat,
  ) {
    final n = match.seats.players;
    int turned(int p) => (p - seat + n) % n;
    return ContractSnapshot(
      seats: [for (var p = 0; p < n; p++) seats[(p + seat) % n]],
      roundNumber: match.roundNumber,
      phase: match.phase,
      scores: [for (var p = 0; p < n; p++) match.scores[(p + seat) % n]],
      dealer: turned(match.dealer),
      dealt: seat < n ? match.dealt(seat) : const [],
      events: [
        for (final e in match.eventsFor(seat))
          switch (e) {
            ContractTrumpNamed() => ContractTrumpNamed(
                turned(e.player),
                e.suit,
                turned: e.turned,
              ),
            ContractBid() => ContractBid(turned(e.player), e.call),
            ContractDoubled() =>
              ContractDoubled(turned(e.player), said: e.said),
            ContractClaimed() => ContractClaimed(turned(e.player)),
            ContractLaidDown(:final beatenBy) => ContractLaidDown(
                turned(e.player),
                [for (var p = 0; p < n; p++) e.hands[(p + seat) % n]],
                holds: e.holds,
                beatenBy: beatenBy == null
                    ? null
                    : (turned(beatenBy.$1), beatenBy.$2),
              ),
            ContractTalonTaken() =>
              ContractTalonTaken(turned(e.player), e.cards),
            ContractDiscarded() => ContractDiscarded(turned(e.player), e.cards),
            ContractPlayed() =>
              ContractPlayed(turned(e.player), e.card, meld: e.meld),
            ContractTrickWon() => ContractTrickWon(turned(e.player)),
          },
      ],
      talon: match.revealedTalon,
    );
  }

  /// Wirft [FormatException], wenn [json] nicht verständlich ist.
  factory ContractSnapshot.fromJson(Map<String, Object?> json) => parseMessage(
        () => ContractSnapshot(
          seats: [
            for (final s in json['seats']! as List)
              SeatInfo.fromJson((s as Map).cast()),
          ],
          roundNumber: json['round']! as int,
          phase: MatchPhase.values.byName(json['phase']! as String),
          scores: (json['scores']! as List).cast<int>().toList(),
          dealer: json['dealer']! as int,
          dealt: _cards(json['dealt'])!,
          events: [
            for (final e in json['events']! as List)
              switch (e as List) {
                ['trump', final int p, final String suit, final int? id] =>
                  ContractTrumpNamed(
                    p,
                    Suit.values.byName(suit),
                    turned: id == null ? null : schnapsenDeck[id],
                  ),
                ['bid', final int p] => ContractBid(p),
                ['bid', final int p, final String c, final bool hand] =>
                  ContractBid(
                    p,
                    ContractCall(Contract.values.byName(c), fromHand: hand),
                  ),
                ['double', final int p, final bool said] =>
                  ContractDoubled(p, said: said),
                ['claim', final int p] => ContractClaimed(p),
                ['open', final int p, final List hands, final bool holds] =>
                  ContractLaidDown(p, _hands(hands), holds: holds),
                [
                  'open',
                  final int p,
                  final List hands,
                  false,
                  final int taker,
                  final int id,
                ] =>
                  ContractLaidDown(
                    p,
                    _hands(hands),
                    holds: false,
                    beatenBy: (taker, schnapsenDeck[id]),
                  ),
                ['talon', final int p, final cards] =>
                  ContractTalonTaken(p, _cards(cards)),
                ['discard', final int p, final cards] =>
                  ContractDiscarded(p, _cards(cards)),
                ['play', final int p, final int id, final int meld] =>
                  ContractPlayed(p, schnapsenDeck[id], meld: meld),
                ['trick', final int p] => ContractTrickWon(p),
                _ => throw FormatException('unbekanntes Ereignis: $e'),
              },
          ],
          talon: _cards(json['talon']),
        ),
      );

  @override
  final List<SeatInfo> seats;
  @override
  final int roundNumber;
  @override
  final MatchPhase phase;
  final List<int> scores;
  final int dealer;

  /// Die eigenen ausgeteilten Karten ohne Talon.
  final List<Card> dealt;

  /// Alle Ereignisse der laufenden Runde von Anfang an.
  @override
  final List<ContractEvent> events;

  /// Was nach dem Austeilen im Talon lag; `null`, solange die Runde läuft.
  final List<Card>? talon;

  late final ContractSeats format = ContractSeats.of(seats.length);
  int get caller => format.next(dealer);

  @override
  late final int? toMove = phase == MatchPhase.playing
      ? ContractBoard.after(format, caller, events).toMove
      : null;

  static List<Card>? _cards(Object? ids) => ids == null
      ? null
      : [for (final id in ids as List) schnapsenDeck[id as int]];

  static List<List<Card>> _hands(List hands) =>
      [for (final hand in hands) _cards(hand)!];

  static List<int>? _ids(List<Card>? cards) =>
      cards == null ? null : [for (final c in cards) c.id];

  @override
  Map<String, Object?> toJson() => {
        'seats': [for (final s in seats) s.toJson()],
        'round': roundNumber,
        'phase': phase.name,
        'scores': scores,
        'dealer': dealer,
        'dealt': _ids(dealt),
        'events': [
          for (final e in events)
            switch (e) {
              ContractTrumpNamed() => [
                  'trump',
                  e.player,
                  e.suit.name,
                  e.turned?.id,
                ],
              ContractBid(:final call) => [
                  'bid',
                  e.player,
                  if (call != null) ...[call.contract.name, call.fromHand],
                ],
              ContractDoubled() => ['double', e.player, e.said],
              ContractClaimed() => ['claim', e.player],
              ContractLaidDown(:final beatenBy) => [
                  'open',
                  e.player,
                  [for (final hand in e.hands) _ids(hand)],
                  e.holds,
                  if (beatenBy case (final taker, final card)) ...[
                    taker,
                    card.id,
                  ],
                ],
              ContractTalonTaken() => ['talon', e.player, _ids(e.cards)],
              ContractDiscarded() => ['discard', e.player, _ids(e.cards)],
              ContractPlayed() => ['play', e.player, e.card.id, e.meld],
              ContractTrickWon() => ['trick', e.player],
            },
        ],
        'talon': _ids(talon),
      };
}
