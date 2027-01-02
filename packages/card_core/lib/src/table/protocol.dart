import '../cards.dart';
import 'pictures.dart';
import 'table_game.dart';
import 'taunts.dart';

/// Version der Nachrichten zwischen Tischleitung und Spielern. Bei jeder
/// unverträglichen Änderung erhöhen.
const int tableProtocolVersion = 11;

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

  /// Auf dem Online-Server gibt es keinen Tisch mit diesem Code (mehr).
  unknown,

  /// Der Online-Server hat gerade keinen Platz für einen weiteren Tisch.
  crowded,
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
  const SeatInfo(this.name, this.status, {this.picture});

  factory SeatInfo.fromJson(Map<String, Object?> json) => SeatInfo(
        json['name']! as String,
        SeatStatus.values.byName(json['status']! as String),
        picture: json['picture'] as String?,
      );

  final String name;
  final SeatStatus status;

  /// Eine Figur aus [playerFaces] oder [PhotoMessage.id] eines Fotos, sonst
  /// `null`.
  final String? picture;

  Map<String, Object?> toJson() => {
        'name': name,
        'status': status.name,
        if (picture case final picture?) 'picture': picture,
      };
}

/// Der Tisch vor der Partie.
class LobbyView {
  const LobbyView({
    required this.people,
    required this.you,
    required this.size,
    required this.game,
    required this.rules,
    this.partner,
    required this.minSize,
    required this.maxSize,
    required this.hasPartners,
    this.takesPictures = false,
    this.code,
  });

  factory LobbyView.fromJson(Map<String, Object?> json) => LobbyView(
        people: [
          for (final s in json['people']! as List)
            SeatInfo.fromJson((s as Map).cast()),
        ],
        you: json['you']! as int,
        size: json['size']! as int,
        game: json['game']! as String,
        rules: (json['rules']! as Map).cast(),
        partner: json['partner'] as int?,
        minSize: json['minSize']! as int,
        maxSize: json['maxSize']! as int,
        hasPartners: json['hasPartners']! as bool,
        takesPictures: json['takesPictures'] as bool? ?? false,
        code: json['code'] as String?,
      );

  /// Steht in [you], wenn der Empfänger keinen Platz hat.
  static const watcher = -1;

  /// Alle Menschen am Tisch, der Gastgeber zuerst. Nur für Zuschauer kann
  /// niemand da sein.
  final List<SeatInfo> people;

  /// Eigener Index in [people] oder [watcher].
  final int you;

  /// Plätze insgesamt; freie übernimmt die KI.
  final int size;

  /// [TableGame.id] des Spiels und seine Regeln.
  final String game;
  final Map<String, Object?> rules;

  /// Index in [people] von dem, der mit dem Gastgeber zusammenspielt; `null`,
  /// wenn das die KI ist oder das Spiel keine Partner hat.
  final int? partner;

  /// Wie viele Plätze der Gastgeber einstellen kann.
  final int minSize;
  final int maxSize;

  /// Ob je zwei Plätze zusammenspielen.
  final bool hasPartners;

  /// Ob die Tischleitung eine [PictureMessage] versteht. Vor Version 0.36 der
  /// App kannte sie das nicht, und der Server warf jeden mit einem Foto hinaus.
  final bool takesPictures;

  /// Code zum Beitreten; nur an Tischen auf dem Online-Server gesetzt.
  final String? code;

  /// Der Gastgeber sitzt immer vorne. Den Tisch ohne eigenen Platz leitet das
  /// Gerät, auf dem er läuft.
  bool get youLead => you <= 0;

  Map<String, Object?> toJson() => {
        'people': [for (final s in people) s.toJson()],
        'you': you,
        'size': size,
        'game': game,
        'rules': rules,
        'partner': partner,
        'minSize': minSize,
        'maxSize': maxSize,
        'hasPartners': hasPartners,
        'takesPictures': takesPictures,
        'code': code,
      };
}

/// Nachrichten der Tischleitung an einen Spieler.
sealed class HostMessage {
  const HostMessage();

