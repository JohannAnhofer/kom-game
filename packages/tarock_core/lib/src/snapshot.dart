import 'package:card_core/card_core.dart';

import 'board.dart';
import 'cards.dart';
import 'match.dart';
import 'result.dart';
import 'rules.dart';

/// Alles, was ein Spieler von der laufenden Partie Königrufen sehen darf. Der
/// Empfänger ist immer Platz 0. Weder fremde Karten noch der geheime Partner
/// sind enthalten.
class TarockSnapshot implements MatchSnapshot {
  TarockSnapshot({
    required this.seats,
    required this.rules,
    required this.roundNumber,
    required this.phase,
    required this.scores,
    required this.dealer,
    required this.hand,
    required this.events,
    required this.toMove,
  });

  /// Der Stand von [match] aus Sicht von Platz [seat], beim Platz hinter dem
  /// letzten für Zuschauer.
  factory TarockSnapshot.of(TarockMatch match, List<SeatInfo> seats, int seat) {
    int turned(int p) => (p - seat) % tarockPlayers;
    List<T> turnedList<T>(List<T> list) => [
          for (var i = 0; i < tarockPlayers; i++)
            list[(i + seat) % tarockPlayers],
        ];
    return TarockSnapshot(
      seats: turnedList(seats),
      rules: match.rules,
      roundNumber: match.roundNumber,
      phase: match.phase,
      scores: turnedList(match.scores),
      dealer: turned(match.dealer),
      hand: seat < tarockPlayers ? match.hand(seat) : const [],
      events: [
        for (final e in match.eventsFor(seat))
          switch (e) {
            TarockBid() => TarockBid(turned(e.player), e.contract),
            TarockCalled() => TarockCalled(turned(e.player), e.suit),
            TarockTalonShown() => TarockTalonShown(turned(e.player), e.cards),
            TarockTaken() => TarockTaken(turned(e.player), e.half),
            TarockGaveUp() => TarockGaveUp(turned(e.player)),
            TarockDiscarded() => TarockDiscarded(turned(e.player), e.cards),
            TarockAnnounced() => TarockAnnounced(turned(e.player), e.says),
            TarockPlayed() => TarockPlayed(turned(e.player), e.card),
            TarockOpened() =>
              TarockOpened(turned(e.player), turnedList(e.hands)),
            TarockTrickWon() => TarockTrickWon(turned(e.player)),
            TarockCounted() => TarockCounted(e.result.turned(turned)),
          },
      ],
      toMove: match.toMove == null ? null : turned(match.toMove!),
    );
  }

  /// Wirft [FormatException], wenn [json] nicht verständlich ist.
  factory TarockSnapshot.fromJson(Map<String, Object?> json) => parseMessage(
        () => TarockSnapshot(
          seats: [
            for (final s in json['seats']! as List)
              SeatInfo.fromJson((s as Map).cast()),
          ],
          rules: TarockRules.fromJson((json['rules']! as Map).cast()),
          roundNumber: json['round']! as int,
          phase: MatchPhase.values.byName(json['phase']! as String),
          scores: (json['scores']! as List).cast<int>().toList(),
          dealer: json['dealer']! as int,
          hand: _cards(json['hand']! as List),
          events: [
            for (final e in json['events']! as List)
              switch (e as List) {
                ['bid', final int p, final String? contract] => TarockBid(
                    p,
                    contract == null
                        ? null
                        : TarockContract.values.byName(contract),
                  ),
                ['king', final int p, final int suit] =>
                  TarockCalled(p, Suit.values[suit]),
                ['talon', final int p, final List cards] =>
                  TarockTalonShown(p, _cards(cards)),
                ['take', final int p, final int? half] => TarockTaken(p, half),
                ['giveUp', final int p] => TarockGaveUp(p),
                ['discard', final int p, final List cards] =>
                  TarockDiscarded(p, _cards(cards)),
                ['say', final int p, final List says] => TarockAnnounced(
                    p,
                    [for (final code in says) TarockSay.fromCode(code as int)],
                  ),
                ['play', final int p, final int id] =>
                  TarockPlayed(p, tarockDeck[id]),
                ['open', final int p, final List hands]
                    when hands.length == tarockPlayers =>
                  TarockOpened(p, [for (final h in hands) _cards(h as List)]),
                ['trick', final int p] => TarockTrickWon(p),
                ['count', final Map result] =>
                  TarockCounted(TarockResult.fromJson(result.cast())),
                _ => throw FormatException('unbekanntes Ereignis: $e'),
              },
          ],
          toMove: json['toMove'] as int?,
        ),
      );

  static List<TarockCard> _cards(List ids) =>
      [for (final id in ids) tarockDeck[id as int]];

  @override
  final List<SeatInfo> seats;
  final TarockRules rules;
  @override
  final int roundNumber;
  @override
  final MatchPhase phase;
  final List<int> scores;
  final int dealer;
  final List<TarockCard> hand;

  /// Alle Ereignisse der laufenden Runde von Anfang an.
  @override
  final List<TarockEvent> events;
  @override
  final int? toMove;

  @override
  Map<String, Object?> toJson() {
    List<int> ids(List<TarockCard> cards) => [for (final c in cards) c.id];
    return {
      'seats': [for (final s in seats) s.toJson()],
      'rules': rules.toJson(),
      'round': roundNumber,
      'phase': phase.name,
      'scores': scores,
      'dealer': dealer,
      'hand': ids(hand),
      'events': [
        for (final e in events)
          switch (e) {
            TarockBid() => ['bid', e.player, e.contract?.name],
            TarockCalled() => ['king', e.player, e.suit.index],
            TarockTalonShown() => ['talon', e.player, ids(e.cards)],
            TarockTaken() => ['take', e.player, e.half],
            TarockGaveUp() => ['giveUp', e.player],
            TarockDiscarded() => ['discard', e.player, ids(e.cards)],
            TarockAnnounced() => [
                'say',
                e.player,
                [for (final s in e.says) s.code],
              ],
            TarockPlayed() => ['play', e.player, e.card.id],
            TarockOpened() => [
                'open',
                e.player,
                [for (final h in e.hands) ids(h)],
              ],
            TarockTrickWon() => ['trick', e.player],
            TarockCounted() => ['count', e.result.toJson()],
          },
      ],
      'toMove': toMove,
    };
  }
}
