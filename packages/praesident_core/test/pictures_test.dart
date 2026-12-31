import 'dart:convert';

import 'package:praesident_core/praesident_core.dart';
import 'package:test/test.dart';

/// Hört am Tisch zu und merkt sich alles in der Reihenfolge, in der es kommt.
class _Device {
  _Device(this.host, this.name, {this.watching = false}) {
    connect();
  }

  final TableHost host;
  final String name;
  final bool watching;
  late TableLink link;
  List<HostMessage> received = [];

  void connect() {
    received = [];
    final (hostEnd, playerEnd) = localLinks();
    link = playerEnd;
    playerEnd.messages.listen(
      (json) => received.add(
        HostMessage.parse(jsonDecode(jsonEncode(json)) as Map<String, Object?>),
      ),
    );
    if (watching) {
      host.watch(hostEnd);
    } else {
      host.connect(hostEnd);
      link.send(HelloMessage(name: name, token: name).toJson());
    }
  }

  void show(String picture) => link.send(PictureMessage(picture).toJson());

  Iterable<PhotoMessage> get photos => received.whereType();
  LobbyView get lobby => received.whereType<LobbyMessage>().last.lobby;
  List<SeatInfo> get seats => PraesidentSnapshot.fromJson(
        received.whereType<SnapshotMessage>().last.body,
      ).seats;
}

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 5));

String _photo(int filler) =>
    base64Encode([0xFF, 0xD8, 0xFF, ...List.filled(500, filler)]);

void main() {
  late TableHost host;
  late _Device anna;
  late _Device bert;

  setUp(() async {
    host = TableHost(
      size: 4,
      game: PraesidentGame(
        settings: const RuleSettings(rounds: 1),
        createBot: EasyBot.new,
      ),
      pace: () => 0,
    );
    anna = _Device(host, 'Anna');
    bert = _Device(host, 'Bert');
    await _settle();
  });
  tearDown(() => host.close());

  test('alle sehen Fotos und Figuren, jedes Foto kommt nur einmal', () async {
    expect(anna.lobby.takesPictures, isTrue);
    anna.show(_photo(1));
    bert.show('fox');
    await _settle();

    final people = bert.lobby.people;
    expect(people[1].picture, 'fox');
    final photo = bert.photos.single;
    expect(photo.id, people[0].picture);
    expect(photo.data, _photo(1));
    // Das Foto ist da, bevor ein Stand darauf verweist.
    final first = bert.received.indexWhere(
      (m) => m is LobbyMessage && m.lobby.people[0].picture == photo.id,
    );
    expect(bert.received.indexOf(photo), lessThan(first));

    host.start();
    await _settle();
    expect(bert.photos, hasLength(1));
    expect(anna.photos, hasLength(1));
    // Der Empfänger sitzt immer auf Platz 0.
    expect(bert.seats[0].picture, 'fox');
    expect(anna.seats[0].picture, photo.id);
    expect(anna.seats[1].picture, 'fox');
    final faces = [for (final s in anna.seats.skip(2)) s.picture];
    expect(faces.toSet(), hasLength(2));
    expect(playerFaces, containsAll(faces));
    expect(faces, isNot(contains('fox')));
  });

  test('wer zurückkommt oder nur zuschaut, bekommt die Fotos auch', () async {
    anna.show(_photo(1));
    await _settle();
    final tv = _Device(host, 'Fernseher', watching: true);
    host.start();
    await _settle();
    expect(tv.photos, hasLength(1));

    bert.link.close();
    await _settle();
    bert.connect();
    await _settle();
    expect(bert.photos.single.id, bert.seats[3].picture);
  });

  test('je Verbindung zählt ein Bild, und kein kaputtes', () async {
    anna.show('kein Bild');
    anna.show(_photo(1));
    anna.show(_photo(2));
    await _settle();
    expect(bert.photos.single.data, _photo(1));
  });

  test('ohne eigenes Bild bleibt der Platz ohne', () async {
    host.start();
    await _settle();
    expect(anna.seats[0].picture, isNull);
    expect(anna.seats[1].picture, isNull);
  });
}
