import 'package:card_core/card_core.dart';

import 'match.dart';
import 'rules.dart';

/// Alles, was ein Spieler von der laufenden Partie sehen darf.
///
/// Die Plätze sind so gedreht, dass der Empfänger immer Platz 0 ist; Paar 0
/// ist damit immer das eigene. Fremde Karten sind nie enthalten, außer der
/// offen gezeigten Trumpfkarte.
class WhistSnapshot {
  WhistSnapshot({
    required this.seats,
    required this.rules,
    required this.roundNumber,
    required this.phase,
    required this.scores,
    this.honourPoints = const [0, 0],
    required this.dealer,
    required this.trumpCard,
    required this.hand,
    required this.events,
    required this.toMove,
  });

  /// Der Stand von [match] aus Sicht von Platz [seat].
  factory WhistSnapshot.of(WhistMatch match, List<SeatInfo> seats, int seat) {
    int turned(int p) => (p - seat + whistPlayers) % whistPlayers;
    return WhistSnapshot(
      seats: [
        for (var p = 0; p < whistPlayers; p++) seats[(p + seat) % whistPlayers],
      ],
      rules: match.rules,
      roundNumber: match.roundNumber,
      phase: match.phase,
      scores: [match.scores[seat % 2], match.scores[1 - seat % 2]],
      honourPoints: [
        match.honourPoints[seat % 2],
        match.honourPoints[1 - seat % 2],
      ],
      dealer: turned(match.dealer),
      trumpCard: match.trumpCard,
      hand: match.hand(seat),
      events: [
        for (final e in match.events)
          switch (e) {
            WhistPlayed() => WhistPlayed(turned(e.player), e.card),
            WhistTrickWon() => WhistTrickWon(turned(e.player)),
          },
      ],
      toMove: match.toMove == null ? null : turned(match.toMove!),
    );
  }

  /// Wirft [FormatException], wenn [json] nicht verständlich ist.
  factory WhistSnapshot.fromJson(Map<String, Object?> json) => parseMessage(
        () => WhistSnapshot(
          seats: [
            for (final s in json['seats']! as List)
              SeatInfo.fromJson((s as Map).cast()),
          ],
          rules: WhistRules.fromJson((json['rules']! as Map).cast()),
          roundNumber: json['round']! as int,
          phase: WhistPhase.values.byName(json['phase']! as String),
          scores: (json['scores']! as List).cast<int>().toList(),
          // Fehlt bei Gastgebern vor Version 0.14.
          honourPoints: (json['honourPoints'] as List?)?.cast<int>().toList() ??
              const [0, 0],
          dealer: json['dealer']! as int,
          trumpCard: whistDeck[json['trump']! as int],
          hand: [for (final id in json['hand']! as List) whistDeck[id as int]],
          events: [
            for (final e in json['events']! as List)
              switch (e as List) {
                ['play', final int p, final int id] =>
                  WhistPlayed(p, whistDeck[id]),
                ['trick', final int p] => WhistTrickWon(p),
                _ => throw FormatException('unbekanntes Ereignis: $e'),
              },
          ],
          toMove: json['toMove'] as int?,
        ),
      );

  final List<SeatInfo> seats;
  final WhistRules rules;
  final int roundNumber;
  final WhistPhase phase;

  /// Punkte des eigenen und des gegnerischen Paars.
  final List<int> scores;

  /// Punkte für Honneurs in der gerade beendeten Runde, das eigene Paar
  /// zuerst. In [scores] schon enthalten.
  final List<int> honourPoints;
  final int dealer;
  final Card trumpCard;
  final List<Card> hand;

  /// Alle Ereignisse der laufenden Runde von Anfang an.
  final List<WhistEvent> events;
  final int? toMove;

  /// Erlaubte Karten, wenn der Empfänger dran ist.
  List<Card> get legalCards => toMove == 0
      ? whistLegal(hand, whistCurrentTrick(events).firstOrNull?.card.suit)
      : const [];

  Map<String, Object?> toJson() => {
        'seats': [for (final s in seats) s.toJson()],
        'rules': rules.toJson(),
        'round': roundNumber,
        'phase': phase.name,
        'scores': scores,
        'honourPoints': honourPoints,
        'dealer': dealer,
        'trump': trumpCard.id,
        'hand': [for (final c in hand) c.id],
        'events': [
          for (final e in events)
            switch (e) {
              WhistPlayed() => ['play', e.player, e.card.id],
              WhistTrickWon() => ['trick', e.player],
            },
        ],
        'toMove': toMove,
      };
}
