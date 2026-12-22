import '../cards.dart';
import '../combination.dart';
import '../match.dart';
import '../moves.dart';
import '../round.dart';
import '../settings.dart';

/// Version der Nachrichten zwischen Tischleitung und Spielern. Bei jeder
/// unverträglichen Änderung erhöhen.
const int tableProtocolVersion = 1;

/// Längster Name, der am Tisch angezeigt wird.
const int maxNameLength = 12;

/// Entfernt Steuerzeichen und überzählige Leerzeichen und kürzt [name].
String cleanName(String name) {
  final text = name.replaceAll(RegExp(r'[\s\p{C}]+', unicode: true), ' ');
  return String.fromCharCodes(text.trim().runes.take(maxNameLength)).trim();
}

/// Warum jemand nicht an den Tisch darf.
enum Rejection {
  version,
  full,
  running,

  /// Dasselbe Gerät hat sich mit einer neueren Verbindung hingesetzt.
  elsewhere,
}

/// Wie ein Platz gerade besetzt ist.
enum SeatStatus {
  present,

  /// Verbindung weg, der Platz bleibt reserviert.
  away,

  /// Hier spielt von Anfang an die KI.
  bot,

  /// Die KI spielt für jemanden, der gegangen oder zu lange weg ist.
  replaced,
}

/// Ein Platz aus Sicht der Mitspieler.
class SeatInfo {
  const SeatInfo(this.name, this.status);

  factory SeatInfo.fromJson(Map<String, Object?> json) => SeatInfo(
        json['name']! as String,
        SeatStatus.values.byName(json['status']! as String),
      );

  final String name;
  final SeatStatus status;

  Map<String, Object?> toJson() => {'name': name, 'status': status.name};
}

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

/// Der Tisch vor der Partie.
class LobbyView {
  const LobbyView({
    required this.people,
    required this.you,
    required this.size,
    required this.rules,
  });

  factory LobbyView.fromJson(Map<String, Object?> json) => LobbyView(
        people: [
          for (final s in json['people']! as List)
            SeatInfo.fromJson((s as Map).cast()),
        ],
        you: json['you']! as int,
        size: json['size']! as int,
        rules: rulesFromJson((json['rules']! as Map).cast()),
      );

  /// Alle Menschen am Tisch, der Gastgeber zuerst.
  final List<SeatInfo> people;

  /// Eigener Index in [people].
  final int you;

  /// Plätze insgesamt; freie übernimmt die KI.
  final int size;
  final RuleSettings rules;

