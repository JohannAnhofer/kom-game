import 'dart:math';
import 'dart:ui' as ui;

import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';
import 'package:tarock_core/tarock_core.dart' as core;

import '../theme.dart';
import 'card_atlas.dart';
import 'card_pictures.dart';
import 'card_symbols.dart';

const cardAspect = 1.45;

String cardName(core.TableCard card) {
  final (suit, rank) = switch (card) {
    core.Card(isJoker: true) => (null, 'Joker'),
    core.Card() => (card.suit, rankName(card.rank)),
    core.TarockCard(isTarock: true) => (null, _tarockName(card)),
    core.TarockCard() => (card.suit, _tarockRankName(card)),
    _ => throw _unknownDeck(card),
  };
  if (suit == null) return rank;
  return tr('${suitName(suit)} $rank', '$rank of ${suitName(suit)}');
}

Error _unknownDeck(core.TableCard card) =>
    ArgumentError.value(card, 'card', 'unbekanntes Blatt');

String _tarockName(core.TarockCard card) => switch (card.strength) {
  1 => 'Pagat',
  21 => 'Mond',
  22 => 'Sküs',
  _ => 'Tarock ${card.numeral}',
};

String _tarockRankName(core.TarockCard card) => switch (card.strength) {
  8 => rankName(core.Rank.king),
  7 => rankName(core.Rank.queen),
  6 => tr('Kavall', 'Cavalier'),
  5 => rankName(core.Rank.jack),
  _ => card.label,
};

String suitName(core.Suit suit) => switch (suit) {
  core.Suit.clubs => tr('Kreuz', 'Clubs'),
  core.Suit.spades => tr('Pik', 'Spades'),
  core.Suit.hearts => tr('Herz', 'Hearts'),
  core.Suit.diamonds => tr('Karo', 'Diamonds'),
  core.Suit.none => '',
};

String rankName(core.Rank rank) => switch (rank) {
  core.Rank.jack => tr('Bube', 'Jack'),
  core.Rank.queen => tr('Dame', 'Queen'),
  core.Rank.king => tr('König', 'King'),
  core.Rank.ace => tr('Ass', 'Ace'),
  _ => rank.label,
};

/// Zeichnet die Kartenbilder für den Browser vor (siehe [CardAtlas]).
void prepareCards(double pixelRatio) =>
    _prepare(core.buildPacks(1), pixelRatio);

/// Lädt die Bilder des Tarockblatts und zeichnet es vor. Erst am Tarocktisch,
/// sonst bräuchte jeder den Speicher dafür.
///
/// Bei jedem Aufbau des Tischs aufrufen: Vorgezeichnet wird erst, wenn alle
/// Bilder da sind, sonst fehlten sie im gemeinsamen Bild für immer.
void prepareTarockCards(double pixelRatio) {
  var ready = true;
  for (final card in core.tarockDeck) {
    if (tarockPicture(card) case final asset?) {
      if (CardPictures.instance[asset] == null) ready = false;
    }
  }
  if (ready) _prepare(core.tarockDeck, pixelRatio);
}

/// Das Bild auf [card], gezeichnet in `art/tarock`: Tarock und Figuren haben
/// eines, die übrigen Farbkarten und andere Blätter nicht.
String? tarockPicture(core.TableCard card) => switch (card) {
  core.TarockCard(isTarock: true, :final strength) =>
    'assets/tarock/t$strength.webp',
  core.TarockCard(isCourt: true, :final suit, :final strength) =>
    'assets/tarock/${suit.name}$strength.webp',
  _ => null,
};

void _prepare(List<core.TableCard> deck, double pixelRatio) =>
    CardAtlas.prepare(
      deck: deck,
      pixelRatio: pixelRatio,
      aspect: cardAspect,
      draw: drawPlainCard,
    );

/// Figur auf einer Karte mit eigener Fähigkeit. Sie steht dort, wo sonst der
/// große Buchstabe ist.
class CardFigure {
  const CardFigure({
    required this.name,
    required this.icon,
    this.picture,
    this.spent = false,
  });

  final String name;
  final IconData icon;

  /// Asset mit dem Bild der Figur. Ohne Bild steht [icon] groß im Feld.
  final String? picture;

  /// Die Fähigkeit ist verbraucht oder gerade nicht nutzbar. Das Bild ist dann
  /// grau.
  final bool spent;

  /// Dieselbe Figur, ohne dass die Fähigkeit verbraucht ist.
  CardFigure get fresh => CardFigure(name: name, icon: icon, picture: picture);

