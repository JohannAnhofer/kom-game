import 'dart:math';

import 'package:card_core/card_core.dart' as core;
import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../card_table_controller.dart';
import '../theme.dart';
import 'motion.dart';
import 'player_picture.dart';
import 'playing_card.dart';
import 'seat_view.dart';

/// Der Kartentisch: Gegner am Rand, der laufende Stich in der Mitte.
class TableView extends StatelessWidget {
  const TableView({
    super.key,
    required this.game,
    required this.seatLook,
    this.apart = false,
    this.laidOut = false,
    this.rowLength,
    this.settled = 0,
    this.highlighted,
    this.turnedUp,
    this.corners = const [],
  });

  final CardTableController game;

  /// Wie der Platz eines Mitspielers aussieht.
  final SeatLook Function(int player) seatLook;

  /// Karten liegen einzeln vor ihrem Spieler (Stichspiele) statt als Stapel
  /// in der Mitte.
  final bool apart;

  /// Statt eines Stichs liegt eine offene Hand in der Mitte. Von jeder Karte
  /// sind Rang und Farbe zu sehen.
  final bool laidOut;

  /// Im offenen Spiel bleiben alle Karten liegen: Jeder legt bis zu so viele in
  /// eine Reihe vor sich.
  final int? rowLength;

  /// So viele der gelegten Karten gehören zu fertigen Stichen und sind dunkler.
  final int settled;

  /// [TablePlay.id] der hervorgehobenen Karten.
  final int? highlighted;

  /// Karte, die vor dem Ausspielen offen vor einem Spieler liegt. Nur mit
  /// [apart].
  final ({int player, core.TableCard card})? turnedUp;

  /// Anzeigen in den unteren Ecken des Tisches: links, dann rechts.
  final List<Widget> corners;

