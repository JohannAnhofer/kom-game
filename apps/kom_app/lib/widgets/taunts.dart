import 'dart:math';

import 'package:card_core/card_core.dart' show Taunt, tauntMenu, tr;
import 'package:material_ui/material_ui.dart';

import '../card_table_controller.dart';
import '../theme.dart';
import 'motion.dart';
import 'seat_view.dart';
import 'table_scaffold.dart';
import 'table_view.dart';

/// Öffnet die Auswahl der Sprüche. Solange der eigene Spruch noch zu sehen
/// ist, ist Pause.
class TauntButton extends StatelessWidget {
  const TauntButton({super.key, required this.game});
  final CardTableController game;

  Future<void> _choose(BuildContext context) async {
    final taunt = await showModalBottomSheet<Taunt>(
      context: context,
      backgroundColor: KomColors.room,
      isScrollControlled: true,
      builder: (_) => const _TauntSheet(),
    );
    if (taunt == null || !context.mounted) return;
    tickHaptic(context);
    game.taunt(taunt);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: game.taunts,
    builder: (context, _) => IconButton(
      tooltip: tr('Spruch bringen', 'Say something'),
      onPressed: game.taunts.of(game.human) == null
          ? () => _choose(context)
          : null,
      icon: const Icon(Icons.chat_bubble_outline),
    ),
  );
}

class _TauntSheet extends StatelessWidget {
  const _TauntSheet();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final MapEntry(key: mood, value: taunts)
                in tauntMenu.entries) ...[
              Semantics(
                header: true,
                child: Text(
                  mood,
                  style: const TextStyle(
                    fontFamily: displayFont,
                    fontWeight: FontWeight.w600,
                    fontSize: 20,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in taunts)
                      ActionChip(
                        label: Text(t.text),
                        labelStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: KomColors.ink,
                        ),
                        backgroundColor: KomColors.paper,
                        side: BorderSide.none,
                        // Abstand kommt vom Wrap, auf allen Geräten gleich.
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: const StadiumBorder(),
                        onPressed: () => Navigator.of(context).pop(t),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Die Sprechblasen aller Spieler. Liegt genau über der [TableView] und fängt
/// keine Berührungen ab.
class TauntLayer extends StatelessWidget {
  const TauntLayer({super.key, required this.game});
  final CardTableController game;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final seats = TableView.placesFor(game, size);
        return ListenableBuilder(
          listenable: game.taunts,
          builder: (context, _) => Stack(
            clipBehavior: Clip.none,
            children: [
              if (!game.watching) _ownBubble(context, size),
              for (final MapEntry(key: player, value: seat) in seats.entries)
                if (player != game.human)
                  _seatBubble(context, player, seat, size),
            ],
          ),
        );
      },
    ),
  );

  /// Zwischen den Anzeigen in den unteren Ecken des Tisches.
  Widget _ownBubble(BuildContext context, Size size) => Positioned(
    left: 0,
    right: 0,
    bottom: 4,
    child: Center(
      child: _bubble(
        context,
        game.human,
        _Tail.centre,
        (size.width - 200).clamp(130, 260),
      ),
    ),
  );

  /// Plätze am Seitenrand sprechen nach oben, Plätze am oberen Rand zur Seite.
  /// So bleiben die Karten in der Mitte möglichst frei.
  Widget _seatBubble(BuildContext context, int player, Offset seat, Size size) {
    const discRadius = 23.0;
    final maxWidth = (size.width * 0.37).clamp(130.0, 190.0);
    final atSide = min(seat.dx, size.width - seat.dx) < SeatView.width;
    // Rechts neben der Spielmarke steht die Kartenzahl, darum oben lieber
    // nach links.
    final toRight = atSide
        ? seat.dx < size.width / 2
        : seat.dx - discRadius < maxWidth;
    final seatTop = seat.dy - SeatView.height / 2;
    if (atSide && seatTop > _Bubble.maxHeight) {
      return Positioned(
        left: toRight ? 2 : null,
        right: toRight ? null : 2,
        bottom: size.height - seatTop + 2,
        child: _bubble(
          context,
          player,
          toRight ? _Tail.belowLeft : _Tail.belowRight,
          maxWidth,
        ),
      );
    }
    final edge = seat.dx + (toRight ? discRadius : -discRadius);
    final room = toRight ? size.width - edge : edge;
    return Positioned(
      left: toRight ? edge : null,
      right: toRight ? null : size.width - edge,
      top: seatTop + discRadius - _Bubble.besideHeight / 2,
      height: _Bubble.besideHeight,
      child: Center(
        child: _bubble(
          context,
          player,
          toRight ? _Tail.left : _Tail.right,
          min(maxWidth, room),
        ),
      ),
    );
  }

  Widget _bubble(
    BuildContext context,
    int player,
    _Tail tail,
    double maxWidth,
  ) {
    final shown = game.taunts.of(player);
    return AnimatedSwitcher(
      duration: motion(context, 180),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animation) => ScaleTransition(
        scale: animation,
        alignment: tail.origin,
        child: child,
      ),
      child: shown == null
          ? const SizedBox.shrink()
          : _Bubble(
              key: ObjectKey(shown),
              speaker: game.nameOf(player),
              text: shown.taunt.text,
              tail: tail,
              maxWidth: maxWidth,
            ),
    );
  }
}

