import 'package:card_core/card_core.dart';

import '../combination.dart';
import '../match.dart';
import '../moves.dart';
import '../round.dart';
import '../settings.dart';

Map<String, Object?> rulesToJson(RuleSettings rules) => {
      'packs': rules.packs,
      'rounds': rules.rounds,
      'jokersAreWild': rules.jokersAreWild,
      'passIsFinal': rules.passIsFinal,
      'oneTurnPerTrick': rules.oneTurnPerTrick,
    };

RuleSettings rulesFromJson(Map<String, Object?> json) => RuleSettings(
      packs: json['packs']! as int,
      rounds: json['rounds']! as int,
      jokersAreWild: json['jokersAreWild']! as bool,
      passIsFinal: json['passIsFinal']! as bool,
      oneTurnPerTrick: json['oneTurnPerTrick']! as bool,
    );

/// Der eigene Kartentausch, wie ihn ein Spieler sehen darf.
class ExchangeView {
  const ExchangeView({
    required this.from,
    required this.to,
    required this.forced,
    required this.returned,
  });

  final int from;
  final int to;

  /// Die erzwungen abgegebenen Karten.
  final List<Card> forced;

  /// `null`, solange noch nicht zurückgegeben wurde.
  final List<Card>? returned;

  int get count => forced.length;
}

/// Alles, was ein Spieler von der laufenden Partie sehen darf.
///
/// Die Plätze sind so gedreht, dass der Empfänger immer Platz 0 ist. Fremde
/// Karten sind nie enthalten. Jeder Stand ist vollständig, daher genügt nach
/// einem Verbindungsabbruch der neueste.
class PraesidentSnapshot implements MatchSnapshot {
  PraesidentSnapshot({
    required this.seats,
    required this.rules,
    required this.roundNumber,
    required this.phase,
    required this.scores,
    required this.lastFinishOrder,
    required this.hand,
    required this.handSizes,
    required this.exchange,
    required this.returning,
    required this.events,
    required this.toMove,
  });

  /// Der Stand von [match] aus Sicht von Platz [seat], beim Platz hinter dem
  /// letzten für Zuschauer.
  factory PraesidentSnapshot.of(Match match, List<SeatInfo> seats, int seat) {
    final n = match.playerCount;
    int turned(int p) => (p - seat + n) % n;
    int original(int p) => (p + seat) % n;
    final round = match.round;
    final own = match.exchanges
        .where((e) => e.from == seat || e.to == seat)
        .firstOrNull;
    return PraesidentSnapshot(
      seats: [for (var p = 0; p < n; p++) seats[original(p)]],
      rules: match.settings,
      roundNumber: match.roundNumber,
      phase: match.phase,
      scores: [for (var p = 0; p < n; p++) match.scores[original(p)]],
      lastFinishOrder: match.lastFinishOrder?.map(turned).toList(),
      hand: seat < n ? match.hand(seat) : const [],
      handSizes: [for (var p = 0; p < n; p++) match.hand(original(p)).length],
      exchange: own == null
          ? null
          : ExchangeView(
              from: turned(own.from),
              to: turned(own.to),
              forced: own.forcedCards,
              returned: own.returnedCards,
            ),
      returning: match.phase == MatchPhase.exchange
          ? [for (final e in match.pendingReturns) turned(e.to)]
          : const [],
      events: [
        for (final e in round?.events ?? const <RoundEvent>[])
          switch (e) {
            PlayedEvent() => PlayedEvent(turned(e.player), e.combination),
            PassedEvent() =>
              PassedEvent(turned(e.player), automatic: e.automatic),
            TrickWonEvent() => TrickWonEvent(turned(e.player)),
            FinishedEvent() => FinishedEvent(turned(e.player), e.place),
          },
      ],
      toMove: round == null || round.toMove < 0 ? null : turned(round.toMove),
    );
  }

