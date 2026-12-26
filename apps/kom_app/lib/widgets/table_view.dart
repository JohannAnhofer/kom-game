import 'dart:math';

import 'package:card_core/card_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../card_table_controller.dart';
import '../theme.dart';
import 'motion.dart';
import 'playing_card.dart';
import 'seat_view.dart';

/// Der Kartentisch: Gegner am Rand, der laufende Stich in der Mitte.
class TableView extends StatelessWidget {
  const TableView({
    super.key,
    required this.game,
    required this.seatLook,
    this.apart = false,
    this.highlighted,
    this.corners = const [],
  });

  final CardTableController game;

  /// Wie der Platz eines Mitspielers aussieht.
  final SeatLook Function(int player) seatLook;

  /// Karten liegen einzeln vor ihrem Spieler (Stichspiele) statt als Stapel
  /// in der Mitte.
  final bool apart;

  /// [TablePlay.id] der hervorgehobenen Karten.
  final int? highlighted;

  /// Anzeigen in den unteren Ecken des Tisches: links, dann rechts.
  final List<Widget> corners;

  @override
  Widget build(BuildContext context) {
    final cloth = SettingsScope.of(context).cloth;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final seats = seatCentres(size, game.playerCount - 1);
        // Spieler 0 sitzt unten vor dem Tisch.
        final places = {
          for (final (i, player) in game.seating.indexed)
            player: i == 0
                ? Offset(size.width / 2, size.height + 40)
                : seats[i - 1],
        };
        final sideSeats = size.height > size.width * 0.7;
        final centre = Offset(
          size.width / 2,
          size.height / 2 + (sideSeats ? 24 : 34),
        );
        final wide = size.width - (sideSeats ? 170 : 230);
        final cardWidth = [
          (size.shortestSide * 0.21).clamp(46.0, 110.0),
          size.height * 0.3,
          // Zwischen den seitlichen Plätzen müssen zwei Karten und eine
          // Lücke für die beiden anderen Platz haben.
          if (apart && sideSeats && game.playerCount > 2)
            (size.width / 2 - _seatEdge) / 1.56,
          // Mehr Karten brauchen auch über- und nebeneinander mehr Platz.
          if (apart && game.playerCount > 4) size.height * 0.16 + 14,
        ].reduce(min);
        // Bis zu drei ältere Kombinationen schauen oben heraus. Auf niedrigen
        // Tischen rücken sie zusammen, statt unter den oberen Platz zu geraten.
        final above =
            centre.dy - cardWidth * cardAspect / 2 - (SeatView.height + 6);
        final stackStep = min(cardWidth * 0.42, max(0.0, above / 3));
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: CustomPaint(painter: _TablePainter(cloth))),
            for (final (i, corner) in corners.indexed)
              Positioned(
                left: i == 0 ? 34 : null,
                right: i == 0 ? null : 34,
                bottom: 20,
                child: corner,
              ),
            for (final (i, play) in _paintOrder)
              _PlayOnTable(
                key: ValueKey(play.id),
                play: play,
                figureOf: game.figureOf,
                age: apart ? 0 : game.pile.length - 1 - i,
                from: places[play.player]!,
                centre: apart
                    ? centre +
                          (game.playerCount > 4
                              ? _ringOffset(
                                  play.player,
                                  game.playerCount,
                                  size,
                                  centre,
                                  cardWidth,
                                )
                              : _apartOffset(
                                  _side(play.player),
                                  size,
                                  centre,
                                  cardWidth,
                                ))
                    : centre,
                highlighted: play.id == highlighted,
                sweepTo: places[game.sweepTo],
                cardWidth: cardWidth,
                maxWidth: wide,
                historyStep: apart
                    ? Offset.zero
                    : sideSeats
                    ? Offset(0, -stackStep)
                    : Offset(-cardWidth * 0.42, 0),
              ),
            for (var p = 1; p < game.playerCount; p++)
              AnimatedPositioned(
                key: ValueKey('Platz $p'),
                duration: motion(context, 700),
                curve: Curves.easeInOut,
                left: places[p]!.dx - SeatView.width / 2,
                top: places[p]!.dy - SeatView.height / 2,
                child: SeatView(seatLook(p)),
              ),
          ],
        );
      },
    );
  }

  /// So weit ragen Plätze am Seitenrand in den Tisch.
  static const _seatEdge = 76.0;

  /// Tischseite von [player]: 0 unten, 1 links, 2 oben, 3 rechts.
  int _side(int player) => switch (game.playerCount) {
    2 => player * 2,
    3 when player == 2 => 3,
    _ => player,
  };

  /// Platz der Karte an der Tischseite [side] rund um die Mitte des Tisches.
  static Offset _apartOffset(
    int side,
    Size size,
    Offset centre,
    double cardWidth,
  ) {
    final cardHeight = cardWidth * cardAspect;
    final up = centre.dy - cardHeight / 2 - (SeatView.height + 6);
    final down = size.height - centre.dy - cardHeight / 2 - 8;
    final dy = min(min(up, down), cardHeight * 0.52);
    if (dy < cardHeight * 0.4) {
      // Zu niedrig für ein Kreuz: alle vier nebeneinander.
      const order = [2, 0, 1, 3];
      return Offset((order[side] - 1.5) * cardWidth * 1.1, 0);
    }
    return switch (side) {
      0 => Offset(0, dy),
      1 => Offset(-cardWidth * 1.06, 0),
      2 => Offset(0, -dy),
      _ => Offset(cardWidth * 1.06, 0),
    };
  }

  /// Die gelegten Karten mit ihrer Nummer im Stich, die unterste zuerst. Auf
  /// dem Ring überlappen sie sich; von links nach rechts gemalt bleibt der
  /// Wert links oben immer zu sehen.
  Iterable<(int, TablePlay)> get _paintOrder {
    final plays = game.pile.indexed;
    final count = game.playerCount;
    if (!apart || count <= 4) return plays;
    return plays.toList()..sort(
      (a, b) =>
          _across(a.$2.player, count).compareTo(_across(b.$2.player, count)),
    );
  }

  /// Wie weit rechts [player] auf dem Ring sitzt, von -1 bis 1.
  static double _across(int player, int count) => -sin(2 * pi * player / count);

  /// Platz der Karte von [player] auf einem Ring um die Mitte, wenn mehr als
  /// vier spielen.
  static Offset _ringOffset(
    int player,
    int count,
    Size size,
    Offset centre,
    double cardWidth,
  ) {
    final cardHeight = cardWidth * cardAspect;
    final up = centre.dy - cardHeight / 2 - (SeatView.height + 6);
    final down = size.height - centre.dy - cardHeight / 2 - 8;
    final ry = min(min(up, down), cardHeight * 1.25);
    if (ry < cardHeight * 0.8) {
      // Zu niedrig für einen Ring: alle nebeneinander, von links nach rechts
      // wie die Plätze.
      final order = [for (var p = 0; p < count; p++) p]
        ..sort((a, b) => _across(a, count).compareTo(_across(b, count)));
      final step = min(
        cardWidth * 1.1,
        (size.width - 2 * _cornerWidth - cardWidth) / (count - 1),
      );
      return Offset(
        (order.indexOf(player) - (count - 1) / 2) * step,
        min(0, down),
      );
    }
    // Was dem Ring auf niedrigen Tischen an Höhe fehlt, bekommt er in der
    // Breite, sonst verdecken sich die Werte.
    final rx = min(
      size.width / 2 - _seatEdge - 8 - cardWidth / 2,
      cardWidth * 1.8 * (cardHeight * 1.25 / ry),
    );
    return Offset(
      _across(player, count) * rx,
      cos(2 * pi * player / count) * ry,
    );
  }

  /// Breite der Anzeigen in den unteren Ecken samt Rand.
  static const _cornerWidth = 100.0;

  /// Verteilt [count] Gegner im Uhrzeigersinn: links hinauf, oben entlang,
  /// rechts hinunter.
  static List<Offset> seatCentres(Size size, int count) {
    const dx = SeatView.width / 2 + 2;
    const top = SeatView.height / 2 + 4;
    final bottom = max(top, size.height - SeatView.height / 2 - 14);
    final side = bottom - top;
    final across = size.width - 2 * dx;
    final total = 2 * side + across;
    // Oben wird mehr Platz je Gegner gebraucht als an den Seiten; im
    // Hochformat sitzt darum bei ungerader Zahl genau einer in der Mitte.
    return [
      for (var i = 0; i < count; i++)
        () {
          final d = total * (i + 0.5) / count;
          if (d < side) return Offset(dx, bottom - d);
          if (d <= side + across) return Offset(dx + d - side, top);
          return Offset(size.width - dx, top + d - side - across);
        }(),
    ];
  }
}

