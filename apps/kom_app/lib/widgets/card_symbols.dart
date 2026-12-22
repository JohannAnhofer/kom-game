import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;

import '../theme.dart';

/// Farbzeichen als Pfad. Gezeichnet statt als Schriftzeichen, damit sie auf
/// jedem Gerät gleich aussehen und nie als Emoji erscheinen.
Path suitPath(core.Suit suit, Rect r) {
  double x(double v) => r.left + v * r.width;
  double y(double v) => r.top + v * r.height;
  final path = Path();
  void stem() {
    path
      ..moveTo(x(.5), y(.55))
      ..quadraticBezierTo(x(.5), y(.88), x(.3), y(1))
      ..lineTo(x(.7), y(1))
      ..quadraticBezierTo(x(.5), y(.88), x(.5), y(.55))
      ..close();
  }

  switch (suit) {
    case core.Suit.hearts:
      path
        ..moveTo(x(.5), y(1))
        ..cubicTo(x(.3), y(.76), x(0), y(.6), x(0), y(.3))
        ..cubicTo(x(0), y(-.04), x(.42), y(-.06), x(.5), y(.26))
        ..cubicTo(x(.58), y(-.06), x(1), y(-.04), x(1), y(.3))
        ..cubicTo(x(1), y(.6), x(.7), y(.76), x(.5), y(1))
        ..close();
    case core.Suit.diamonds:
      path
        ..moveTo(x(.5), y(0))
        ..quadraticBezierTo(x(.66), y(.28), x(.9), y(.5))
        ..quadraticBezierTo(x(.66), y(.72), x(.5), y(1))
        ..quadraticBezierTo(x(.34), y(.72), x(.1), y(.5))
        ..quadraticBezierTo(x(.34), y(.28), x(.5), y(0))
        ..close();
    case core.Suit.spades:
      path
        ..moveTo(x(.5), y(0))
        ..cubicTo(x(.68), y(.24), x(1), y(.36), x(1), y(.6))
        ..cubicTo(x(1), y(.86), x(.62), y(.88), x(.5), y(.64))
        ..cubicTo(x(.38), y(.88), x(0), y(.86), x(0), y(.6))
        ..cubicTo(x(0), y(.36), x(.32), y(.24), x(.5), y(0))
        ..close();
      stem();
    case core.Suit.clubs:
      final radius = r.width * .235;
      for (final c in [
        Offset(x(.5), y(.24)),
        Offset(x(.235), y(.6)),
        Offset(x(.765), y(.6)),
        Offset(x(.5), y(.52)),
      ]) {
        path.addOval(
          Rect.fromCircle(
            center: c,
            radius: c == Offset(x(.5), y(.52)) ? radius * .6 : radius,
          ),
        );
      }
      stem();
    case core.Suit.none:
      path.addPath(starPath(r.center, r.width / 2), Offset.zero);
  }
  return path;
}

Path starPath(Offset centre, double radius) {
  final points = [
    for (var i = 0; i < 10; i++)
      centre +
          Offset.fromDirection(
            -pi / 2 + i * pi / 5,
            i.isEven ? radius : radius * 0.45,
          ),
  ];
  return Path()..addPolygon(points, true);
}

Path crownPath(Rect r) => Path()
  ..addPolygon([
    r.bottomLeft,
    r.topLeft,
    Offset(r.left + r.width * .27, r.top + r.height * .55),
    r.topCenter,
    Offset(r.left + r.width * .73, r.top + r.height * .55),
    r.topRight,
    r.bottomRight,
  ], true);

/// Narrenkappe mit drei Zipfeln und Schellen, das Bild des Jokers.
void paintJesterCap(Canvas canvas, Rect r) {
  Offset p(double x, double y) =>
      Offset(r.left + x * r.width, r.top + y * r.height);
  Path horn(Offset from, Offset c1, Offset tip, Offset c2, Offset to) => Path()
    ..moveTo(from.dx, from.dy)
    ..quadraticBezierTo(c1.dx, c1.dy, tip.dx, tip.dy)
    ..quadraticBezierTo(c2.dx, c2.dy, to.dx, to.dy)
    ..close();

  canvas
    ..drawPath(
      horn(p(.18, .8), p(.12, .2), p(.02, .52), p(.3, -.12), p(.56, .8)),
      Paint()..color = KomColors.red,
    )
    ..drawPath(
      horn(p(.82, .8), p(.88, .2), p(.98, .52), p(.7, -.12), p(.44, .8)),
      Paint()..color = KomColors.blue,
    )
    ..drawPath(
      horn(p(.28, .8), p(.36, .3), p(.5, .06), p(.64, .3), p(.72, .8)),
      Paint()..color = KomColors.plum,
    );
  final brass = Paint()..color = KomColors.brass;
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromPoints(p(.14, .78), p(.86, .96)),
      Radius.circular(r.height * .05),
    ),
    brass,
  );
  for (final bell in [p(.03, .56), p(.5, .05), p(.97, .56)]) {
    canvas.drawCircle(bell, r.width * .075, brass);
  }
}
