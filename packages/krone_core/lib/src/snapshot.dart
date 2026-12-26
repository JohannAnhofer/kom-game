import 'package:card_core/card_core.dart';

import 'events.dart';
import 'match.dart';
import 'question.dart';
import 'rules.dart';
import 'situation.dart';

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
    required this.question,
    required this.lockedFor,
    required this.bans,
    required this.spent,
    required this.dragonOnly,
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
      question: match.round.question?.player == seat
          ? match.round.question!.seenBy(seat, n)
          : null,
      lockedFor: fromHere([
        for (var p = 0; p < n; p++) match.round.lockedFor(p),
      ]),
      bans: match.round.bansFor(seat),
      spent: match.round.spent,
      dragonOnly: match.round.situation(seat).dragonOnly,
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
          question: switch (json['question']) {
            null => null,
            final q => KroneQuestion.fromJson((q as Map).cast()),
          },
          lockedFor: (json['locked']! as List).cast<int>().toList(),
          bans: {
            for (final b in json['bans']! as List)
              kroneDeck[(b as List)[0] as int]: b[1] as int,
          },
          spent: {
            for (final id in json['spent']! as List) kroneDeck[id as int]
          },
          dragonOnly: json['dragonOnly']! as bool,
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

  /// Was der Empfänger gerade entscheiden muss.
  final KroneQuestion? question;

  /// So viele Stiche muss jeder noch aussetzen.
  final List<int> lockedFor;

  /// Karten, die der Empfänger nicht legen darf, und wie viele Stiche noch.
  final Map<Card, int> bans;

  /// Karten, deren Fähigkeit verbraucht ist.
  final Set<Card> spent;

  /// Der Empfänger ist gesperrt oder übersprungen.
  final bool dragonOnly;

  /// Was der Empfänger gerade legen darf.
  KroneSituation get situation => KroneSituation(
        toBeat: kroneToBeat(events),
        spent: spent,
        bans: bans.keys.toList(),
        copyable: kroneCopyable(events),
        dragonOnly: dragonOnly,
      );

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
        'question': question?.toJson(),
        'locked': lockedFor,
        'bans': [
          for (final MapEntry(key: c, value: n) in bans.entries) [c.id, n],
        ],
        'spent': [for (final c in spent) c.id],
        'dragonOnly': dragonOnly,
      };
}
