import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;

import '../theme.dart';
import 'card_atlas.dart';
import 'card_symbols.dart';

const cardAspect = 1.45;

String cardName(core.Card card) {
  if (card.isJoker) return 'Joker';
  return '${suitName(card.suit)} ${rankName(card.rank)}';
}

String suitName(core.Suit suit) => switch (suit) {
  core.Suit.clubs => 'Kreuz',
  core.Suit.spades => 'Pik',
  core.Suit.hearts => 'Herz',
  core.Suit.diamonds => 'Karo',
  core.Suit.none => '',
};

String rankName(core.Rank rank) => switch (rank) {
  core.Rank.jack => 'Bube',
  core.Rank.queen => 'Dame',
  core.Rank.king => 'König',
  core.Rank.ace => 'Ass',
  _ => rank.label,
};

/// Zeichnet die Kartenbilder für den Browser vor (siehe [CardAtlas]).
void prepareCards(double pixelRatio) => CardAtlas.prepare(
  pixelRatio: pixelRatio,
  aspect: cardAspect,
  draw: drawPlainCard,
);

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
  });

  final core.Card card;
  final double width;
  final bool selected;

  /// Gerade nicht spielbar.
  final bool dimmed;

  /// Beim Tausch neu bekommen.
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(width, width * cardAspect),
      painter: _CardPainter(card, selected, dimmed, fresh),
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
void drawPlainCard(Canvas canvas, Size size, core.Card card) {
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

class _CardPainter extends CustomPainter {
  _CardPainter(this.card, this.selected, this.dimmed, this.fresh);

  final core.Card card;
  final bool selected;
  final bool dimmed;
  final bool fresh;

  @override
  void paint(Canvas canvas, Size size) {
    if (CardAtlas.current case final atlas?) {
      atlas.paint(canvas, size, card);
    } else {
      drawPlainCard(canvas, size, card);
    }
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
      old.fresh != fresh;
}

void _drawFace(Canvas canvas, Size size, core.Card card) {
  final color = switch (card.suit) {
    core.Suit.hearts || core.Suit.diamonds => KomColors.red,
    core.Suit.none => KomColors.plum,
    _ => KomColors.ink,
  };
  final w = size.width;
  final h = size.height;
  final ink = Paint()..color = color;

  if (card.isJoker) {
    canvas.drawPath(starPath(Offset(w * 0.2, w * 0.24), w * 0.15), ink);
    paintJesterCap(
      canvas,
      Rect.fromCenter(
        center: Offset(w * 0.52, h * 0.6),
        width: w * 0.78,
        height: w * 0.72,
      ),
    );
    return;
  }

  final label = card.rank.label;
  final index = _text(label, w * (label.length > 1 ? 0.36 : 0.42), color);
  index.paint(canvas, Offset(w * 0.2 - index.width / 2, w * 0.02));
  canvas.drawPath(
    suitPath(
      card.suit,
      Rect.fromCenter(
        center: Offset(w * 0.2, w * 0.54),
        width: w * 0.24,
        height: w * 0.24,
      ),
    ),
    ink,
  );

  final isCourt =
      card.rank.index >= core.Rank.jack.index &&
      card.rank.index <= core.Rank.king.index;
  if (!isCourt) {
    canvas.drawPath(
      suitPath(
        card.suit,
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
  // Bildkarten: großer Buchstabe auf farbigem Feld, Krone für Dame/König.
  final panel = RRect.fromRectAndRadius(
    Rect.fromLTRB(w * 0.39, h * 0.32, w * 0.92, h * 0.94),
    Radius.circular(w * 0.05),
  );
  canvas.drawRRect(panel, ink);
  final letter = _text(label, w * 0.58, KomColors.paper);
  final centre = panel.center;
  final crowned = card.rank != core.Rank.jack;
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