  @override
  Widget build(BuildContext context) {
    final cloth = SettingsScope.of(context).cloth;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final places = placesFor(game, size);
        // Beim Zuschauen sitzt auch unten jemand am Tisch.
        final inner = game.watching
            ? Size(size.width, size.height - SeatView.height - 6)
            : size;
        final sideSeats = size.height > size.width * 0.7;
        final centre = Offset(
          size.width / 2,
          game.watching
              ? size.height / 2
              : size.height / 2 + (sideSeats ? 24 : 34),
        );
        final wide = size.width - (sideSeats ? 170 : 230);
        final rows = switch (rowLength) {
          null => null,
          final length => _Rows.fit(inner, length, {
            for (final p in game.seating) _side(p): places[p]!,
          }),
        };
        var cardWidth =
            rows?.cardWidth ??
            [
              (size.shortestSide * 0.21).clamp(46.0, 110.0),
              size.height * 0.3,
              // Zwischen den seitlichen Plätzen müssen zwei Karten und eine
              // Lücke für die beiden anderen Platz haben.
              if (apart && sideSeats && game.playerCount > 2)
                (size.width / 2 - _seatEdge) / 1.56,
              if (laidOut)
                for (final play in game.pile)
                  wide / (1 + 0.4 * (play.cards.length - 1)),
              // Mehr Karten brauchen auch über- und nebeneinander mehr Platz.
              if (apart && game.playerCount > 4) size.height * 0.16 + 14,
            ].reduce(min);
        if (rows == null &&
            apart &&
            game.playerCount == 4 &&
            _crossHeight(inner, centre, cardWidth) == null) {
          // Nebeneinander müssen alle vier zwischen die seitlichen Plätze.
          cardWidth = min(cardWidth, (size.width - 2 * _seatEdge) / 4.3);
        }
        // Bis zu drei ältere Kombinationen schauen oben heraus. Auf niedrigen
        // Tischen rücken sie zusammen, statt unter den oberen Platz zu geraten.
        final above =
            centre.dy - cardWidth * cardAspect / 2 - (SeatView.height + 6);
        final stackStep = min(cardWidth * 0.42, max(0.0, above / 3));
        // Mitte der Karte Nummer [index], die vor [player] liegt.
        Offset placeOf(int player, int index) => rows != null
            ? rows.place(_side(player), index)
            : apart && !laidOut
            ? centre +
                  (game.playerCount > 4
                      ? _ringOffset(
                          player,
                          game.playerCount,
                          inner,
                          centre,
                          cardWidth,
                        )
                      : _apartOffset(_side(player), inner, centre, cardWidth))
            : centre;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: CustomPaint(painter: _TablePainter(cloth))),
            if (!game.watching) _ownPicture(context),
            for (final (i, corner) in corners.indexed)
              Positioned(
                left: i == 0 ? 34 : null,
                right: i == 0 ? null : 34,
                bottom: 20,
                child: corner,
              ),
            if (turnedUp case (:final player, :final card)?)
              _TurnedUp(
                card: card,
                from: places[player]!,
                centre: placeOf(player, 0),
                cardWidth: cardWidth,
              ),
            for (final (i, play) in _paintOrder)
              _PlayOnTable(
                key: ValueKey(play.id),
                play: play,
                figureOf: game.figureOf,
                age: apart ? 0 : game.pile.length - 1 - i,
                settled: i < settled,
                from: places[play.player]!,
                centre: placeOf(
                  play.player,
                  game.pile
                      .take(i)
                      .where((p) => p.player == play.player)
                      .length,
                ),
                mateOffset: _mateOffset(
                  _side(play.player),
                  inner,
                  centre,
                  cardWidth,
                ),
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
            for (var p = game.watching ? 0 : 1; p < game.playerCount; p++)
              AnimatedPositioned(
                key: ValueKey(tr('Platz $p', 'Place $p')),
                duration: motion(context, 700),
                curve: Curves.easeInOut,
                left: places[p]!.dx - SeatView.width / 2,
                top: places[p]!.dy - SeatView.height / 2,
                child: SeatView(
                  seatLook(p),
                  image: pictureOfPlayer(context, game, p),
                ),
              ),
          ],
        );
      },
    );
  }

  /// Das eigene Bild unten auf dem Rand. Die Karten liegen darüber.
  Widget _ownPicture(BuildContext context) {
    final image = pictureOfPlayer(context, game, game.human);
    if (image == null) return const SizedBox.shrink();
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Center(
        child: PlayerPicture(
          image: image,
          name: '',
          size: 34,
          ring: game.active == game.human
              ? KomColors.brass
              : KomColors.railDark,
        ),
      ),
    );
  }

  /// So weit ragen Plätze am Seitenrand in den Tisch.
  static const _seatEdge = 76.0;

  /// Tischseite von [player]: 0 unten, 1 links, 2 oben, 3 rechts.
  int _side(int player) => switch ((game.playerCount, _seatOf(player))) {
    (2, final seat) => seat * 2,
    (3, 2) => 3,
    (_, final seat) => seat,
  };

  /// Der wievielte im Uhrzeigersinn [player] ist, siehe
  /// [CardTableController.seating].
  int _seatOf(int player) => game.seating.indexOf(player);

  /// Abstand der Karten oben und unten von der Mitte, wenn sie im Kreuz
  /// liegen; `null`, wenn der Tisch dafür zu niedrig ist.
  static double? _crossHeight(Size size, Offset centre, double cardWidth) {
    final cardHeight = cardWidth * cardAspect;
    final up = centre.dy - cardHeight / 2 - (SeatView.height + 6);
    final down = size.height - centre.dy - cardHeight / 2 - 8;
    final dy = min(min(up, down), cardHeight * 0.52);
    return dy < cardHeight * 0.4 ? null : dy;
  }

  /// Wie weit bei einer Ansage die zweite Karte des Paars unter der gelegten
  /// hervorschaut. Rang und Farbe stehen oben links. Links und rechts am Tisch
  /// ist neben der Karte kein Platz, dort schaut sie oben heraus.
  static Offset _mateOffset(
    int side,
    Size size,
    Offset centre,
    double cardWidth,
  ) => side.isOdd && _crossHeight(size, centre, cardWidth) != null
      // Links etwas zur Mitte, weg vom Platz am Rand.
      ? Offset(side == 1 ? cardWidth * 0.1 : 0, -cardWidth * 0.66)
      : Offset(-cardWidth * 0.46, 0);

  /// Platz der Karte an der Tischseite [side] rund um die Mitte des Tisches.
  static Offset _apartOffset(
    int side,
    Size size,
    Offset centre,
    double cardWidth,
  ) {
    final dy = _crossHeight(size, centre, cardWidth);
    if (dy == null) {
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
  /// Wert links oben immer zu sehen. Ein angesagtes Paar liegt aus demselben
  /// Grund über den anderen Karten.
  Iterable<(int, TablePlay)> get _paintOrder {
    final plays = game.pile.indexed;
    final count = game.playerCount;
    if (!apart || count <= 4) {
      return [
        ...plays.where((p) => p.$2.meld == null),
        ...plays.where((p) => p.$2.meld != null),
      ];
    }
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

  /// Wo jeder Spieler sitzt. Der eigene Platz ist unten vor dem Tisch; beim
  /// Zuschauen sitzt dort jemand wie die anderen am Rand.
  static Map<int, Offset> placesFor(CardTableController game, Size size) {
    final seats = seatCentres(size, game.playerCount - 1);
    return {
      for (final (i, player) in game.seating.indexed)
        player: i > 0
            ? seats[i - 1]
            : Offset(
                size.width / 2,
                game.watching
                    ? size.height - SeatView.height / 2 - 2
                    : size.height + 40,
              ),
    };
  }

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

/// Die offenen Reihen vor den Spielern, wenn alle Karten liegen bleiben.
class _Rows {
  const _Rows(this.cardWidth, this.length, this._centres);

  /// Größte Karten, mit denen jede Reihe zu [length] Karten Platz hat. [places]
  /// sind die Plätze der Spieler nach Tischseite: 0 unten, 1 links, 2 oben,
  /// 3 rechts.
  factory _Rows.fit(Size size, int length, Map<int, Offset> places) {
    // Breite einer Reihe und Höhe einer Karte, gemessen in Kartenbreiten.
    final long = 1 + _step * (length - 1);
    const high = cardAspect;
    const half = SeatView.height / 2;
    final middle = size.width / 2;
    final largest = min(110.0, size.shortestSide * 0.21);

    // Wie am echten Tisch: links und rechts unter den Plätzen, die eigene
    // Reihe darunter, oben eine unter dem Platz gegenüber.
    final sides = places[1]!.dy + half + _gap;
    final corners = size.height - _cornerHeight;
    // Die eigene Reihe liegt über den Anzeigen in den Ecken oder dazwischen.
    final aboveCorners = (corners - sides - 2 * _gap) / 2 / high;
    final betweenCorners = [
      (size.height - sides - 2 * _gap) / 2 / high,
      (corners - sides) / high,
      (size.width - 2 * _cornerWidth) / long,
    ].reduce(min);
    final cross = [
      largest,
      (middle - _edge - _gap / 2) / long,
      max(aboveCorners, betweenCorners),
      if (places[2] case final top?) ...[
        (sides - top.dy - half - 2 * _gap) / high,
        (size.width - 2 * (SeatView.width + _gap)) / long,
      ],
    ].reduce(min);

    // Auf niedrigen Tischen: alle Reihen nebeneinander unter den Plätzen.
    final order = [
      for (final side in const [1, 2, 0, 3])
        if (places.containsKey(side)) side,
    ];
    final under =
        [
          for (final side in order)
            if (side != 0) places[side]!.dy,
        ].reduce(max) +
        half +
        _gap / 2;
    final column = (size.width - 2 * _cornerWidth) / order.length;
    final line = [
      largest,
      (column - _gap) / long,
      (size.height - under - _gap / 2) / high,
    ].reduce(min);

    if (line >= cross) {
      final y = (under + size.height - _gap / 2) / 2;
      return _Rows(line, length, {
        for (final (i, side) in order.indexed)
          side: Offset(_cornerWidth + column * (i + 0.5), y),
      });
    }
    final height = cross * high;
    final aside = (_edge + middle - _gap / 2) / 2;
    // Was an Höhe übrig bleibt, kommt zwischen die Reihen.
    final bottom = cross <= aboveCorners ? corners - _gap : size.height - _gap;
    final spare = max(0.0, bottom - sides - 2 * height - _gap);
    return _Rows(cross, length, {
      0: Offset(middle, sides + height * 1.5 + _gap + min(spare, height) / 2),
      1: Offset(aside, sides + height / 2),
      3: Offset(size.width - aside, sides + height / 2),
      if (places[2] case final top?)
        2: Offset(middle, top.dy + half + _gap + height / 2),
    });
  }

  /// So viel von einer Karte schaut unter der nächsten hervor: Rang und Farbe.
  static const _step = 0.42;
  static const _gap = 6.0;

  /// Bande des Tisches.
  static const _edge = 16.0;

  /// Anzeigen in den unteren Ecken samt Rand.
  static const _cornerWidth = 98.0;
  static const _cornerHeight = 70.0;

  final double cardWidth;
  final int length;
  final Map<int, Offset> _centres;

  /// Mitte der Karte Nummer [index] in der Reihe an der Tischseite [side].
  Offset place(int side, int index) =>
      _centres[side]! +
      Offset((index - (length - 1) / 2) * _step * cardWidth, 0);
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

/// Eine offene Karte vor ihrem Spieler, die noch zu seiner Hand gehört.
class _TurnedUp extends StatelessWidget {
  const _TurnedUp({
    required this.card,
    required this.from,
    required this.centre,
    required this.cardWidth,
  });

  final core.TableCard card;
  final Offset from;
  final Offset centre;
  final double cardWidth;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Offset>(
    tween: Tween(begin: from, end: centre),
    duration: motion(context, 380),
    curve: Curves.easeOutCubic,
    builder: (_, offset, child) => Positioned(
      left: offset.dx - cardWidth / 2,
      top: offset.dy - cardWidth * cardAspect / 2,
      child: child!,
    ),
    child: IgnorePointer(
      child: Semantics(
        label: tr(
          'Aufgeschlagen: ${cardName(card)}',
          'Turned up: ${cardName(card)}',
        ),
        excludeSemantics: true,
        child: PlayingCard(card: card, width: cardWidth),
      ),
    ),
  );
}

/// Eine gelegte Kombination: fliegt vom Spieler in die Mitte, rückt nach
/// hinten, wenn sie geschlagen wird, und wandert am Ende zum Stichgewinner.
class _PlayOnTable extends StatelessWidget {
  const _PlayOnTable({
    super.key,
    required this.play,
    required this.figureOf,
    required this.age,
    required this.settled,
    required this.from,
    required this.centre,
    required this.mateOffset,
    required this.highlighted,
    required this.sweepTo,
    required this.cardWidth,
    required this.maxWidth,
    required this.historyStep,
  });

  final TablePlay play;
  final CardFigure? Function(core.TableCard) figureOf;

  /// 0 = oberste Kombination.
  final int age;

  /// Gehört im offenen Spiel zu einem fertigen Stich.
  final bool settled;
  final Offset from;
  final Offset centre;

  /// Versatz der hergezeigten Karte bei einer Ansage.
  final Offset mateOffset;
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
        label: [
          tr(
            'Gelegt: ${play.cards.map(cardName).join(', ')}',
            'Played: ${play.cards.map(cardName).join(', ')}',
          ),
          if (play.meld case (:final mate, :final eyes))
            tr(
              '$eyes angesagt mit ${cardName(mate)}',
              '$eyes declared with ${cardName(mate)}',
            ),
        ].join(', '),
        excludeSemantics: true,
        child: SizedBox(
          width: width,
          height: height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (play.meld case (:final mate, eyes: _))
                Positioned(
                  left: mateOffset.dx,
                  top: mateOffset.dy,
                  // Sie gehört nicht zum Stich und geht zurück auf die Hand.
                  child: AnimatedOpacity(
                    opacity: target == null ? 1 : 0,
                    duration: motion(context, 120),
                    child: PlayingCard(card: mate, width: cardWidth),
                  ),
                ),
              for (final (i, c) in play.cards.indexed)
                Positioned(
                  left: i * step,
                  child: PlayingCard(
                    card: c,
                    width: cardWidth,
                    dimmed: age > 0 || settled,
                    fresh: highlighted,
                    figure: figureOf(c),
                  ),
                ),
              if (play.meld case (mate: _, :final eyes))
                Positioned(
                  right: cardWidth * 0.06,
                  top: cardWidth * 0.06,
                  child: _MeldBadge(eyes, cardWidth),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Die angesagten Augen auf der gelegten Karte: 20 oder 40.
class _MeldBadge extends StatelessWidget {
  const _MeldBadge(this.eyes, this.cardWidth);
  final int eyes;
  final double cardWidth;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: KomColors.brass,
      borderRadius: BorderRadius.circular(cardWidth * 0.1),
      border: Border.all(color: KomColors.ink, width: 0.8),
    ),
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: cardWidth * 0.06),
      child: Text(
        '$eyes',
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: KomColors.ink,
          fontSize: cardWidth * 0.32,
          fontWeight: FontWeight.w700,
          height: 1.2,
        ),
      ),
    ),
  );
}