  /// Wirft [FormatException], wenn [json] nicht verständlich ist.
  static HostMessage parse(Map<String, Object?> json) => parseMessage(() {
        final body = (json['body'] as Map?)?.cast<String, Object?>();
        return switch (json['type']) {
          'rejected' => RejectedMessage(
              Rejection.values.byName(json['reason']! as String),
            ),
          'lobby' => LobbyMessage(LobbyView.fromJson(body!)),
          'table' => SnapshotMessage(
              json['game']! as String,
              body!,
              youLead: json['youLead']! as bool,
            ),
          'said' => SaidMessage(
              json['seat']! as int,
              Taunt.values.byName(json['taunt']! as String),
            ),
          'photo' => switch (json['data']) {
              final String data when isPhoto(data) =>
                PhotoMessage(json['id']! as String, data),
              _ => throw const FormatException('kein Foto'),
            },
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
        SnapshotMessage(:final game, :final body, :final youLead) => {
            'type': 'table',
            'game': game,
            'youLead': youLead,
            'body': body,
          },
        SaidMessage(:final seat, :final taunt) => {
            'type': 'said',
            'seat': seat,
            'taunt': taunt.name,
          },
        PhotoMessage(:final id, :final data) => {
            'type': 'photo',
            'id': id,
            'data': data,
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

/// Der Stand der Partie. Wie [body] aufgebaut ist, weiß nur das Spiel mit
/// der Kennung [game].
class SnapshotMessage extends HostMessage {
  const SnapshotMessage(this.game, this.body, {required this.youLead});
  final String game;
  final Map<String, Object?> body;

  /// Ob der Empfänger gerade der Gastgeber ist.
  final bool youLead;
}

/// Jemand am Tisch hat einen Spruch gebracht.
class SaidMessage extends HostMessage {
  const SaidMessage(this.seat, this.taunt);

  /// Gedreht wie im Stand der Partie: 0 ist der Empfänger selbst, außer er
  /// schaut nur zu.
  final int seat;
  final Taunt taunt;
}

/// Das Foto eines Mitspielers. Kommt einmal je Verbindung und vor dem ersten
/// Stand, in dem [SeatInfo.picture] darauf verweist.
class PhotoMessage extends HostMessage {
  const PhotoMessage(this.id, this.data);
  final String id;

  /// Siehe [isPhoto].
  final String data;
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
  static PlayerMessage parse(Map<String, Object?> json) => parseMessage(() {
        return switch (json['type']) {
          'hello' => HelloMessage(
              version: json['version']! as int,
              name: json['name']! as String,
              token: json['token']! as String,
            ),
          'move' => MoveMessage(
              (json['round']! as int, json['events']! as int),
              json['action']! as String,
              (json['cards']! as List).cast<int>().toList(),
            ),
          'taunt' => TauntMessage(
              Taunt.values.byName(json['taunt']! as String),
            ),
          'host' => HostCommand(
              HostAction.values.byName(json['action']! as String),
              json['value'] as int?,
            ),
          'picture' => PictureMessage(json['picture']! as String),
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
        MoveMessage(:final at, :final action, :final cards) => {
            'type': 'move',
            'round': at.$1,
            'events': at.$2,
            'action': action,
            'cards': cards,
          },
        TauntMessage(:final taunt) => {'type': 'taunt', 'taunt': taunt.name},
        HostCommand(:final action, :final value) => {
            'type': 'host',
            'action': action.name,
            'value': value,
          },
        PictureMessage(:final picture) => {
            'type': 'picture',
            'picture': picture,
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

/// Ein Zug. Welche [action] es gibt, bestimmt das Spiel.
class MoveMessage extends PlayerMessage {
  const MoveMessage(this.at, this.action, this.cards);
  final MoveTime at;
  final String action;

  /// [Card.id] der betroffenen Karten.
  final List<int> cards;
}

/// Ein Spruch für alle am Tisch.
class TauntMessage extends PlayerMessage {
  const TauntMessage(this.taunt);
  final Taunt taunt;
}

/// Was nur der Gastgeber darf.
enum HostAction {
  /// Ändert die Zahl der Plätze.
  resize,

  /// Wählt den eigenen Partner: Index in [LobbyView.people], ohne Wert die KI.
  partner,
  start,
  nextRound,

  /// Nach der Partie zurück in den Warteraum.
  lobby,
}

/// Eine Taste des Gastgebers. Von allen anderen bleibt sie ohne Wirkung.
class HostCommand extends PlayerMessage {
  const HostCommand(this.action, [this.value]);
  final HostAction action;
  final int? value;
}

/// Das eigene Bild für alle am Tisch. Zählt nur einmal je Verbindung und erst,
/// wenn die Tischleitung mit [LobbyView.takesPictures] danach fragt.
class PictureMessage extends PlayerMessage {
  const PictureMessage(this.picture);

  /// Siehe [isPicture].
  final String picture;
}

class LeaveMessage extends PlayerMessage {
  const LeaveMessage();
}

/// Falsch aufgebaute Nachrichten aus dem Netz sollen immer als
/// [FormatException] ankommen, egal an welcher Stelle sie scheitern.
T parseMessage<T>(T Function() parse) {
  try {
    return parse();
  } on FormatException {
    rethrow;
  } catch (e) {
    throw FormatException('unlesbare Nachricht: $e');
  }
}
