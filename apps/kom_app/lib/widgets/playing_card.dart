import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;

/// Eine einfache Spielkarte für die Test-Oberfläche.
class PlayingCard extends StatelessWidget {
  const PlayingCard({
    super.key,
    required this.card,
    this.selected = false,
    this.onTap,
    this.width = 44,
  });

  final core.Card card;
  final bool selected;
  final VoidCallback? onTap;
  final double width;

  Color get _ink {
    if (card.isJoker) return const Color(0xFF6A1B9A);
    return switch (card.suit) {
      core.Suit.hearts || core.Suit.diamonds => const Color(0xFFC62828),
      _ => const Color(0xFF212121),
    };
  }

  @override
  Widget build(BuildContext context) {
    final height = width * 1.45;
    return Semantics(
      button: onTap != null,
      selected: selected,
      label: card.toString(),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: width,
          height: height,
          margin: EdgeInsets.only(
            bottom: selected ? 12 : 0,
            top: selected ? 0 : 12,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: selected ? Colors.amber.shade700 : Colors.black26,
              width: selected ? 2.5 : 1,
            ),
          ),
          alignment: Alignment.center,
          child: card.isJoker
              ? Text(
                  '★',
                  style: TextStyle(color: _ink, fontSize: width * 0.5),
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      card.rank.label,
                      style: TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.bold,
                        fontSize: width * 0.36,
                      ),
                    ),
                    Text(
                      card.suit.symbol,
                      style: TextStyle(color: _ink, fontSize: width * 0.34),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