  @override
  bool operator ==(Object other) =>
      other is CardFigure &&
      other.icon == icon &&
      other.picture == picture &&
      other.spent == spent;

  @override
  int get hashCode => Object.hash(icon, picture, spent);
}

/// Vorderseite einer Karte. Rang und Farbe stehen oben links, damit sie auch
/// in der gefächerten Hand lesbar bleiben.
class PlayingCard extends StatelessWidget {
  const PlayingCard({
    super.key,
    required this.card,
    required this.width,
    this.selected = false,
    this.dimmed = false,
    this.fresh = false,
    this.figure,
  });

  final core.TableCard card;
  final double width;
  final bool selected;

  /// Gerade nicht spielbar.
  final bool dimmed;

  /// Beim Tausch neu bekommen.
  final bool fresh;
  final CardFigure? figure;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(width, width * cardAspect),
      painter: _CardPainter(card, selected, dimmed, fresh, figure),
    );
  }
}

/// Kleine Karten nebeneinander, halb übereinander.
class OverlappingCards extends StatelessWidget {
  const OverlappingCards(
    this.cards, {
    super.key,
    this.width = 50,
    this.maxWidth = double.infinity,
    this.figureOf,
  });

  final List<core.TableCard> cards;

  /// Breite einer Karte.
  final double width;

  /// Viele Karten rücken enger zusammen, damit sie hier hineinpassen.
  final double maxWidth;
  final CardFigure? Function(core.TableCard)? figureOf;

  @override
  Widget build(BuildContext context) {
    final step = cards.length < 2
        ? 0.0
        : min(width * 0.56, (maxWidth - width) / (cards.length - 1));
    return SizedBox(
      width: width + step * (cards.length - 1),
      height: width * cardAspect,
      child: Stack(
        children: [
          for (final (i, card) in cards.indexed)
            Positioned(
              left: i * step,
              child: PlayingCard(
                card: card,
                width: width,
                figure: figureOf?.call(card),
              ),
            ),
        ],
      ),
    );
  }
}

/// Rückseite einer Karte.
class CardBack extends StatelessWidget {
  const CardBack({super.key, required this.width});
  final double width;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(width, width * cardAspect),
    painter: const _BackPainter(),
  );
}

class _BackPainter extends CustomPainter {
  const _BackPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final shape = _shapeOf(size);
    final field = shape.deflate(size.width * 0.08);
    canvas
      ..drawRRect(shape, Paint()..color = KomColors.paper)
      ..drawRRect(
        shape.deflate(0.4),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = const Color(0x73201A1A),
      )
      ..drawRRect(field, Paint()..color = KomColors.blue)
      ..save()
      ..clipRRect(field);
    final line = Paint()
      ..color = KomColors.brass.withValues(alpha: 0.6)
      ..strokeWidth = size.width * 0.025;
    final step = size.width * 0.2;
    for (var x = -size.height; x < size.width + size.height; x += step) {
      canvas
        ..drawLine(Offset(x, 0), Offset(x + size.height, size.height), line)
        ..drawLine(Offset(x, 0), Offset(x - size.height, size.height), line);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BackPainter old) => false;
}

RRect _shapeOf(Size size) => RRect.fromRectAndRadius(
  Offset.zero & size,
  Radius.circular(size.width * 0.11),
);