  Map<String, Object?> toJson() => {
        'people': [for (final s in people) s.toJson()],
        'you': you,
        'size': size,
        'rules': rulesToJson(rules),
      };
}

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
class TableSnapshot {
  TableSnapshot({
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

  /// Der Stand von [match] aus Sicht von Platz [seat].
  factory TableSnapshot.of(Match match, List<SeatInfo> seats, int seat) {
    final n = match.playerCount;
    int turned(int p) => (p - seat + n) % n;
    int original(int p) => (p + seat) % n;
    final round = match.round;
    final own = match.exchanges
        .where((e) => e.from == seat || e.to == seat)
        .firstOrNull;
    return TableSnapshot(
      seats: [for (var p = 0; p < n; p++) seats[original(p)]],
      rules: match.settings,
      roundNumber: match.roundNumber,
      phase: match.phase,
      scores: [for (var p = 0; p < n; p++) match.scores[original(p)]],
      lastFinishOrder: match.lastFinishOrder?.map(turned).toList(),
      hand: match.hand(seat),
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

  factory TableSnapshot.fromJson(Map<String, Object?> json) {
    final rules = rulesFromJson((json['rules']! as Map).cast());
    final deck = buildPacks(rules.packs);
    List<Card> cards(Object? ids) =>
        [for (final id in ids! as List) deck[id as int]];
    final exchange = json['exchange'] as Map?;
    return TableSnapshot(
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
            ['done', final int p, final int place] => FinishedEvent(p, place),
            _ => throw FormatException('unbekanntes Ereignis: $e'),
          },
      ],
      toMove: json['toMove'] as int?,
    );
  }

  final List<SeatInfo> seats;
  final RuleSettings rules;
  final int roundNumber;
  final MatchPhase phase;
  final List<int> scores;
  final List<int>? lastFinishOrder;
  final List<Card> hand;
  final List<int> handSizes;
  final ExchangeView? exchange;

  /// Wer noch Karten zurückgeben muss.
  final List<int> returning;

  /// Alle Ereignisse der laufenden Runde von Anfang an.
  final List<RoundEvent> events;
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

/// Nachrichten der Tischleitung an einen Spieler.
sealed class HostMessage {
  const HostMessage();

  /// Wirft [FormatException], wenn [json] nicht verständlich ist.
  static HostMessage parse(Map<String, Object?> json) => _parsed(() {
        final body = (json['body'] as Map?)?.cast<String, Object?>();
        return switch (json['type']) {
          'rejected' => RejectedMessage(
              Rejection.values.byName(json['reason']! as String),
            ),
          'lobby' => LobbyMessage(LobbyView.fromJson(body!)),
          'table' => SnapshotMessage(TableSnapshot.fromJson(body!)),
          'closed' => const ClosedMessage(),
          final other => throw FormatException('unbekannte Nachricht: $other'),
        };
      });

  Map<String, Object?> toJson() => switch (this) {
        RejectedMessage(:final reason) => {
            'type': 'rejected',
            'reason': reason.name,
          },
        LobbyMessage(:final lobby) => {'type': 'lobby', 'body': lobby.toJson()},
        SnapshotMessage(:final table) => {
            'type': 'table',
            'body': table.toJson(),
          },
        ClosedMessage() => {'type': 'closed'},
      };
}

class RejectedMessage extends HostMessage {
  const RejectedMessage(this.reason);
  final Rejection reason;
}

class LobbyMessage extends HostMessage {
  const LobbyMessage(this.lobby);
  final LobbyView lobby;
}

class SnapshotMessage extends HostMessage {
  const SnapshotMessage(this.table);
  final TableSnapshot table;
}

/// Der Gastgeber hat den Tisch geschlossen.
class ClosedMessage extends HostMessage {
  const ClosedMessage();
}

/// Nachrichten eines Spielers an die Tischleitung.
///
/// Spielzüge nennen Runde und Zahl der bekannten Ereignisse ([at]), damit ein
/// verspäteter Zug nicht für eine spätere Lage gilt.
sealed class PlayerMessage {
  const PlayerMessage();

  /// Wirft [FormatException], wenn [json] nicht verständlich ist.
  static PlayerMessage parse(Map<String, Object?> json) => _parsed(() {
        List<int> cards() => (json['cards']! as List).cast<int>().toList();
        MoveTime at() => (json['round']! as int, json['events']! as int);
        return switch (json['type']) {
          'hello' => HelloMessage(
              version: json['version']! as int,
              name: json['name']! as String,
              token: json['token']! as String,
            ),
          'play' => PlayMessage(at(), cards()),
          'pass' => PassMessage(at()),
          'return' => ReturnMessage(at(), cards()),
          'leave' => const LeaveMessage(),
          final other => throw FormatException('unbekannte Nachricht: $other'),
        };
      });

  Map<String, Object?> toJson() => switch (this) {
        HelloMessage(:final version, :final name, :final token) => {
            'type': 'hello',
            'version': version,
            'name': name,
            'token': token,
          },
        PlayMessage(:final at, :final cards) => {
            'type': 'play',
            'round': at.$1,
            'events': at.$2,
            'cards': cards,
          },
        PassMessage(:final at) => {
            'type': 'pass',
            'round': at.$1,
            'events': at.$2,
          },
        ReturnMessage(:final at, :final cards) => {
            'type': 'return',
            'round': at.$1,
            'events': at.$2,
            'cards': cards,
          },
        LeaveMessage() => {'type': 'leave'},
      };
}

/// Runde und Zahl der Ereignisse, auf die sich ein Zug bezieht.
typedef MoveTime = (int round, int events);

/// Erste Nachricht jeder Verbindung.
class HelloMessage extends PlayerMessage {
  const HelloMessage({
    this.version = tableProtocolVersion,
    required this.name,
    required this.token,
  });
  final int version;
  final String name;

  /// Geheime Kennung des Geräts: Wer sie kennt, bekommt nach einem Abbruch
  /// seinen Platz zurück. Andere Spieler sehen sie nie.
  final String token;
}

class PlayMessage extends PlayerMessage {
  const PlayMessage(this.at, this.cards);
  final MoveTime at;
  final List<int> cards;
}

class PassMessage extends PlayerMessage {
  const PassMessage(this.at);
  final MoveTime at;
}

class ReturnMessage extends PlayerMessage {
  const ReturnMessage(this.at, this.cards);
  final MoveTime at;
  final List<int> cards;
}

class LeaveMessage extends PlayerMessage {
  const LeaveMessage();
}

/// Falsch aufgebaute Nachrichten aus dem Netz sollen immer als
/// [FormatException] ankommen, egal an welcher Stelle sie scheitern.
T _parsed<T>(T Function() parse) {
  try {
    return parse();
  } on FormatException {
    rethrow;
  } catch (e) {
    throw FormatException('unlesbare Nachricht: $e');
  }
}
