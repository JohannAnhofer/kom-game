import 'package:card_core/card_core.dart';

import 'knockout.dart';
import 'rules.dart';

/// Alles, was ein Spieler von der laufenden Partie Knock-out-Whist sehen
/// darf. Der Empfänger ist immer Platz 0. Fremde Karten sind nie enthalten.
class KnockoutSnapshot implements MatchSnapshot {
  KnockoutSnapshot({
    required this.seats,
    required this.roundNumber,
    required this.phase,
    required this.standing,
    required this.graceUsed,
    required this.start,
    required this.hand,
    required this.events,
    required this.toMove,
  });

  /// Der Stand von [match] aus Sicht von Platz [seat], beim Platz hinter dem
  /// letzten für Zuschauer.
  factory KnockoutSnapshot.of(
    KnockoutMatch match,
    List<SeatInfo> seats,
    int seat,
  ) {
    final n = match.players;
    int turned(int p) => (p - seat) % n;
    return KnockoutSnapshot(
      seats: [for (var i = 0; i < n; i++) seats[(i + seat) % n]],
      roundNumber: match.roundNumber,
      phase: match.phase,
      standing: [
        for (var i = 0; i < n; i++) match.standing[(i + seat) % n],
      ],
      graceUsed: match.graceUsed,
      start: match.start.turned(seat),
      hand: seat < n ? match.hand(seat) : const [],
      events: [
        for (final e in match.events)
          switch (e) {
            KnockoutTrumpNamed() =>
              KnockoutTrumpNamed(turned(e.player), e.suit),
            KnockoutPlayed() => KnockoutPlayed(turned(e.player), e.card),
            KnockoutHeld() => KnockoutHeld(turned(e.player)),
            KnockoutTrickWon() => KnockoutTrickWon(turned(e.player)),
          },
      ],
      toMove: match.toMove == null ? null : turned(match.toMove!),
    );
  }

  /// Wirft [FormatException], wenn [json] nicht verständlich ist.
  factory KnockoutSnapshot.fromJson(Map<String, Object?> json) => parseMessage(
        () => KnockoutSnapshot(
          seats: [
            for (final s in json['seats']! as List)
              SeatInfo.fromJson((s as Map).cast()),
          ],
          roundNumber: json['round']! as int,
          phase: MatchPhase.values.byName(json['phase']! as String),
          standing: [
            for (final s in json['standing']! as List)
              KnockoutStanding.values.byName(s as String),
          ],
          graceUsed: json['graceUsed']! as bool,
          start: KnockoutStart(
            handSize: json['handSize']! as int,
            dealer: json['dealer']! as int,
            handSizes: (json['handSizes']! as List).cast<int>().toList(),
            graceUsed: json['graceWasUsed']! as bool,
            turnUp: switch (json['turnUp']) {
              final int id => whistDeck[id],
              _ => null,
            },
            chooser: json['chooser'] as int?,
            tied: (json['tied']! as List).cast<int>().toList(),
          ),
          hand: [for (final id in json['hand']! as List) whistDeck[id as int]],
          events: [
            for (final e in json['events']! as List)
              switch (e as List) {
                ['trump', final int p, final int suit] =>
                  KnockoutTrumpNamed(p, Suit.values[suit]),
                ['play', final int p, final int id] =>
                  KnockoutPlayed(p, whistDeck[id]),
                ['hold', final int p] => KnockoutHeld(p),
                ['trick', final int p] => KnockoutTrickWon(p),
                _ => throw FormatException('unbekanntes Ereignis: $e'),
              },
          ],
          toMove: json['toMove'] as int?,
        ),
      );

  @override
  final List<SeatInfo> seats;
  @override
  final int roundNumber;
  @override
  final MatchPhase phase;

  /// Wie es für jeden weitergeht. Gilt während der Runde für diese, danach
  /// für die nächste.
  final List<KnockoutStanding> standing;

  /// Ob nach dieser Runde noch Gnadenkarten möglich sind.
  final bool graceUsed;
  final KnockoutStart start;
  final List<Card> hand;

  /// Alle Ereignisse der laufenden Runde von Anfang an.
  @override
  final List<KnockoutEvent> events;
  @override
  final int? toMove;

  @override
  Map<String, Object?> toJson() => {
        'seats': [for (final s in seats) s.toJson()],
        'round': roundNumber,
        'phase': phase.name,
        'standing': [for (final s in standing) s.name],
        'graceUsed': graceUsed,
        'handSize': start.handSize,
        'dealer': start.dealer,
        'handSizes': start.handSizes,
        'graceWasUsed': start.graceUsed,
        'turnUp': start.turnUp?.id,
        'chooser': start.chooser,
        'tied': start.tied,
        'hand': [for (final c in hand) c.id],
        'events': [
          for (final e in events)
            switch (e) {
              KnockoutTrumpNamed() => ['trump', e.player, e.suit.index],
              KnockoutPlayed() => ['play', e.player, e.card.id],
              KnockoutHeld() => ['hold', e.player],
              KnockoutTrickWon() => ['trick', e.player],
            },
        ],
        'toMove': toMove,
      };
}
