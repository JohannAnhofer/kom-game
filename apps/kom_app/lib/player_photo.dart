import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:card_core/card_core.dart' show isPhoto, playerFaces;
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

/// So groß ist ein eigenes Foto. Reicht auch für den Fernseher.
const int photoPixels = 192;

/// Das Bild zu einer Figur aus [playerFaces] oder einem eigenen Foto; `null`,
/// wenn diese Version der App es nicht kennt.
ImageProvider? imageOfPicture(String? picture) {
  if (picture == null) return null;
  if (playerFaces.contains(picture)) {
    return AssetImage('assets/players/$picture.webp');
  }
  if (!isPhoto(picture)) return null;
  // Ein fremdes Foto darf beim Auspacken nicht beliebig groß werden.
  return ResizeImage(
    MemoryImage(base64Decode(picture)),
    width: photoPixels,
    height: photoPixels,
  );
}

/// Schneidet aus [photo] das Quadrat, das ein Feld mit der Kante [side] gerade
/// zeigt. [shift] und [scale] sagen, wie das Foto darin liegt.
///
/// Heraus kommt ein kleines JPEG in Base64, siehe [isPhoto]. Ort und Zeit der
/// Aufnahme stehen nicht mehr darin.
Future<String> cutPhoto(
  ui.Image photo, {
  required Offset shift,
  required double scale,
  required double side,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..scale(photoPixels / side)
    ..translate(shift.dx, shift.dy)
    ..scale(scale);
  canvas.drawImage(
    photo,
    Offset.zero,
    Paint()..filterQuality = FilterQuality.medium,
  );
  final picture = recorder.endRecording();
  final small = await picture.toImage(photoPixels, photoPixels);
  picture.dispose();
  final ByteData? data;
  try {
    data = await small.toByteData();
  } finally {
    small.dispose();
  }
  final pixels = img.Image.fromBytes(
    width: photoPixels,
    height: photoPixels,
    bytes: data!.buffer,
    numChannels: 4,
  );
  // Durchsichtiges wird sonst schwarz.
  final page = img.Image(width: photoPixels, height: photoPixels)
    ..clear(img.ColorRgb8(233, 221, 200));
  img.compositeImage(page, pixels);
  for (var quality = 88; ; quality -= 12) {
    final text = base64Encode(img.encodeJpg(page, quality: quality));
    if (isPhoto(text) || quality < 20) return text;
  }
}
