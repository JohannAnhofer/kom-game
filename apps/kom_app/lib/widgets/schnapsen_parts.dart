import 'package:material_ui/material_ui.dart';
import 'package:schnapsen_core/schnapsen_core.dart' as core;

import '../theme.dart';
import 'playing_card.dart';
import 'table_corner.dart';
import 'table_scaffold.dart';

/// Rückfrage mit „Nein“ und [label], das Eigentliche steht im Hinweis daneben.
List<Widget> confirmActions(
  String label, {
  required VoidCallback no,
  required VoidCallback yes,
}) => [
  TextButton(
    style: TextButton.styleFrom(foregroundColor: KomColors.paper),
    onPressed: no,
    child: const Text('Nein'),
  ),
  const SizedBox(width: 4),
  FilledButton(onPressed: yes, child: Text(label)),
];

/// Kurze Taste, um 66 Augen zu melden.
class ClaimButton extends StatelessWidget {
  const ClaimButton({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        minimumSize: const Size(48, 40),
      ),
      onPressed: onPressed,
      child: const Text('66', semanticsLabel: '66 melden'),
    ),
  );
}

/// Eine Seite am Tisch: ein Spieler oder alle, deren Stiche zusammen zählen.
typedef TrickSide = ({String name, int tricks, List<core.Card> first});

/// Wie viele Stiche beide Seiten haben. Ein Tipp zeigt den ersten Stich jeder
/// Seite; alle weiteren und die Augen bleiben verdeckt.
class TricksCorner extends StatelessWidget {
  const TricksCorner({super.key, required this.own, required this.other});
  final TrickSide own;
  final TrickSide other;

  @override
  Widget build(BuildContext context) {
    void open() => showModalBottomSheet<void>(
      context: context,
      backgroundColor: KomColors.room,
      // Im Querformat sind zwei Reihen Karten höher als der halbe Bildschirm.
      isScrollControlled: true,
      builder: (context) => _FirstTricks(sides: [own, other]),
    );
    return Semantics(
      button: true,
      label:
          'Stiche: ${own.name} ${own.tricks}, ${other.name} ${other.tricks}. '
          'Ersten Stich ansehen',
      onTap: open,
      excludeSemantics: true,
      child: TableCorner(
        label: 'Stiche',
        onTap: open,
        child: Text(
          '${own.tricks} : ${other.tricks}',
          textScaler: TextScaler.noScaling,
          style: TableCorner.numbers,
        ),
      ),
    );
  }
}

class _FirstTricks extends StatelessWidget {
  const _FirstTricks({required this.sides});
  final List<TrickSide> sides;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const PanelHeading('Erster Stich'),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceEvenly,
              runSpacing: 14,
              children: [
                for (final side in sides)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        side.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (side.first.isEmpty)
                        const Text('kein Stich', style: TextStyle(fontSize: 16))
                      else
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final card in side.first)
                              Padding(
                                padding: const EdgeInsets.all(3),
                                child: PlayingCard(card: card, width: 54),
                              ),
                          ],
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Alle weiteren Stiche liegen verdeckt.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16),
          ),
        ],
      ),
    ),
  );
}