  /// Wirft [FormatException], wenn [json] nicht verständlich ist.
  factory PraesidentSnapshot.fromJson(Map<String, Object?> json) =>
      parseMessage(() {
        final rules = rulesFromJson((json['rules']! as Map).cast());
        final deck = buildPacks(rules.packs);
        List<Card> cards(Object? ids) =>
            [for (final id in ids! as List) deck[id as int]];
        final exchange = json['exchange'] as Map?;
        return PraesidentSnapshot(
          seats: [
            for (final s in json['seats']! as List)
              SeatInfo.fromJson((s as Map).cast()),
          ],
          rules: rules,
          roundNumber: json['round']! as int,
          phase: MatchPhase.values.byName(json['phase']! as String),
          scores: (json['scores']! as List).cast<int>().toList(),
          lastFinishOrder: (json['order'] as List?)?.cast<int>().toList(),
          hand: cards(json['hand']),
          handSizes: (json['handSizes']! as List).cast<int>().toList(),
          exchange: exchange == null
              ? null
              : ExchangeView(
                  from: exchange['from'] as int,
                  to: exchange['to'] as int,
                  forced: cards(exchange['forced']),
                  returned: exchange['returned'] == null
                      ? null
                      : cards(exchange['returned']),
                ),
          returning: (json['returning']! as List).cast<int>().toList(),
          events: [
            for (final e in json['events']! as List)
              switch (e as List) {
                ['play', final int p, final List<Object?> ids] => PlayedEvent(
                    p,
                    Combination.tryCreate(cards(ids), rules) ??
                        (throw const FormatException('ungültige Kombination')),
                  ),
                ['pass', final int p, final bool automatic] =>
                  PassedEvent(p, automatic: automatic),
                ['trick', final int p] => TrickWonEvent(p),
                ['done', final int p, final int place] =>
                  FinishedEvent(p, place),
                _ => throw FormatException('unbekanntes Ereignis: $e'),
              },
          ],
          toMove: json['toMove'] as int?,
        );
      });

  @override
  final List<SeatInfo> seats;
  final RuleSettings rules;
  @override
  final int roundNumber;
  @override
  final MatchPhase phase;
  final List<int> scores;
  final List<int>? lastFinishOrder;
  final List<Card> hand;
  final List<int> handSizes;
  final ExchangeView? exchange;

  /// Wer noch Karten zurückgeben muss.
  final List<int> returning;

  /// Alle Ereignisse der laufenden Runde von Anfang an.
  @override
  final List<RoundEvent> events;
  @override
  final int? toMove;

  /// Die zu schlagende Kombination; `null`, wenn neu angespielt wird.
  Combination? get current {
    for (final e in events.reversed) {
      if (e is TrickWonEvent) return null;
      if (e is PlayedEvent) return e.combination;
    }
    return null;
  }

  /// Erlaubte Züge, wenn der Empfänger dran ist.
  List<Combination> get legalPlays =>
      toMove == 0 ? legalCombinations(hand, current, rules) : const [];

  @override
  Map<String, Object?> toJson() {
    List<int> ids(Iterable<Card> cards) => [for (final c in cards) c.id];
    return {
      'seats': [for (final s in seats) s.toJson()],
      'rules': rulesToJson(rules),
      'round': roundNumber,
      'phase': phase.name,
      'scores': scores,
      'order': lastFinishOrder,
      'hand': ids(hand),
      'handSizes': handSizes,
      'exchange': switch (exchange) {
        null => null,
        final e => {
            'from': e.from,
            'to': e.to,
            'forced': ids(e.forced),
            'returned': e.returned == null ? null : ids(e.returned!),
          },
      },
      'returning': returning,
      'events': [
        for (final e in events)
          switch (e) {
            PlayedEvent() => ['play', e.player, ids(e.combination.cards)],
            PassedEvent() => ['pass', e.player, e.automatic],
            TrickWonEvent() => ['trick', e.player],
            FinishedEvent() => ['done', e.player, e.place],
          },
      ],
      'toMove': toMove,
    };
  }
}

/// Karten legen.
class PlayMessage extends MoveMessage {
  const PlayMessage(MoveTime at, List<int> cards) : super(at, name, cards);
  static const name = 'play';
}

class PassMessage extends MoveMessage {
  const PassMessage(MoveTime at) : super(at, name, const []);
  static const name = 'pass';
}

/// Karten beim Tausch zurückgeben.
class ReturnMessage extends MoveMessage {
  const ReturnMessage(MoveTime at, List<int> cards) : super(at, name, cards);
  static const name = 'return';
}