/// Wo die Spitze der Sprechblase sitzt.
enum _Tail {
  belowLeft(Alignment.bottomLeft),
  belowRight(Alignment.bottomRight),
  centre(Alignment.bottomCenter),
  left(Alignment.centerLeft),
  right(Alignment.centerRight);

  const _Tail(this.origin);

  /// Von hier aus wächst die Blase.
  final Alignment origin;

  bool get below => this != left && this != right;
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    super.key,
    required this.speaker,
    required this.text,
    required this.tail,
    required this.maxWidth,
  });

  /// Reicht für drei Zeilen, mit und ohne Spitze darunter.
  static const maxHeight = 73.0;
  static const besideHeight = 66.0;
  static const tailLength = 8.0;

  final String speaker;
  final String text;
  final _Tail tail;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: '$speaker: $text',
    excludeSemantics: true,
    child: CustomPaint(
      painter: _BubblePainter(tail),
      child: Container(
        constraints: BoxConstraints(
          minWidth: min(84, maxWidth),
          maxWidth: maxWidth,
        ),
        padding: EdgeInsets.fromLTRB(
          tail == _Tail.left ? 11 + tailLength : 11,
          6,
          tail == _Tail.right ? 11 + tailLength : 11,
          tail.below ? 7 + tailLength : 7,
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          textScaler: TextScaler.noScaling,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 15,
            height: 1.15,
            fontWeight: FontWeight.w700,
            color: KomColors.ink,
          ),
        ),
      ),
    ),
  );
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.tail);
  final _Tail tail;

  @override
  void paint(Canvas canvas, Size size) {
    const length = _Bubble.tailLength;
    final box = Rect.fromLTRB(
      tail == _Tail.left ? length : 0,
      0,
      size.width - (tail == _Tail.right ? length : 0),
      size.height - (tail.below ? length : 0),
    );
    // Über der Spielmarke: Plätze am Rand sind 42 von der Tischkante entfernt.
    final x = switch (tail) {
      _Tail.belowLeft => 42.0,
      _Tail.belowRight => size.width - 42,
      _ => size.width / 2,
    };
    final y = size.height / 2;
    final corners = switch (tail) {
      _Tail.left => [
        Offset(0, y),
        Offset(length, y - 7),
        Offset(length, y + 7),
      ],
      _Tail.right => [
        Offset(size.width, y),
        Offset(box.right, y - 7),
        Offset(box.right, y + 7),
      ],
      _ => [
        Offset(x, size.height),
        Offset(x - 7, box.bottom),
        Offset(x + 7, box.bottom),
      ],
    };
    final path = Path.combine(
      PathOperation.union,
      Path()..addRRect(RRect.fromRectAndRadius(box, const Radius.circular(14))),
      Path()..addPolygon(corners, true),
    );
    canvas
      ..drawPath(path, Paint()..color = KomColors.paper)
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = KomColors.ink,
      );
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.tail != tail;
}
