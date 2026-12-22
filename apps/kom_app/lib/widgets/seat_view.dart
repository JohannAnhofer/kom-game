import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;

import '../app_settings.dart';
import '../table_controller.dart';
import '../theme.dart';
import 'card_symbols.dart';
import 'motion.dart';

/// Ein Gegner am Tischrand: Spielmarke mit Schärpe des Amts, Kartenzahl,
/// Name und Punkte.
class SeatView extends StatelessWidget {
  const SeatView({super.key, required this.game, required this.player});

  static const width = 84.0;
  static const height = 80.0;
  static const _disc = 46.0;

  final TableController game;
  final int player;

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final title = game.titles?[player];
    final active = game.active == player;
    final passed = game.passed.contains(player);
    final place = game.places[player];
    final cards = game.handSizes[player];
    final name = game.nameOf(player);
    final score = game.scores[player];
    final titleText = title == null ? '' : settings.titleLabel(title);
    final note = game.noteOf(player);

    return Semantics(
      label: [
        name,
        if (titleText.isNotEmpty) titleText,
        ?note,
        '$score Punkte',
        if (place != null) 'fertig auf Platz ${place + 1}' else '$cards Karten',
        if (passed) 'passt',
        if (active) 'ist dran',
      ].join(', '),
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
              opacity: passed || place != null ? 0.55 : 1,
              child: CustomPaint(
                size: const Size.square(_disc),
                painter: _DiscPainter(name[0], title, active),
              ),
            ),
            if (place != null)
              Positioned(
                left: 57,
                top: 24,
                child: _Badge(text: '${place + 1}.', medal: true),
              )
            else
              Positioned(left: 57, top: 16, child: _CardCount(cards)),
            Positioned(
              top: -6,
              left: 0,
              child: AnimatedScale(
                scale: passed && place == null ? 1 : 0,
                duration: motion(context, 160),
                curve: Curves.easeOutBack,
                child: const _Badge(text: 'passt'),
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
                        _line(
                          note ??
                              (titleText.isEmpty ? '$score Pkt.' : titleText),
                          10.5,
                          active,
                        ),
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

class _DiscPainter extends CustomPainter {
  _DiscPainter(this.initial, this.title, this.active);

  final String initial;
  final core.Title? title;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.width / 2;
    canvas.drawCircle(
      centre + const Offset(0, 2),
      radius,
      Paint()
        ..color = const Color(0x66000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawCircle(centre, radius, Paint()..color = const Color(0xFFE9DDC8));

    // Schärpe des Amts quer über die Marke.
    final stripes = switch (title) {
      core.Title.president => const [
        KomColors.red,
        KomColors.paper,
        KomColors.red,
      ],
      core.Title.vicePresident => const [
        KomColors.blue,
        KomColors.paper,
        KomColors.blue,
      ],
      _ => const <Color>[],
    };
    canvas
      ..save()
      ..clipPath(
        Path()..addOval(Rect.fromCircle(center: centre, radius: radius)),
      )
      ..translate(centre.dx, centre.dy)
      ..rotate(-0.75);
    const stripe = 5.0;
    for (final (i, color) in stripes.indexed) {
      canvas.drawRect(
        Rect.fromLTWH(-radius, radius * 0.42 + i * stripe, 2 * radius, stripe),
        Paint()..color = color,
      );
    }
    canvas.restore();

    final text = TextPainter(
      text: TextSpan(
        text: initial,
        style: const TextStyle(
          fontFamily: displayFont,
          fontWeight: FontWeight.w800,
          fontSize: 25,
          height: 1,
          color: KomColors.ink,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final shift = stripes.isEmpty ? Offset.zero : const Offset(-5, -5);
    text.paint(
      canvas,
      centre + shift - Offset(text.width / 2, text.height / 2 - 1),
    );
    if (title == core.Title.president) {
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
        ..strokeWidth = active ? 4 : 1.5
        ..color = active ? KomColors.brass : KomColors.railDark,
    );
  }

  @override
  bool shouldRepaint(_DiscPainter old) =>
      old.initial != initial || old.title != title || old.active != active;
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