class _TablePainter extends CustomPainter {
  _TablePainter(this.cloth);
  final Cloth cloth;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = Rect.fromLTRB(14, 20, size.width - 14, size.height);
    final radius = Radius.circular(min(size.width, size.height) * 0.3);
    final rail = RRect.fromRectAndRadius(outer, radius);
    canvas
      ..drawRRect(
        rail.shift(const Offset(0, 6)),
        Paint()
          ..color = const Color(0x80000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      )
      ..drawRRect(
        rail,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [KomColors.rail, KomColors.railDark],
          ).createShader(outer),
      )
      ..drawRRect(rail.deflate(11), Paint()..color = KomColors.railDark);
    final felt = rail.deflate(13);
    canvas.drawRRect(
      felt,
      Paint()
        ..shader = RadialGradient(
          radius: 0.8 * felt.longestSide / felt.shortestSide,
          colors: [cloth.light, cloth.dark],
        ).createShader(felt.outerRect),
    );
    // Ziernaht im Tuch.
    canvas.drawRRect(
      felt.deflate(9),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = KomColors.brass.withValues(alpha: 0.45),
    );
  }

  @override
  bool shouldRepaint(_TablePainter old) => old.cloth != cloth;
}

/// Lage einer gelegten Kombination auf dem Tisch.
class _Pose {
  const _Pose(this.offset, this.angle, this.scale, this.opacity);
  final Offset offset;
  final double angle;
  final double scale;
  final double opacity;

