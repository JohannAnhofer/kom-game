import 'package:card_core/card_core.dart' as core;
import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'card_symbols.dart';
import 'playing_card.dart' show suitName;

/// Kleine Tafel in einer unteren Ecke des Tisches.
class TableCorner extends StatelessWidget {
  const TableCorner({
    super.key,
    required this.label,
    required this.child,
    this.onTap,
  });
  final String label;
  final Widget child;

  /// Öffnet mehr dazu. Ein Auge neben [label] weist darauf hin.
  final VoidCallback? onTap;

  /// Schrift für einen Zwischenstand.
  static const numbers = TextStyle(
    fontFamily: displayFont,
    fontWeight: FontWeight.w800,
    fontSize: 22,
    height: 1.18,
    color: KomColors.ink,
  );

  @override
  Widget build(BuildContext context) => onTap == null
      ? _board()
      : GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: _board(),
        );

  Widget _board() => Container(
    constraints: const BoxConstraints(minWidth: 58),
    padding: const EdgeInsets.fromLTRB(6, 3, 6, 4),
    decoration: BoxDecoration(
      color: KomColors.paper.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                fontSize: 12,
                height: 1.2,
                color: KomColors.ink,
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 4),
              const Icon(Icons.visibility, size: 13, color: KomColors.ink),
            ],
          ],
        ),
        child,
      ],
    ),
  );
}

/// Das Zeichen einer Farbe.
class SuitIcon extends StatelessWidget {
  const SuitIcon(this.suit, {super.key, this.size = 26});
  final core.Suit suit;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _SuitPainter(suit));
}

class _SuitPainter extends CustomPainter {
  _SuitPainter(this.suit);
  final core.Suit suit;

  @override
  void paint(Canvas canvas, Size size) {
    final red = suit == core.Suit.hearts || suit == core.Suit.diamonds;
    canvas.drawPath(
      suitPath(suit, (Offset.zero & size).deflate(2)),
      Paint()..color = red ? KomColors.red : KomColors.ink,
    );
  }

  @override
  bool shouldRepaint(_SuitPainter old) => old.suit != suit;
}

/// Bestimmt [suit] als Trumpf.
class TrumpButton extends StatelessWidget {
  const TrumpButton({super.key, required this.suit, required this.onPressed});
  final core.Suit suit;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 6),
    child: IconButton(
      tooltip: tr(
        '${suitName(suit)} ist Trumpf',
        '${suitName(suit)} are trumps',
      ),
      style: IconButton.styleFrom(
        backgroundColor: KomColors.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        fixedSize: const Size.square(44),
        padding: EdgeInsets.zero,
      ),
      onPressed: onPressed,
      icon: SuitIcon(suit),
    ),
  );
}

/// Zeigt die Trumpffarbe.
class TrumpCorner extends StatelessWidget {
  const TrumpCorner({super.key, required this.trump});

  /// `null`, solange sie noch offen ist.
  final core.Suit? trump;

  @override
  Widget build(BuildContext context) => Semantics(
    label: switch (trump) {
      null => tr('Trumpf ist noch offen', 'Trumps are not decided yet'),
      core.Suit.none => tr('Kein Trumpf', 'No trumps'),
      final suit => tr(
        'Trumpf: ${suitName(suit)}',
        'Trumps: ${suitName(suit)}',
      ),
    },
    excludeSemantics: true,
    child: TableCorner(
      label: tr('Trumpf', 'Trumps'),
      child: switch (trump) {
        null || core.Suit.none => Text(
          trump == null ? '?' : '–',
          textScaler: TextScaler.noScaling,
          style: TableCorner.numbers,
        ),
        final suit => SuitIcon(suit),
      },
    ),
  );
}
