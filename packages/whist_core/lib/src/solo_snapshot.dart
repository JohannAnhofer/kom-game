import 'package:card_core/card_core.dart';

import 'rules.dart';
import 'solo.dart';

/// Alles, was ein Spieler von der laufenden Partie Solo-Whist sehen darf. Der
/// Empfänger ist immer Platz 0. Fremde Karten sind nur bei der offenen Misère
/// enthalten.
class SoloSnapshot implements MatchSnapshot {
  SoloSnapshot({
    required this.seats,
    required this.rules,
    required this.roundNumber,
    required this.completedRounds,
    required this.phase,
    required this.scores,
    required this.dealer,
    required this.turnUp,
    required this.hand,
    required this.openHand,
    required this.events,
    required this.toMove,
  });

  /// Der Stand von [match] aus Sicht von Platz [seat], beim Platz hinter dem
  /// letzten für Zuschauer.
  factory SoloSnapshot.of(SoloMatch match, List<SeatInfo> seats, int seat) {
    int turned(int p) => (p - seat) % whistPlayers;
    List<T> turnedList<T>(List<T> list) => [
          for (var i = 0; i < whistPlayers; i++)
            list[(i + seat) % whistPlayers],
        ];
    return SoloSnapshot(
      seats: turnedList(seats),
      rules: match.rules,
      roundNumber: match.roundNumber,
      completedRounds: match.completedRounds,
      phase: match.phase,
      scores: turnedList(match.scores),
      dealer: turned(match.dealer),
      turnUp: match.board.turnUp,
      hand: seat < whistPlayers ? match.hand(seat) : const [],
      openHand: match.openHand,
      events: [
        for (final e in match.events)
          switch (e) {
            SoloCalled() => SoloCalled(turned(e.player), e.call),
            SoloTrumpNamed() => SoloTrumpNamed(turned(e.player), e.suit),
            SoloPlayed() => SoloPlayed(turned(e.player), e.card),
            SoloTrickWon() => SoloTrickWon(turned(e.player)),
          },
      ],
      toMove: match.toMove == null ? null : turned(match.toMove!),
    );
  }

  /// Wirft [FormatException], wenn [json] nicht verständlich ist.
  factory SoloSnapshot.fromJson(Map<String, Object?> json) => parseMessage(
        () => SoloSnapshot(
          seats: [
            for (final s in json['seats']! as List)
              SeatInfo.fromJson((s as Map).cast()),
          ],
          rules: SoloRules.fromJson((json['rules']! as Map).cast()),
          roundNumber: json['round']! as int,
          completedRounds: json['completed']! as int,
          phase: MatchPhase.values.byName(json['phase']! as String),
          scores: (json['scores']! as List).cast<int>().toList(),
          dealer: json['dealer']! as int,
          turnUp: whistDeck[json['turnUp']! as int],
          hand: [for (final id in json['hand']! as List) whistDeck[id as int]],
          openHand: switch (json['openHand']) {
            final List ids => [for (final id in ids) whistDeck[id as int]],
            _ => null,
          },
          events: [
            for (final e in json['events']! as List)
              switch (e as List) {
                ['call', final int p, final String call] =>
                  SoloCalled(p, SoloCall.values.byName(call)),
                ['trump', final int p, final int suit] =>
                  SoloTrumpNamed(p, Suit.values[suit]),
                ['play', final int p, final int id] =>
                  SoloPlayed(p, whistDeck[id]),
                ['trick', final int p] => SoloTrickWon(p),
                _ => throw FormatException('unbekanntes Ereignis: $e'),
              },
          ],
          toMove: json['toMove'] as int?,
        ),
      );

  @override
  final List<SeatInfo> seats;
  final SoloRules rules;

  /// Wie oft schon ausgeteilt wurde.
  @override
  final int roundNumber;
  final int completedRounds;
  @override
  final MatchPhase phase;
  final List<int> scores;
  final int dealer;
  final Card turnUp;
  final List<Card> hand;

  /// Die offene Hand des Spielers bei der offenen Misère, sonst `null`.
  final List<Card>? openHand;

  /// Alle Ereignisse der laufenden Runde von Anfang an.
  @override
  final List<SoloEvent> events;
  @override
  final int? toMove;

  @override
  Map<String, Object?> toJson() => {
        'seats': [for (final s in seats) s.toJson()],
        'rules': rules.toJson(),
        'round': roundNumber,
        'completed': completedRounds,
        'phase': phase.name,
        'scores': scores,
        'dealer': dealer,
        'turnUp': turnUp.id,
        'hand': [for (final c in hand) c.id],
        'openHand': openHand == null ? null : [for (final c in openHand!) c.id],
        'events': [
          for (final e in events)
            switch (e) {
              SoloCalled() => ['call', e.player, e.call.name],
              SoloTrumpNamed() => ['trump', e.player, e.suit.index],
              SoloPlayed() => ['play', e.player, e.card.id],
              SoloTrickWon() => ['trick', e.player],
            },
        ],
        'toMove': toMove,
      };
}