/// Schatten, Papier und Kartenbild ohne Rand und Hervorhebung.
void drawPlainCard(Canvas canvas, Size size, core.TableCard card) {
  final shape = _shapeOf(size);
  canvas.drawRRect(
    shape.shift(const Offset(-0.5, 1.5)),
    Paint()
      ..color = const Color(0x55000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
  );
  canvas.drawRRect(shape, Paint()..color = KomColors.paper);
  _drawFace(canvas, size, card);
}

/// Eine Karte ohne Schatten, etwa für ein PDF. Das Bild von [figure] muss
/// schon geladen sein.
void drawCardForPrint(
  Canvas canvas,
  Size size,
  core.TableCard card,
  CardFigure? figure,
) {
  canvas.clipRRect(_shapeOf(size));
  drawPlainCard(canvas, size, card);
  if (figure != null) _drawFigure(canvas, size, card, figure);
  canvas.drawRRect(
    _shapeOf(size).deflate(size.width * 0.01),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.02
      ..color = const Color(0x99201A1A),
  );
}

class _CardPainter extends CustomPainter {
  _CardPainter(this.card, this.selected, this.dimmed, this.fresh, this.figure)
    : super(
        repaint: figure?.picture == null && tarockPicture(card) == null
            ? null
            : CardPictures.instance,
      );

  final core.TableCard card;
  final bool selected;
  final bool dimmed;
  final bool fresh;
  final CardFigure? figure;

  /// Die Buchstaben auf den Karten hängen davon ab.
  final core.Language _language = core.language;

  @override
  void paint(Canvas canvas, Size size) {
    if (CardAtlas.of(card) case final atlas?) {
      atlas.paint(canvas, size, card);
    } else {
      drawPlainCard(canvas, size, card);
    }
    if (figure case final figure?) _drawFigure(canvas, size, card, figure);
    final shape = _shapeOf(size);
    if (dimmed) {
      canvas.drawRRect(shape, Paint()..color = const Color(0x70201A1A));
    }
    final marked = selected || fresh;
    canvas.drawRRect(
      shape.deflate(marked ? 1.25 : 0.4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = marked ? 2.5 : 0.8
        ..color = marked ? KomColors.brass : const Color(0x73201A1A),
    );
  }

  @override
  bool shouldRepaint(_CardPainter old) =>
      old.card != card ||
      old.selected != selected ||
      old.dimmed != dimmed ||
      old.fresh != fresh ||
      old._language != _language ||
      old.figure != figure;
}

/// Macht das Bild einer Figur grau und etwas blasser, solange ihre Fähigkeit
/// nichts bewirkt.
const _faded = ColorFilter.matrix([
  0.17, 0.57, 0.06, 0, 56, //
  0.17, 0.57, 0.06, 0, 54, //
  0.17, 0.57, 0.06, 0, 51, //
  0, 0, 0, 1, 0, //
]);

/// Das Bild von [figure] ohne Karte drumherum, für Hinweise, bei denen es nur
/// um die Fähigkeit geht.
class FigurePicture extends StatelessWidget {
  const FigurePicture(this.figure, {super.key, required this.width});

  final CardFigure figure;
  final double width;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(width, width * _panelAspect),
    painter: _FigurePainter(figure),
  );
}

class _FigurePainter extends CustomPainter {
  _FigurePainter(this.figure) : super(repaint: CardPictures.instance);

  final CardFigure figure;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / _panelWidth;
    final panel = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(w * 0.07),
    );
    _drawPanel(canvas, panel, w, figure, KomColors.ink);
  }

  @override
  bool shouldRepaint(_FigurePainter old) => old.figure != figure;
}

/// Breite des Felds mit der Figur, gemessen an der Kartenbreite.
const _panelWidth = 0.59;
const _panelAspect = 0.65 * cardAspect / _panelWidth;

/// Zeichnet [figure] über das Bild in der Kartenmitte.
void _drawFigure(
  Canvas canvas,
  Size size,
  core.TableCard card,
  CardFigure figure,
) {
  final isJoker = card is core.Card && card.isJoker;
  final w = size.width;
  final h = size.height;
  final panel = _panelOf(size);
  if (isJoker) {
    // Von der Narrenkappe bleibt sonst links ein Stück stehen.
    canvas.drawRect(
      Rect.fromLTRB(w * 0.06, h * 0.32, w * 0.4, h * 0.95),
      Paint()..color = KomColors.paper,
    );
  }
  final color = figure.spent ? const Color(0xFF9A948C) : _inkOf(card);
  _drawPanel(canvas, panel, w, figure, color);
  // Klein auch am linken Rand: Nur der ist in der gefächerten Hand zu sehen.
  _paintGlyph(
    canvas,
    isJoker ? Offset(w * 0.2, w * 0.6) : Offset(w * 0.2, w * 0.78),
    figure.icon,
    isJoker ? w * 0.32 : w * 0.22,
    color,
  );
}

/// Zeichnet das Feld [panel] mit dem Bild von [figure] für eine Karte der
/// Breite [w].
void _drawPanel(
  Canvas canvas,
  RRect panel,
  double w,
  CardFigure figure,
  Color color,
) {
  canvas.drawRRect(panel, Paint()..color = KomColors.paper);
  final field = panel.deflate(w * 0.02);
  final picture = switch (figure.picture) {
    final asset? => CardPictures.instance[asset],
    null => null,
  };
  if (picture == null) {
    canvas.drawRRect(field, Paint()..color = color);
  } else {
    _drawPicture(canvas, picture, field, figure.spent ? _faded : null);
  }
  if (!figure.spent) _drawFrame(canvas, panel, w);
  if (picture == null) {
    _paintGlyph(
      canvas,
      panel.center,
      figure.icon,
      w * 0.44,
      figure.spent ? const Color(0xFFD8D3CB) : KomColors.paper,
    );
  }
}

