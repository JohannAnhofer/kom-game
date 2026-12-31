import 'package:card_core/card_core.dart';

import 'effects.dart';
import 'events.dart';
import 'match.dart';
import 'question.dart';
import 'rules.dart';
import 'situation.dart';

/// Alles, was ein Spieler von der laufenden Partie sehen darf. Der Empfänger
/// ist immer Platz 0. Fremde Karten sind nie enthalten.
class KroneSnapshot implements MatchSnapshot {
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
    required this.situation,
    required this.bans,
    required this.statuses,
    required this.laid,
    required this.seating,
    this.uses = const {},
    this.closed = const {},
  });

  /// Der Stand von [match] aus Sicht von Platz [seat], beim Platz hinter dem
  /// letzten für Zuschauer.
  factory KroneSnapshot.of(KroneMatch match, List<SeatInfo> seats, int seat) {
    final n = match.players;
    int turned(int p) => (p - seat) % n;
    List<T> fromHere<T>(List<T> all) =>
        [for (var i = 0; i < n; i++) all[(i + seat) % n]];
    final question = match.round.question;
    // Sonst verriete die Pause, wer den Runenschild oder eine Statue hat.
    final secret =
        question != null && question.isSecret && question.player != seat;
    return KroneSnapshot(
      seats: fromHere(seats),
      rules: match.rules,
      roundNumber: match.roundNumber,
      phase: match.phase,
      dealer: turned(match.dealer),
      scores: fromHere(match.scores),
      lastFinishOrder: match.lastFinishOrder?.map(turned).toList(),
      dealtSizes: fromHere(match.dealtSizes),
      hand: seat < n ? match.round.hand(seat) : const [],
      events: [for (final e in match.round.events) e.seenBy(seat, n)],
      toMove: match.toMove == null || secret ? null : turned(match.toMove!),
      question: question?.player == seat ? question!.seenBy(seat, n) : null,
      situation:
          seat < n ? match.round.outlook(seat) : match.round.publicSituation,
      bans: match.round.bansFor(seat),
      statuses: [for (final s in match.round.statuses) s.seenBy(seat, n)],
      laid: fromHere([for (var p = 0; p < n; p++) match.round.laidBy(p)]),
      seating: match.round.seating.map(turned).toList(),
      uses: match.round.uses,
      closed: match.round.closed,
    );
  }

  /// Wirft [FormatException], wenn [json] nicht verständlich ist.
  factory KroneSnapshot.fromJson(Map<String, Object?> json) => parseMessage(() {
        final events = [
          for (final e in json['events']! as List)
            KroneEvent.fromJson(e as List),
        ];
        return KroneSnapshot(
          seats: [
            for (final s in json['seats']! as List)
              SeatInfo.fromJson((s as Map).cast()),
          ],
          rules: KroneRules.fromJson((json['rules']! as Map).cast()),
          roundNumber: json['round']! as int,
          phase: MatchPhase.values.byName(json['phase']! as String),
          dealer: json['dealer']! as int,
          scores: (json['scores']! as List).cast<int>().toList(),
          lastFinishOrder: (json['order'] as List?)?.cast<int>().toList(),
          dealtSizes: (json['dealt']! as List).cast<int>().toList(),
          hand: [for (final id in json['hand']! as List) kroneDeck[id as int]],
          events: events,
          toMove: json['toMove'] as int?,
          question: switch (json['question']) {
            null => null,
            final q => KroneQuestion.fromJson((q as Map).cast()),
          },
          situation: KroneSituation.fromJson(
            (json['now']! as Map).cast(),
            events,
          ),
          bans: {
            for (final b in json['bans']! as List)
              kroneDeck[(b as List)[0] as int]: b[1] as int,
          },
          statuses: [
            for (final s in json['statuses']! as List)
              KroneStatus.fromJson(s as List),
          ],
          laid: [
            for (final ids in json['laid']! as List)
              [for (final id in ids as List) kroneDeck[id as int]],
          ],
          seating: (json['seating']! as List).cast<int>().toList(),
          uses: {
            for (final u in json['uses'] as List? ?? const [])
              kroneDeck[(u as List)[0] as int]: u[1] as int,
          },
          closed: {
            for (final id in json['closed'] as List? ?? const [])
              kroneDeck[id as int],
          },
        );
      });

  @override
  final List<SeatInfo> seats;
  final KroneRules rules;
  @override
  final int roundNumber;
  @override
  final MatchPhase phase;
  final int dealer;
  final List<int> scores;

  /// Platzierung der letzten abgeschlossenen Runde (Platz 1 zuerst).
  final List<int>? lastFinishOrder;

  /// Handkarten jedes Spielers gleich nach dem Austeilen.
  final List<int> dealtSizes;
  final List<Card> hand;

  /// Alle Ereignisse der laufenden Runde von Anfang an.
  @override
  final List<KroneEvent> events;

  /// Wer am Zug ist. Auch in einer laufenden Runde `null`, solange jemand anderes
  /// überlegt, ob er den Runenschild zieht.
  @override
  final int? toMove;

  /// Was der Empfänger gerade entscheiden muss.
  final KroneQuestion? question;

  /// Was der Empfänger gerade legen darf, vielleicht auch außer der Reihe.
  final KroneSituation situation;

  /// Karten, die der Empfänger nicht legen darf, und wie viele Stiche noch.
  final Map<Card, int> bans;

  /// Alle laufenden Wirkungen außer verbotenen Karten.
  final List<KroneStatus> statuses;

  /// Karten, die offen vor den Spielern liegen. Der Klabautermann zählt trotzdem
  /// zur Hand.
  final List<List<Card>> laid;

  /// Die Spieler in der Reihenfolge, in der sie dran sind.
  final List<int> seating;

  /// So oft lassen sich Karten aus [laid] noch nutzen, wenn es sich zählen
  /// lässt, siehe `KroneRound.uses`.
  final Map<Card, int> uses;

  /// Orte aus [laid], die verdeckt neben dem aktiven liegen.
  final Set<Card> closed;

  /// So viele Stiche muss [player] noch aussetzen.
  int lockedFor(int player) => [
        0,
        for (final s in statuses)
          if (s.player == player && s.mark == KroneMark.locked) s.rounds,
      ].last;

  @override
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
        'now': situation.toJson(),
        'bans': [
          for (final MapEntry(key: c, value: n) in bans.entries) [c.id, n],
        ],
        'statuses': [for (final s in statuses) s.toJson()],
        'laid': [
          for (final cards in laid) [for (final c in cards) c.id],
        ],
        'seating': seating,
        if (uses.isNotEmpty)
          'uses': [
            for (final MapEntry(key: c, value: n) in uses.entries) [c.id, n],
          ],
        if (closed.isNotEmpty) 'closed': [for (final c in closed) c.id],
      };
}
