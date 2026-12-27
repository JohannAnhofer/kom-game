import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bilder für Karten. Jedes wird erst geladen, wenn es zum ersten Mal
/// gebraucht wird, denn in einer Partie kommen nur wenige vor.
///
/// Meldet sich, sobald ein Bild da ist, damit die Karten neu gezeichnet
/// werden.
class CardPictures extends ChangeNotifier {
  CardPictures._();

  static final instance = CardPictures._();

  final Map<String, ui.Image?> _images = {};

  /// Das Bild [asset] oder `null`, solange es noch lädt.
  ui.Image? operator [](String asset) {
    if (!_images.containsKey(asset)) unawaited(load(asset));
    return _images[asset];
  }

  /// Lädt [asset]. Geht das nicht, bleibt es beim Zeichen auf der Karte.
  Future<void> load(String asset) async {
    _images[asset] = null;
    try {
      // `ImmutableBuffer.fromAsset` gibt es im Browser nicht.
      final buffer = await rootBundle.loadBuffer(asset);
      final codec = await ui.instantiateImageCodecFromBuffer(buffer);
      final frame = await codec.getNextFrame();
      codec.dispose();
      _images[asset] = frame.image;
      notifyListeners();
    } on Exception catch (e) {
      debugPrint('Bild $asset fehlt: $e');
    }
  }
}