  @override
  bool operator ==(Object other) =>
      other is _Pose &&
      other.offset == offset &&
      other.angle == angle &&
      other.scale == scale &&
      other.opacity == opacity;

  @override
  int get hashCode => Object.hash(offset, angle, scale, opacity);
}

class _PoseTween extends Tween<_Pose> {
  _PoseTween({super.begin, super.end});

  @override
  _Pose lerp(double t) {
    final a = begin!;
    final b = end!;
    double mix(double x, double y) => x + (y - x) * t;
    return _Pose(
      Offset.lerp(a.offset, b.offset, t)!,
      mix(a.angle, b.angle),
      mix(a.scale, b.scale),
      mix(a.opacity, b.opacity).clamp(0, 1),
    );
  }
}

/// Eine gelegte Kombination: fliegt vom Spieler in die Mitte, rückt nach
/// hinten, wenn sie geschlagen wird, und wandert am Ende zum Stichgewinner.
class _PlayOnTable extends StatelessWidget {
  const _PlayOnTable({
    super.key,
    required this.play,
    required this.figureOf,
    required this.age,
    required this.from,
    required this.centre,
    required this.highlighted,
    required this.sweepTo,
    required this.cardWidth,
    required this.maxWidth,
    required this.historyStep,
  });

  final TablePlay play;
  final CardFigure? Function(core.Card) figureOf;

  /// 0 = oberste Kombination.
  final int age;
  final Offset from;
  final Offset centre;
  final bool highlighted;
  final Offset? sweepTo;
  final double cardWidth;
  final double maxWidth;

  /// Versatz je älterer Kombination, damit deren Rang sichtbar bleibt.
  final Offset historyStep;

  @override
  Widget build(BuildContext context) {
    final n = play.cards.length;
    final step = n == 1
        ? 0.0
        : min(cardWidth * 0.5, (maxWidth - cardWidth) / (n - 1));
    final width = cardWidth + step * (n - 1);
    final height = cardWidth * cardAspect;
    final tilt = ((play.id * 37) % 7 - 3) * 0.012;

    final target = sweepTo;
    final pose = target != null
        ? _Pose(target, 0, 0.3, 0)
        : _Pose(
            centre + historyStep * min(age, 3).toDouble(),
            tilt,
            1,
            age > 3 ? 0 : 1,
          );
    return TweenAnimationBuilder<_Pose>(
      tween: _PoseTween(begin: _Pose(from, tilt * 8, 0.5, 1), end: pose),
      duration: motion(context, 380),
      curve: Curves.easeOutCubic,
      builder: (_, p, child) => Positioned(
        left: p.offset.dx - width / 2,
        top: p.offset.dy - height / 2,
        child: IgnorePointer(
          child: Opacity(
            opacity: p.opacity,
            child: Transform.rotate(
              angle: p.angle,
              child: Transform.scale(scale: p.scale, child: child),
            ),
          ),
        ),
      ),
      child: Semantics(
        label: 'Gelegt: ${play.cards.map(cardName).join(', ')}',
        excludeSemantics: true,
        child: SizedBox(
          width: width,
          height: height,
          child: Stack(
            children: [
              for (final (i, c) in play.cards.indexed)
                Positioned(
                  left: i * step,
                  child: PlayingCard(
                    card: c,
                    width: cardWidth,
                    dimmed: age > 0,
                    fresh: highlighted,
                    figure: figureOf(c),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