/// Die Bilder haben schon die Form von [field], samt runden Ecken.
void _drawPicture(
  Canvas canvas,
  ui.Image picture,
  RRect field, [
  ColorFilter? filter,
]) => canvas.drawImageRect(
  picture,
  Offset.zero & Size(picture.width.toDouble(), picture.height.toDouble()),
  field.outerRect,
  Paint()
    ..filterQuality = FilterQuality.medium
    ..colorFilter = filter,
);

void _drawFrame(Canvas canvas, RRect panel, double w) => canvas.drawRRect(
  panel.deflate(w * 0.045),
  Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w * 0.02
    ..color = KomColors.brass,
);

/// Feld für ein Bild auf einer Karte dieser [size].
RRect _panelOf(Size size) => RRect.fromRectAndRadius(
  Rect.fromLTRB(
    size.width * 0.36,
    size.height * 0.3,
    size.width * 0.95,
    size.height * 0.95,
  ),
  Radius.circular(size.width * 0.07),
);

/// Zeichnet das Bild von [card] ins Feld; `false`, solange es noch lädt oder
/// die Karte keines hat.
bool _drawTarockPicture(Canvas canvas, Size size, core.TarockCard card) {
  final asset = tarockPicture(card);
  final picture = asset == null ? null : CardPictures.instance[asset];
  if (picture == null) return false;
  final panel = _panelOf(size);
  _drawPicture(canvas, picture, panel.deflate(size.width * 0.02));
  _drawFrame(canvas, panel, size.width);
  return true;
}

void _paintGlyph(
  Canvas canvas,
  Offset centre,
  IconData icon,
  double size,
  Color color,
) {
  final glyph = _glyphs.putIfAbsent(
    (icon, size, color),
    () => TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: size,
          height: 1,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(),
  );
  glyph.paint(canvas, centre - Offset(glyph.width / 2, glyph.height / 2));
}

/// Gesetzte Zeichen: Eine Hand zeigt immer wieder dieselben.
final Map<(IconData, double, Color), TextPainter> _glyphs = {};

Color _inkOf(core.TableCard card) => switch (card) {
  core.Card() => _suitInk(card.suit) ?? KomColors.plum,
  core.TarockCard() => _suitInk(card.suit) ?? KomColors.tarock,
  _ => throw _unknownDeck(card),
};

Color? _suitInk(core.Suit suit) => switch (suit) {
  core.Suit.hearts || core.Suit.diamonds => KomColors.red,
  core.Suit.clubs || core.Suit.spades => KomColors.ink,
  core.Suit.none => null,
};

void _drawFace(Canvas canvas, Size size, core.TableCard card) {
  final color = _inkOf(card);
  switch (card) {
    case core.Card(isJoker: true):
      _drawJoker(canvas, size, color);
    case core.Card(:final suit, :final rank):
      _drawSuitCard(
        canvas,
        size,
        suit,
        rank.label,
        color,
        isCourt: !(rank < core.Rank.jack) && !(rank > core.Rank.king),
        crowned: rank != core.Rank.jack,
      );
    case core.TarockCard(isTarock: true):
      _drawTarock(canvas, size, card, color);
    case core.TarockCard(:final suit, :final strength):
      _drawSuitCard(
        canvas,
        size,
        suit,
        card.label,
        color,
        isCourt: card.isCourt,
        crowned: strength > 6,
        drawPicture: () => _drawTarockPicture(canvas, size, card),
      );
    default:
      throw _unknownDeck(card);
  }
}

/// Zeichnet [label] in die linke obere Ecke.
void _drawIndex(Canvas canvas, double w, String label, Color color) {
  final index = _text(label, w * (label.length > 1 ? 0.36 : 0.42), color);
  index.paint(canvas, Offset(w * 0.2 - index.width / 2, w * 0.02));
}

void _drawJoker(Canvas canvas, Size size, Color color) {
  final w = size.width;
  canvas.drawPath(
    starPath(Offset(w * 0.2, w * 0.24), w * 0.15),
    Paint()..color = color,
  );
  paintJesterCap(
    canvas,
    Rect.fromCenter(
      center: Offset(w * 0.52, size.height * 0.6),
      width: w * 0.78,
      height: w * 0.72,
    ),
  );
}

