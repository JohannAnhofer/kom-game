import 'package:card_core/card_core.dart';

import 'events.dart';
import 'match.dart';
import 'rules.dart';

/// Alles, was ein Spieler von der laufenden Partie sehen darf. Der Empfänger
/// ist immer Platz 0. Fremde Karten sind nie enthalten.
class KroneSnapshot {
  KroneSnapshot({
    required this.seats,
    required this.rules,
    required this.roundNumber,
    required this.phase,
    required this.dealer,
    required this.scores,
    required this.lastFinishOrder,
    required this.dealtSizes,
    required this.hand,
    required this.events,
    required this.toMove,
  });

  /// Der Stand von [match] aus Sicht von Platz [seat].
  factory KroneSnapshot.of(KroneMatch match, List<SeatInfo> seats, int seat) {
    final n = match.players;
    int turned(int p) => (p - seat) % n;
    List<T> fromHere<T>(List<T> all) =>
        [for (var i = 0; i < n; i++) all[(i + seat) % n]];
    return KroneSnapshot(
      seats: fromHere(seats),
      rules: match.rules,
      roundNumber: match.roundNumber,
      phase: match.phase,
      dealer: turned(match.dealer),
      scores: fromHere(match.scores),
      lastFinishOrder: match.lastFinishOrder?.map(turned).toList(),
      dealtSizes: fromHere(match.dealtSizes),
      hand: match.round.hand(seat),
      events: [for (final e in match.round.events) e.seenBy(seat, n)],
      toMove: match.toMove == null ? null : turned(match.toMove!),
    );
  }

  /// Wirft [FormatException], wenn [json] nicht verständlich ist.
  factory KroneSnapshot.fromJson(Map<String, Object?> json) => parseMessage(
        () => KroneSnapshot(
          seats: [
            for (final s in json['seats']! as List)
              SeatInfo.fromJson((s as Map).cast()),
          ],
          rules: KroneRules.fromJson((json['rules']! as Map).cast()),
          roundNumber: json['round']! as int,
          phase: KronePhase.values.byName(json['phase']! as String),
          dealer: json['dealer']! as int,
          scores: (json['scores']! as List).cast<int>().toList(),
          lastFinishOrder: (json['order'] as List?)?.cast<int>().toList(),
          dealtSizes: (json['dealt']! as List).cast<int>().toList(),
          hand: [for (final id in json['hand']! as List) kroneDeck[id as int]],
          events: [
            for (final e in json['events']! as List)
              KroneEvent.fromJson(e as List),
          ],
          toMove: json['toMove'] as int?,
        ),
      );

  final List<SeatInfo> seats;
  final KroneRules rules;
  final int roundNumber;
  final KronePhase phase;
  final int dealer;
  final List<int> scores;

  /// Platzierung der letzten abgeschlossenen Runde (Platz 1 zuerst).
  final List<int>? lastFinishOrder;

  /// Handkarten jedes Spielers gleich nach dem Austeilen.
  final List<int> dealtSizes;
  final List<Card> hand;

  /// Alle Ereignisse der laufenden Runde von Anfang an.
  final List<KroneEvent> events;
  final int? toMove;

  Map<String, Object?> toJson() => {
        'seats': [for (final s in seats) s.toJson()],
        'rules': rules.toJson(),
        'round': roundNumber,
        'phase': phase.name,
        'dealer': dealer,
        'scores': scores,
        'order': lastFinishOrder,
        'dealt': dealtSizes,
        'hand': [for (final c in hand) c.id],
        'events': [for (final e in events) e.toJson()],
        'toMove': toMove,
      };
}
