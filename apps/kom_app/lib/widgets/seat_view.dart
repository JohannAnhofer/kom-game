import 'package:card_core/card_core.dart' show tr;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'card_symbols.dart';
import 'motion.dart';
import 'player_picture.dart';

/// Was an einem Platz zu sehen ist. Das Spiel legt fest, was davon es nutzt.
class SeatLook {
  const SeatLook({
    required this.name,
    required this.line,
    required this.spoken,
    this.active = false,
    this.cards,
    this.passed = false,
    this.passedText,
    this.out = false,
    this.place,
    this.sash = const [],
    this.crown = false,
    this.signs = const [],
  });

  final String name;

  /// Zweite Zeile unter dem Namen.
  final String line;

  /// Beschreibung für Vorleseprogramme.
  final String spoken;
  final bool active;

  /// Zahl der Handkarten; `null`, wenn sie nichts aussagt.
  final int? cards;
  final bool passed;

  /// Steht am Platz, wenn [passed] gilt.
  final String? passedText;

  /// Spielt nicht mehr mit.
  final bool out;

  /// Schon fertig, 0 = erster Platz.
  final int? place;

  /// Farben der Schärpe über der Spielmarke.
  final List<Color> sash;
  final bool crown;

  /// Zeichen für das, was offen vor dem Spieler liegt.
  final List<IconData> signs;
}

/// Ein Mitspieler am Tischrand: Spielmarke mit Schärpe, Kartenzahl und Name.
class SeatView extends StatelessWidget {
  const SeatView(this.look, {super.key, this.image});

  static const width = 84.0;
  static const height = 80.0;
  static const _disc = 46.0;

  final SeatLook look;

  /// Bild des Spielers; ohne steht der Anfangsbuchstabe auf der Marke.
  final ImageProvider? image;

  @override
  Widget build(BuildContext context) {
    final SeatLook(:name, :active, :passed, :place) = look;

    return Semantics(
      label: look.spoken,
      excludeSemantics: true,
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          children: [
            AnimatedOpacity(
              duration: motion(context, 200),
              opacity: passed || look.out || place != null ? 0.55 : 1,
              child: CustomPaint(
                painter: const _ShadowPainter(),
                foregroundPainter: _DiscPainter(look, pictured: image != null),
                child: PlayerPicture(
                  image: image,
                  // Neben der Schärpe rückt der Buchstabe zur Seite.
                  name: name,
                  size: _disc,
                  letterShift: look.sash.isEmpty
                      ? Offset.zero
                      : const Offset(-5, -5),
                ),
              ),
            ),
            if (place != null)
              Positioned(
                left: 57,
                top: 24,
                child: _Badge(text: '${place + 1}.', medal: true),
              )
            else if (look.cards case final cards?)
              Positioned(left: 57, top: 16, child: _CardCount(cards)),
            if (look.signs.isNotEmpty)
              Positioned(
                left: 0,
                top: 16,
                child: Column(
                  children: [
                    for (final sign in look.signs.take(2))
                      Container(
                        margin: const EdgeInsets.only(bottom: 2),
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: KomColors.paper,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(sign, size: 12, color: KomColors.ink),
                      ),
                  ],
                ),
              ),
            Positioned(
              top: -6,
              left: 0,
              child: AnimatedScale(
                scale: passed && place == null ? 1 : 0,
                duration: motion(context, 160),
                curve: Curves.easeOutBack,
                child: _Badge(text: look.passedText ?? tr('passt', 'passes')),
              ),
            ),
            Positioned(
              top: _disc + 2,
              child: Container(
                width: width,
                alignment: Alignment.center,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: active
                        ? KomColors.brass
                        : KomColors.room.withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _line(name, 13, active, bold: true),
                        _line(look.line, 10.5, active),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(String text, double size, bool active, {bool bold = false}) =>
      Text(
        text,
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: size,
          height: 1.2,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          color: active ? KomColors.ink : KomColors.paper,
        ),
      );
}

/// Der Schatten unter der Spielmarke.
class _ShadowPainter extends CustomPainter {
  const _ShadowPainter();

  @override
  void paint(Canvas canvas, Size size) => canvas.drawCircle(
    size.center(const Offset(0, 2)),
    size.width / 2,
    Paint()
      ..color = const Color(0x66000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
  );

  @override
  bool shouldRepaint(_ShadowPainter old) => false;
}

/// Schärpe, Rand und Krone über dem Bild.
class _DiscPainter extends CustomPainter {
  _DiscPainter(this.look, {required this.pictured});

  final SeatLook look;

  /// Die Schärpe liegt dann weiter außen und lässt das Gesicht frei.
  final bool pictured;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.width / 2;
    // Schärpe quer über die Marke.
    final stripes = look.sash;
    canvas
      ..save()
      ..clipPath(
        Path()..addOval(Rect.fromCircle(center: centre, radius: radius)),
      )
      ..translate(centre.dx, centre.dy)
      ..rotate(-0.75);
    final stripe = pictured ? 4.0 : 5.0;
    final edge = radius * (pictured ? 0.52 : 0.42);
    for (final (i, color) in stripes.indexed) {
      canvas.drawRect(
        Rect.fromLTWH(-radius, edge + i * stripe, 2 * radius, stripe),
        Paint()..color = color,
      );
    }
    canvas.restore();

    if (look.crown) {
      canvas.drawPath(
        crownPath(
          Rect.fromCenter(
            center: centre - Offset(0, radius + 3),
            width: 22,
            height: 12,
          ),
        ),
        Paint()..color = KomColors.brass,
      );
    }
    canvas.drawCircle(
      centre,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = look.active ? 4 : 1.5
        ..color = look.active ? KomColors.brass : KomColors.railDark,
    );
  }

  @override
  bool shouldRepaint(_DiscPainter old) =>
      old.pictured != pictured ||
      !listEquals(old.look.sash, look.sash) ||
      old.look.crown != look.crown ||
      old.look.active != look.active;
}

/// Verdeckte Karte mit der Zahl der Handkarten.
class _CardCount extends StatelessWidget {
  const _CardCount(this.count);
  final int count;

  @override
  Widget build(BuildContext context) => Container(
    width: 24,
    height: 32,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: count <= 5 ? KomColors.red : KomColors.blue,
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: KomColors.paper, width: 1.5),
    ),
    child: Text(
      '$count',
      textScaler: TextScaler.noScaling,
      style: const TextStyle(
        fontWeight: FontWeight.w700,
        fontSize: 14,
        color: KomColors.paper,
      ),
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, this.medal = false});
  final String text;
  final bool medal;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: medal ? KomColors.brass : KomColors.paper,
      borderRadius: BorderRadius.circular(9),
    ),
    child: Text(
      text,
      textScaler: TextScaler.noScaling,
      style: const TextStyle(
        fontWeight: FontWeight.w700,
        fontSize: 12,
        color: KomColors.ink,
      ),
    ),
  );
}
