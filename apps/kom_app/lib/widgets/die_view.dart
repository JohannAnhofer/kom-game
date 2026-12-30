import 'dart:math';

import 'package:card_core/card_core.dart' show tr;
import 'package:krone_core/krone_core.dart' show Die;
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math_64.dart' show Matrix3, Vector3;

import '../theme.dart';

/// Ein Würfel, der mit [value] nach vorne liegen bleibt. Neue Werte und neue
/// Schlüssel lassen ihn wieder rollen.
class DieView extends StatefulWidget {
  const DieView({
    super.key,
    required this.die,
    required this.value,
    required this.size,
    this.rollTime = const Duration(milliseconds: 1200),
    this.highlighted = false,
  });

  final Die die;
  final int value;
  final double size;

  /// So lange rollt er. Wo Bewegung reduziert werden soll, liegt er gleich.
  final Duration rollTime;

  /// Hebt ihn hervor, z. B. als höchsten Wurf.
  final bool highlighted;

  @override
  State<DieView> createState() => _DieViewState();
}

class _DieViewState extends State<DieView> with SingleTickerProviderStateMixin {
  static final _random = Random();

  late final _roll = AnimationController(vsync: this);

  /// Umdrehungen beim Rollen, waagrecht und senkrecht.
  late (double, double) _turns;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) _start();
  }

  @override
  void didUpdateWidget(DieView old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value || old.die != widget.die) _start();
  }

  void _start() {
    _started = true;
    // Um zwei Achsen zugleich, damit er taumelt statt sich nur zu drehen.
    double turns() =>
        (1.2 + _random.nextDouble()) * (_random.nextBool() ? 1 : -1);
    _turns = (turns(), turns());
    if (MediaQuery.disableAnimationsOf(context) ||
        widget.rollTime == Duration.zero) {
      _roll.value = 1;
      return;
    }
    // Nicht alle Würfel kommen im selben Augenblick zur Ruhe.
    _roll.duration = widget.rollTime * (0.75 + 0.25 * _random.nextDouble());
    _roll.forward(from: 0);
  }

  @override
  void dispose() {
    _roll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: tr(
      'Würfel mit ${widget.die.sides} Seiten: ${widget.value}',
      'Die with ${widget.die.sides} sides: ${widget.value}',
    ),
    child: AnimatedBuilder(
      animation: _roll,
      builder: (context, _) {
        final left = 1 - Curves.easeOutCubic.transform(_roll.value);
        return CustomPaint(
          size: Size.square(widget.size),
          painter: _DiePainter(
            solid: _Solid.of(widget.die),
            value: widget.value,
            spin:
                Matrix3.rotationX(_turns.$1 * left * 2 * pi) *
                        Matrix3.rotationY(_turns.$2 * left * 2 * pi)
                    as Matrix3,
            // Zwei immer kleinere Hüpfer.
            lift: (sin(_roll.value * 2 * pi).abs()) * left * 0.35,
            highlighted: widget.highlighted,
          ),
        );
      },
    ),
  );
}

/// Eine Seite eines Würfels.
class _Face {
  _Face(this.corners, this.up)
    : centre =
          corners.fold(Vector3.zero(), (sum, c) => sum + c) /
          corners.length.toDouble() {
    normal = centre.normalized();
    up.sub(normal * normal.dot(up));
    up.normalize();
  }

  /// Der Reihe nach rundherum.
  final List<Vector3> corners;
  final Vector3 centre;
  late final Vector3 normal;

  /// Hier ist auf der Seite oben.
  final Vector3 up;
}

/// Körper eines Würfels, Ecken im Abstand 1 von der Mitte. Seite `i` trägt die
/// Zahl `i + 1`.
class _Solid {
  _Solid(this.die, this.color, this.textSize, List<_Face> faces)
    : faces = _numbered(faces);

  final Die die;
  final Color color;

  /// Schriftgröße im Verhältnis zum halben Durchmesser.
  final double textSize;
  final List<_Face> faces;

  static final _all = {
    Die.d4: _Solid(
      Die.d4,
      const Color(0xFF2F7D4A),
      0.62,
      _triangles([
        Vector3(1, 1, 1),
        Vector3(1, -1, -1),
        Vector3(-1, 1, -1),
        Vector3(-1, -1, 1),
      ]),
    ),
    Die.d6: _Solid(Die.d6, KomColors.paper, 0, _squares()),
    Die.d8: _Solid(
      Die.d8,
      KomColors.blue,
      0.56,
      _triangles([
        for (final s in [1.0, -1.0]) ...[
          Vector3(s, 0, 0),
          Vector3(0, s, 0),
          Vector3(0, 0, s),
        ],
      ]),
    ),
    Die.d20: _Solid(
      Die.d20,
      KomColors.plum,
      0.46,
      _triangles([
        for (final a in [1.0, -1.0])
          for (final b in [_golden, -_golden]) ...[
            Vector3(0, a, b),
            Vector3(a, b, 0),
            Vector3(b, 0, a),
          ],
      ]),
    ),
  };

