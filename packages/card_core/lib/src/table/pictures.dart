import 'dart:convert';
import 'dart:math';

/// Die mitgelieferten Figuren für das Bild eines Spielers. Die KI bekommt
/// zufällig welche davon, Menschen können sich eine aussuchen. Zu jeder gehört
/// ein Bild der App, siehe `art/spieler`.
const List<String> playerFaces = [
  'fox',
  'owl',
  'dachshund',
  'cat',
  'frog',
  'pig',
  'chicken',
  'cow',
  'bear',
  'rabbit',
  'penguin',
  'octopus',
  'robot',
  'alien',
  'cactus',
  'egg',
  'pretzel',
  'unicorn',
  'dino',
  'hedgehog',
  'monkey',
  'raccoon',
  'moose',
  'monster',
  'avocado',
];

/// Zieht [count] verschiedene Figuren, die nicht schon [taken] sind.
List<String> drawFaces(
  int count,
  Random random, {
  Set<String> taken = const {},
}) {
  final free = [
    for (final face in playerFaces)
      if (!taken.contains(face)) face,
  ]..shuffle(random);
  return free.sublist(0, count);
}

/// Längstes Foto, als Text in Base64. Es muss samt Drumherum in eine Nachricht
/// passen, auch auf dem Online-Server.
const int maxPhotoLength = 24 * 1024;

/// So beginnt jedes JPEG in Base64.
const _jpegStart = '/9j/';

/// Ob [text] ein eigenes Foto sein kann: ein kleines JPEG in Base64.
bool isPhoto(String text) {
  if (text.length > maxPhotoLength || !text.startsWith(_jpegStart)) {
    return false;
  }
  try {
    base64Decode(text);
    return true;
  } on FormatException {
    return false;
  }
}

/// Ob sich ein Spieler mit [text] zeigen darf: eine Figur oder ein Foto.
bool isPicture(String text) => playerFaces.contains(text) || isPhoto(text);
