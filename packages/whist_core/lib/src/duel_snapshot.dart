import 'package:card_core/card_core.dart';

import 'duel.dart';
import 'rules.dart';

/// Alles, was ein Spieler von der laufenden Partie zu zweit sehen darf. Der
/// Empfänger ist immer Platz 0. Die Karten des Gegners sind nie enthalten, für
/// Zuschauer auch nicht, was verdeckt gezogen wurde.
class DuelSnapshot implements MatchSnapshot {
  DuelSnapshot({
    required this.seats,
    required this.rules,
    required this.roundNumber,
    required this.phase,
    required this.scores,
    required this.dealer,
    required this.trumpCard,
    required this.hand,
    required this.events,
    required this.toMove,
  });

  /// Der Stand von [match] aus Sicht von Platz [seat], beim Platz hinter dem
  /// letzten für Zuschauer.
  factory DuelSnapshot.of(DuelMatch match, List<SeatInfo> seats, int seat) {
    int turned(int p) => (p - seat) % duelPlayers;
    final own = seat % duelPlayers;
    return DuelSnapshot(
      seats: [seats[own], seats[1 - own]],
      rules: match.rules,
      roundNumber: match.roundNumber,
      phase: match.phase,
      scores: [match.scores[own], match.scores[1 - own]],
      dealer: turned(match.dealer),
      trumpCard: match.board.trumpCard,
      hand: seat < duelPlayers ? match.hand(seat) : const [],
      events: [
        for (final e in match.eventsFor(seat))
          switch (e) {
            DuelPlayed() => DuelPlayed(turned(e.player), e.card),
            DuelTrickWon() => DuelTrickWon(turned(e.player)),
            DuelDrew() =>
              DuelDrew(turned(e.player), hidden: e.hidden, next: e.next),
          },
      ],
      toMove: match.toMove == null ? null : turned(match.toMove!),
    );
  }

  /// Wirft [FormatException], wenn [json] nicht verständlich ist.
  factory DuelSnapshot.fromJson(Map<String, Object?> json) => parseMessage(
        () => DuelSnapshot(
          seats: [
            for (final s in json['seats']! as List)
              SeatInfo.fromJson((s as Map).cast()),
          ],
          rules: WhistRules.fromJson((json['rules']! as Map).cast()),
          roundNumber: json['round']! as int,
          phase: MatchPhase.values.byName(json['phase']! as String),
          scores: (json['scores']! as List).cast<int>().toList(),
          dealer: json['dealer']! as int,
          trumpCard: whistDeck[json['trump']! as int],
          hand: [for (final id in json['hand']! as List) whistDeck[id as int]],
          events: [
            for (final e in json['events']! as List)
              switch (e as List) {
                ['play', final int p, final int id] =>
                  DuelPlayed(p, whistDeck[id]),
                ['trick', final int p] => DuelTrickWon(p),
                ['draw', final int p, final int? hidden, final int? next] =>
                  DuelDrew(
                    p,
                    hidden: hidden == null ? null : whistDeck[hidden],
                    next: next == null ? null : whistDeck[next],
                  ),
                _ => throw FormatException('unbekanntes Ereignis: $e'),
              },
          ],
          toMove: json['toMove'] as int?,
        ),
      );

  @override
  final List<SeatInfo> seats;
  final WhistRules rules;
  @override
  final int roundNumber;
  @override
  final MatchPhase phase;

  /// Eigene Punkte und die des Gegners.
  final List<int> scores;
  final int dealer;

  /// Die erste aufgedeckte Karte.
  final Card trumpCard;
  final List<Card> hand;

  /// Alle Ereignisse der laufenden Runde von Anfang an.
  @override
  final List<DuelEvent> events;
  @override
  final int? toMove;

  /// Die eigenen Karten gleich nach dem Austeilen.
  List<Card> get dealtHand {
    final played = [
      for (final e in events)
        if (e is DuelPlayed && e.player == 0) e.card,
    ];
    final drawn = <Card>{};
    var open = trumpCard;
    for (final e in events.whereType<DuelDrew>()) {
      drawn.add(e.player == 0 ? open : e.hidden!);
      open = e.next ?? open;
    }
    return [
      for (final c in [...hand, ...played])
        if (!drawn.contains(c)) c,
    ];
  }

  @override
  Map<String, Object?> toJson() => {
        'seats': [for (final s in seats) s.toJson()],
        'rules': rules.toJson(),
        'round': roundNumber,
        'phase': phase.name,
        'scores': scores,
        'dealer': dealer,
        'trump': trumpCard.id,
        'hand': [for (final c in hand) c.id],
        'events': [
          for (final e in events)
            switch (e) {
              DuelPlayed() => ['play', e.player, e.card.id],
              DuelTrickWon() => ['trick', e.player],
              DuelDrew() => ['draw', e.player, e.hidden?.id, e.next?.id],
            },
        ],
        'toMove': toMove,
      };
}