  static final double _golden = (1 + sqrt(5)) / 2;

  static _Solid of(Die die) => _all[die]!;

  /// Alle Dreiecke aus benachbarten [corners].
  static List<_Face> _triangles(List<Vector3> corners) {
    for (final c in corners) {
      c.normalize();
    }
    var edge = double.infinity;
    for (final a in corners) {
      for (final b in corners) {
        if (a != b) edge = min(edge, a.distanceTo(b));
      }
    }
    bool near(Vector3 a, Vector3 b) => (a.distanceTo(b) - edge).abs() < 0.001;
    return [
      for (final (i, a) in corners.indexed)
        for (final (j, b) in corners.indexed.skip(i + 1))
          for (final c in corners.skip(j + 1))
            if (near(a, b) && near(b, c) && near(a, c))
              _Face([a, b, c], a.clone()),
    ];
  }

  static List<_Face> _squares() {
    final r = 1 / sqrt(3);
    return [
      for (final (n, u) in [
        (Vector3(0, 0, 1), Vector3(0, 1, 0)),
        (Vector3(0, 1, 0), Vector3(1, 0, 0)),
        (Vector3(1, 0, 0), Vector3(0, 0, 1)),
        (Vector3(-1, 0, 0), Vector3(0, 0, 1)),
        (Vector3(0, -1, 0), Vector3(1, 0, 0)),
        (Vector3(0, 0, -1), Vector3(0, 1, 0)),
      ])
        () {
          final side = u.cross(n);
          return _Face([
            (n + u + side) * r,
            (n + u - side) * r,
            (n - u - side) * r,
            (n - u + side) * r,
          ], u.clone());
        }(),
    ];
  }

  /// Gegenüberliegende Seiten ergeben zusammen immer dieselbe Summe, wie bei
  /// echten Würfeln. Beim Vierseiter liegt keine Seite einer anderen gegenüber.
  static List<_Face> _numbered(List<_Face> faces) {
    final result = List<_Face?>.filled(faces.length, null);
    // Benachbarte Seiten sollen weit auseinanderliegende Zahlen tragen.
    var low = 0;
    var takeLow = true;
    for (final face in faces) {
      if (result.contains(face)) continue;
      final other = faces
          .where((f) => f.normal.dot(face.normal) < -0.999)
          .firstOrNull;
      if (other == null) {
        result[low++] = face;
        continue;
      }
      final high = faces.length - 1 - low;
      result[takeLow ? low : high] = face;
      result[takeLow ? high : low] = other;
      takeLow = !takeLow;
      low++;
    }
    return result.cast();
  }

  /// Dreht die Seite mit [value] nach vorne, leicht gekippt, damit man auch
  /// die Seiten daneben sieht.
  Matrix3 facing(int value) {
    final face = faces[value - 1];
    final upright = Matrix3.zero()
      ..setRow(0, face.up.cross(face.normal))
      ..setRow(1, face.up)
      ..setRow(2, face.normal);
    final tilt = switch (die) {
      Die.d20 => 0.0,
      Die.d8 => 0.16,
      _ => 0.38,
    };
    return Matrix3.rotationX(tilt) * Matrix3.rotationY(-tilt) * upright
        as Matrix3;
  }

  /// Die Zahl, die man in der Lage [turn] von vorne sieht.
  int front(Matrix3 turn) {
    double depth(_Face f) => turn.transformed(f.normal).z;
    return faces.indexOf(faces.reduce((a, b) => depth(b) > depth(a) ? b : a)) +
        1;
  }
}

/// Die Zahl, die nach dem Rollen auf [value] wirklich vorne liegt.
@visibleForTesting
int dieFront(Die die, int value) {
  final solid = _Solid.of(die);
  return solid.front(solid.facing(value));
}

/// Ob der Würfel, den [painter] zeichnet, schon liegt.
@visibleForTesting
bool dieIsAtRest(CustomPainter painter) =>
    (painter as _DiePainter).spin.isIdentity();

class _DiePainter extends CustomPainter {
  _DiePainter({
    required this.solid,
    required this.value,
    required this.spin,
    required this.lift,
    required this.highlighted,
  });