/// Ein Tarock: seine Zahl in der Ecke und sein Bild. Solange das noch lädt,
/// steht die Zahl groß auf grünem Feld, bei der Trull ein eigenes Zeichen.
void _drawTarock(Canvas canvas, Size size, core.TarockCard card, Color color) {
  final w = size.width;
  final h = size.height;
  final star = Paint()..color = color;
  if (card.isSkues) {
    paintJesterCap(
      canvas,
      Rect.fromCenter(
        center: Offset(w * 0.2, w * 0.23),
        width: w * 0.32,
        height: w * 0.3,
      ),
    );
  } else {
    _drawIndex(canvas, w, card.label, color);
  }
  canvas.drawPath(starPath(Offset(w * 0.2, w * 0.54), w * 0.12), star);
  if (_drawTarockPicture(canvas, size, card)) return;
  final panel = RRect.fromRectAndRadius(
    Rect.fromLTRB(w * 0.37, h * 0.3, w * 0.94, h * 0.95),
    Radius.circular(w * 0.05),
  );
  canvas
    ..drawRRect(panel, star)
    ..drawRRect(
      panel.deflate(w * 0.03),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.018
        ..color = KomColors.brass,
    );
  final centre = panel.center;
  if (card.isSkues) {
    paintJesterCap(
      canvas,
      Rect.fromCenter(center: centre, width: w * 0.44, height: w * 0.42),
    );
    return;
  }
  // Lange Zahlen werden so klein, dass sie ins Feld passen.
  final full = _text(card.numeral, w * 0.4, KomColors.paper);
  final numeral = full.width <= w * 0.41
      ? full
      : _text(card.numeral, w * 0.4 * w * 0.41 / full.width, KomColors.paper);
  final drop = card.isTrull ? w * 0.2 : 0.0;
  numeral.paint(
    canvas,
    centre + Offset(-numeral.width / 2, drop - numeral.height / 2),
  );
  if (card.isMond) {
    final moon = centre - Offset(0, w * 0.12);
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: moon, radius: w * 0.15)),
        Path()..addOval(
          Rect.fromCircle(
            center: moon + Offset(w * 0.08, -w * 0.03),
            radius: w * 0.13,
          ),
        ),
      ),
      Paint()..color = KomColors.brass,
    );
  } else if (card.isPagat) {
    canvas.drawPath(
      starPath(centre - Offset(0, w * 0.13), w * 0.16),
      Paint()..color = KomColors.brass,
    );
  }
}

void _drawSuitCard(
  Canvas canvas,
  Size size,
  core.Suit suit,
  String label,
  Color color, {
  required bool isCourt,
  required bool crowned,
  bool Function()? drawPicture,
}) {
  final w = size.width;
  final h = size.height;
  final ink = Paint()..color = color;

  _drawIndex(canvas, w, label, color);
  canvas.drawPath(
    suitPath(
      suit,
      Rect.fromCenter(
        center: Offset(w * 0.2, w * 0.54),
        width: w * 0.24,
        height: w * 0.24,
      ),
    ),
    ink,
  );

  if (!isCourt) {
    canvas.drawPath(
      suitPath(
        suit,
        Rect.fromCenter(
          center: Offset(w * 0.62, h * 0.67),
          width: w * 0.56,
          height: w * 0.56,
        ),
      ),
      ink,
    );
    return;
  }
  if (drawPicture?.call() ?? false) return;
  // Bildkarten: großer Buchstabe auf farbigem Feld, Krone für Dame/König.
  final panel = RRect.fromRectAndRadius(
    Rect.fromLTRB(w * 0.39, h * 0.32, w * 0.92, h * 0.94),
    Radius.circular(w * 0.05),
  );
  canvas.drawRRect(panel, ink);
  final letter = _text(label, w * 0.58, KomColors.paper);
  final centre = panel.center;
  letter.paint(
    canvas,
    centre -
        Offset(letter.width / 2, letter.height / 2 - (crowned ? w * .1 : 0)),
  );
  if (crowned) {
    canvas.drawPath(
      crownPath(
        Rect.fromCenter(
          center: Offset(centre.dx, panel.top + w * 0.16),
          width: w * 0.32,
          height: w * 0.17,
        ),
      ),
      Paint()..color = KomColors.brass,
    );
  }
}

TextPainter _text(String text, double size, Color color) => TextPainter(
  text: TextSpan(
    text: text,
    style: TextStyle(
      fontFamily: displayFont,
      fontWeight: FontWeight.w800,
      fontSize: size,
      height: 1,
      letterSpacing: text.length > 1 ? -size * 0.08 : 0,
      color: color,
    ),
  ),
  textDirection: TextDirection.ltr,
)..layout();
