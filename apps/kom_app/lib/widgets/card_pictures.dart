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
  @visibleForTesting
  CardPictures({AssetBundle? bundle, this.pause = const Duration(seconds: 3)})
    : _bundle = bundle ?? rootBundle;

  static final instance = CardPictures();

  final AssetBundle _bundle;

  /// So lange wartet ein Bild nach einem Fehler auf den nächsten Versuch.
  final Duration pause;

  final Map<String, ui.Image?> _images = {};
  final Map<String, DateTime> _failed = {};

  /// Das Bild [asset] oder `null`, solange es noch lädt.
  ui.Image? operator [](String asset) {
    final failed = _failed[asset];
    if (failed == null
        ? !_images.containsKey(asset)
        : DateTime.now().difference(failed) >= pause) {
      unawaited(load(asset));
    }
    return _images[asset];
  }

  /// Lädt [assets] der Reihe nach, bevor eine Karte sie braucht. Sonst zeigt
  /// sie beim ersten Mal kurz nur das Zeichen.
  Future<void> prepare(Iterable<String> assets) async {
    for (final asset in assets) {
      if (!_images.containsKey(asset)) await load(asset);
    }
  }

  /// Lädt [asset]. Geht das nicht, etwa weil im Browser kurz die Verbindung
  /// fehlt, zeigt die Karte nur das Zeichen, bis ein späterer Versuch gelingt.
  Future<void> load(String asset) async {
    _failed.remove(asset);
    _images[asset] = null;
    try {
      // `ImmutableBuffer.fromAsset` gibt es im Browser nicht.
      final buffer = await _bundle.loadBuffer(asset);
      final codec = await ui.instantiateImageCodecFromBuffer(buffer);
      final frame = await codec.getNextFrame();
      codec.dispose();
      _images[asset] = frame.image;
      notifyListeners();
    } on Object catch (e) {
      // Fehlt ein Asset, wirft Flutter einen `FlutterError`, keine `Exception`.
      _failed[asset] = DateTime.now();
      debugPrint('Bild $asset fehlt: $e');
    }
  }
}
