import 'dart:convert';
import 'dart:math';

import 'package:card_core/card_core.dart';
import 'package:test/test.dart';

String _jpeg(int length) =>
    base64Encode([0xFF, 0xD8, 0xFF, ...List.filled(length - 3, 7)]);

void main() {
  test('die KI bekommt verschiedene Figuren, keine schon vergebene', () {
    for (var seed = 0; seed < 50; seed++) {
      final faces = drawFaces(8, Random(seed), taken: {'fox', 'photo1'});
      expect(faces.toSet(), hasLength(8));
      expect(faces, isNot(contains('fox')));
      expect(playerFaces, containsAll(faces));
    }
  });

  test('nur Figuren und kleine JPEGs sind Bilder', () {
    expect(isPicture('fox'), isTrue);
    expect(isPicture('../fox'), isFalse);
    expect(isPicture(_jpeg(9000)), isTrue);
    expect(isPicture(_jpeg(maxPhotoLength)), isFalse);
    expect(isPicture('/9j/kein Base64'), isFalse);
    expect(isPicture(base64Encode([0x89, 0x50, 0x4E, 0x47])), isFalse);
  });

  test('ein kaputtes Foto gilt als unlesbare Nachricht', () {
    expect(
      () => HostMessage.parse(
          {'type': 'photo', 'id': 'photo1', 'data': '<script>'}),
      throwsFormatException,
    );
  });

  test('ein Warteraum ohne Angabe nimmt keine Bilder', () {
    final json = const LobbyView(
      people: [SeatInfo('Johny', SeatStatus.present)],
      you: 0,
      size: 4,
      game: 'x',
      rules: {},
      minSize: 3,
      maxSize: 8,
      hasPartners: false,
      takesPictures: true,
    ).toJson();
    expect(LobbyView.fromJson(json).takesPictures, isTrue);
    expect(LobbyView.fromJson(json).people.single.picture, isNull);
    // So schickt es die App vor Version 0.36.
    json.remove('takesPictures');
    expect(LobbyView.fromJson(json).takesPictures, isFalse);
  });
}
