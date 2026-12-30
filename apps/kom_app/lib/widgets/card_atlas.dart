import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:praesident_core/praesident_core.dart' as core;

/// Alle Kartenbilder, einmal gezeichnet und dann nur noch kopiert.
///
/// Im Browser zeichnet Flutter bei jedem Animationsbild den ganzen Bildschirm
/// neu, samt Schatten, Kurven und Schrift jeder Karte. Ältere Handys ruckeln
/// dabei. Aus einem gemeinsamen Bild lassen sich alle Karten in einem Zug
/// kopieren. Die App auf Android und iOS braucht das nicht und zeichnet
/// direkt.
class CardAtlas {
  CardAtlas._(this._image, this._cardWidth, this._language);

  /// `null`, solange direkt gezeichnet wird.
  static CardAtlas? current;

  /// Breite einer Karte beim Zeichnen; alle Maße im Bild beziehen sich darauf.
  static const _width = 88.0;

  /// Platz für den Schatten rund um jede Karte.
  static const _margin = 7.0;
  static const _columns = 8;

  /// Mehr Bildpunkte je Karte sieht man auch auf scharfen Displays nicht.
  static const _maxPixelWidth = 220.0;

  final ui.Image _image;

  /// Kartenbreite in Bildpunkten.
  final double _cardWidth;

  /// Auf den Karten stehen Buchstaben, auf Deutsch etwa B, D und K.
  final core.Language _language;

  static int _index(core.Card card) =>
      card.isJoker ? 0 : 1 + card.suit.index * 13 + card.rank.index;

  /// Zeichnet im Browser alle Karten mit [draw] vor. Einmal beim Start
  /// und nach jedem Wechsel der Sprache aufrufen, damit es beim Austeilen nicht
  /// stockt.
  static void prepare({
    required double pixelRatio,
    required double aspect,
    required void Function(Canvas, Size, core.Card) draw,
    bool enabled = kIsWeb,
  }) {
    if (!enabled || current?._language == core.language) return;
    final pixelWidth = min(_width * pixelRatio, _maxPixelWidth);
    final scale = pixelWidth / _width;
    const cellWidth = _width + 2 * _margin;
    final cellHeight = _width * aspect + 2 * _margin;
    final cards = {for (final c in core.buildPacks(1)) _index(c): c};
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    for (final MapEntry(key: i, value: card) in cards.entries) {
      canvas
        ..save()
        ..translate(
          (i % _columns) * cellWidth + _margin,
          (i ~/ _columns) * cellHeight + _margin,
        );
      draw(canvas, Size(_width, _width * aspect), card);
      canvas.restore();
    }
    final picture = recorder.endRecording();
    final rows = (cards.length / _columns).ceil();
    final image = picture.toImageSync(
      (_columns * cellWidth * scale).ceil(),
      (rows * cellHeight * scale).ceil(),
    );
    picture.dispose();
    current = CardAtlas._(image, pixelWidth, core.language);
  }

  /// Kopiert [card] samt Schatten in die Fläche [size].
  void paint(Canvas canvas, Size size, core.Card card) {
    final i = _index(card);
    final scale = _cardWidth / _width;
    final aspect = size.height / size.width;
    final cell = Size(_width + 2 * _margin, _width * aspect + 2 * _margin);
    final source =
        Offset((i % _columns) * cell.width, (i ~/ _columns) * cell.height) &
        cell;
    final zoom = size.width / _width;
    canvas.drawImageRect(
      _image,
      Rect.fromLTRB(
        source.left * scale,
        source.top * scale,
        source.right * scale,
        source.bottom * scale,
      ),
      const Offset(-_margin, -_margin) * zoom & cell * zoom,
      _paint,
    );
  }

  static final _paint = Paint()..filterQuality = FilterQuality.low;
}
