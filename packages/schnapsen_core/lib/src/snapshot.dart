import 'package:card_core/card_core.dart';

import 'board.dart';
import 'match.dart';
import 'rules.dart';

/// Alles, was ein Spieler von der laufenden Partie sehen darf. Der Empfänger
/// ist immer Platz 0. Die Handkarten des Gegners sind nie enthalten, was er
/// gezogen hat, erst nach der Runde.
class SchnapsenSnapshot implements MatchSnapshot {
  SchnapsenSnapshot({
    required this.seats,
    required this.roundNumber,
    required this.phase,
    required this.scores,
    required this.dealer,
    required this.turnUp,
    required this.hand,
    required this.events,
    required this.toMove,
    this.talon,
  });

  /// Der Stand von [match] aus Sicht von Platz [seat], beim Platz hinter dem
  /// letzten für Zuschauer.
  factory SchnapsenSnapshot.of(
    SchnapsenMatch match,
    List<SeatInfo> seats,
    int seat,
  ) {
    int turned(int p) => (p - seat) % schnapsenPlayers;
    final own = seat % schnapsenPlayers;
    return SchnapsenSnapshot(
      seats: [seats[own], seats[1 - own]],
      roundNumber: match.roundNumber,
      phase: match.phase,
      scores: [match.scores[own], match.scores[1 - own]],
      dealer: turned(match.dealer),
      turnUp: match.turnUp,
      hand: seat < schnapsenPlayers ? match.hand(seat) : const [],
      events: [
        for (final e in match.eventsFor(seat))
          switch (e) {
            SchnapsenPlayed() =>
              SchnapsenPlayed(turned(e.player), e.card, meld: e.meld),
            SchnapsenTrickWon() => SchnapsenTrickWon(turned(e.player)),
            SchnapsenDrew() => SchnapsenDrew(turned(e.player), e.card),
            SchnapsenSwapped() => SchnapsenSwapped(turned(e.player)),
            SchnapsenClosed() => SchnapsenClosed(turned(e.player)),
            SchnapsenClaimed() => SchnapsenClaimed(turned(e.player)),
          },
      ],
      toMove: match.toMove == null ? null : turned(match.toMove!),
      talon: match.revealedTalon,
    );
  }

  /// Wirft [FormatException], wenn [json] nicht verständlich ist.
  factory SchnapsenSnapshot.fromJson(Map<String, Object?> json) => parseMessage(
        () => SchnapsenSnapshot(
          seats: [
            for (final s in json['seats']! as List)
              SeatInfo.fromJson((s as Map).cast()),
          ],
          roundNumber: json['round']! as int,
          phase: MatchPhase.values.byName(json['phase']! as String),
          scores: (json['scores']! as List).cast<int>().toList(),
          dealer: json['dealer']! as int,
          turnUp: schnapsenDeck[json['turnUp']! as int],
          hand: [
            for (final id in json['hand']! as List) schnapsenDeck[id as int],
          ],
          events: [
            for (final e in json['events']! as List)
              switch (e as List) {
                ['play', final int p, final int id, final int meld] =>
                  SchnapsenPlayed(p, schnapsenDeck[id], meld: meld),
                ['trick', final int p] => SchnapsenTrickWon(p),
                ['draw', final int p, final int? id] =>
                  SchnapsenDrew(p, id == null ? null : schnapsenDeck[id]),
                ['swap', final int p] => SchnapsenSwapped(p),
                ['close', final int p] => SchnapsenClosed(p),
                ['claim', final int p] => SchnapsenClaimed(p),
                _ => throw FormatException('unbekanntes Ereignis: $e'),
              },
          ],
          toMove: json['toMove'] as int?,
          talon: switch (json['talon']) {
            null => null,
            final ids => [
                for (final id in ids as List) schnapsenDeck[id as int]
              ],
          },
        ),
      );

  @override
  final List<SeatInfo> seats;
  @override
  final int roundNumber;
  @override
  final MatchPhase phase;

  /// Eigene Punkte und die des Gegners.
  final List<int> scores;
  final int dealer;

  /// Die beim Austeilen aufgedeckte Trumpfkarte.
  final Card turnUp;
  final List<Card> hand;

  /// Alle Ereignisse der laufenden Runde von Anfang an.
  @override
  final List<SchnapsenEvent> events;
  @override
  final int? toMove;

  /// Was im Talon liegen geblieben ist, die offene Trumpfkarte zuletzt; `null`,
  /// solange die Runde läuft.
  final List<Card>? talon;

  /// Die eigenen Karten gleich nach dem Austeilen.
  List<Card> get dealtHand {
    final cards = [...hand];
    for (final e in events.reversed.where((e) => e.player == 0)) {
      switch (e) {
        case SchnapsenPlayed(:final card):
          cards.add(card);
        case SchnapsenDrew(:final card):
          cards.remove(card);
        case SchnapsenSwapped():
          cards
            ..remove(turnUp)
            ..add(schnapsenCard(turnUp.suit, Rank.jack));
        case SchnapsenTrickWon() || SchnapsenClosed() || SchnapsenClaimed():
          break;
      }
    }
    return cards;
  }

  @override
  Map<String, Object?> toJson() => {
        'seats': [for (final s in seats) s.toJson()],
        'round': roundNumber,
        'phase': phase.name,
        'scores': scores,
        'dealer': dealer,
        'turnUp': turnUp.id,
        'hand': [for (final c in hand) c.id],
        'events': [
          for (final e in events)
            switch (e) {
              SchnapsenPlayed() => ['play', e.player, e.card.id, e.meld],
              SchnapsenTrickWon() => ['trick', e.player],
              SchnapsenDrew() => ['draw', e.player, e.card?.id],
              SchnapsenSwapped() => ['swap', e.player],
              SchnapsenClosed() => ['close', e.player],
              SchnapsenClaimed() => ['claim', e.player],
            },
        ],
        'toMove': toMove,
        'talon': talon == null ? null : [for (final c in talon!) c.id],
      };
}