  final _Solid solid;
  final int value;
  final Matrix3 spin;

  /// Höhe über dem Tisch im Verhältnis zur Größe.
  final double lift;
  final bool highlighted;

  static final _light = Vector3(-0.45, 0.65, 0.6)..normalize();

  static const _pips = {
    1: [(0, 0)],
    2: [(-1, -1), (1, 1)],
    3: [(-1, -1), (0, 0), (1, 1)],
    4: [(-1, -1), (1, -1), (-1, 1), (1, 1)],
    5: [(-1, -1), (1, -1), (0, 0), (-1, 1), (1, 1)],
    6: [(-1, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (1, 1)],
  };

  static final Map<(int, Color, double), TextPainter> _numbers = {};

  /// Die Zahl [n], einmal gesetzt für alle Bilder der Animation.
  static TextPainter _number(int n, Color color, double fontSize) =>
      _numbers.putIfAbsent((n, color, fontSize), () {
        return TextPainter(
          text: TextSpan(
            text: '$n',
            style: TextStyle(
              fontFamily: displayFont,
              fontWeight: FontWeight.w800,
              fontSize: fontSize,
              height: 1,
              color: color,
              // Sonst sind sie auf dem Kopf nicht zu unterscheiden.
              decoration: n == 6 || n == 9 ? TextDecoration.underline : null,
              decorationColor: color,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
      });

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.width / 2 * 0.96;
    final middle = size.center(Offset.zero);
    canvas.drawOval(
      Rect.fromCenter(
        center: middle.translate(0, radius * 0.86),
        width: radius * (1.5 - lift),
        height: radius * 0.4,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35 - lift * 0.5)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 0.12),
    );
    canvas
      ..save()
      ..translate(middle.dx, middle.dy - lift * size.height);

    final base = highlighted ? KomColors.brass : solid.color;
    final ink = base.computeLuminance() > 0.4 ? KomColors.ink : KomColors.paper;
    final turn = spin * solid.facing(value) as Matrix3;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(0.8, radius * 0.03)
      ..strokeJoin = StrokeJoin.round
      ..color = Color.lerp(base, ink, 0.45)!;
    for (final (i, face) in solid.faces.indexed) {
      final normal = turn.transformed(face.normal);
      // Seiten auf der Rückseite sieht man nicht, und mehr gibt es bei diesen
      // Körpern nicht zu verdecken.
      if (normal.z <= 0.01) continue;
      final shape = Path()
        ..addPolygon([
          for (final c in face.corners) _flat(turn.transformed(c), radius),
        ], true);
      final shine = max(0.0, normal.dot(_light));
      final shade = shine < 0.6
          ? Color.lerp(Colors.black, base, 0.45 + shine * 0.9)!
          : Color.lerp(base, Colors.white, (shine - 0.6) * 0.45)!;
      canvas
        ..drawPath(shape, Paint()..color = shade)
        ..drawPath(shape, edge);
      // Fast von der Seite wäre die Zahl nur noch ein Strich.
      if (normal.z > 0.3) _label(canvas, i + 1, face, turn, radius, ink);
    }
    canvas.restore();
  }

  /// Von vorne gesehen; auf dem Bildschirm geht es nach unten.
  static Offset _flat(Vector3 p, double radius) => Offset(p.x, -p.y) * radius;

  /// Beschriftet die Seite [face], als wäre die Zahl aufgedruckt.
  void _label(
    Canvas canvas,
    int n,
    _Face face,
    Matrix3 turn,
    double radius,
    Color ink,
  ) {
    final up = turn.transformed(face.up);
    final right = turn.transformed(face.up.cross(face.normal));
    final centre = _flat(turn.transformed(face.centre), radius);
    canvas
      ..save()
      ..transform(
        Matrix4(
          right.x,
          -right.y,
          0,
          0, //
          -up.x,
          up.y,
          0,
          0, //
          0,
          0,
          1,
          0, //
          centre.dx,
          centre.dy,
          0,
          1, //
        ).storage,
      );
    if (solid.die == Die.d6) {
      final paint = Paint()..color = ink;
      for (final (x, y) in _pips[n]!) {
        canvas.drawCircle(
          Offset(x * radius * 0.29, y * radius * 0.29),
          radius * 0.1,
          paint,
        );
      }
    } else {
      final text = _number(n, ink, radius * solid.textSize);
      text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DiePainter old) =>
      old.solid != solid ||
      old.value != value ||
      old.lift != lift ||
      old.highlighted != highlighted ||
      old.spin != spin;
}
