import 'package:material_ui/material_ui.dart';
import 'package:schnapsen_core/schnapsen_core.dart' as core;

import '../theme.dart';
import 'playing_card.dart';
import 'table_corner.dart';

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

/// Wie viele Stiche beide Seiten haben. Ein Tipp zeigt alle eigenen und den
/// ersten der Gegenseite; deren weitere und die Augen bleiben verdeckt.
class TricksCorner extends StatelessWidget {
  const TricksCorner({
    super.key,
    required this.own,
    required this.other,
    required this.ownTitle,
    required this.otherTitle,
  });

  /// Die Karten jedes Stichs.
  final List<List<core.Card>> own;
  final List<List<core.Card>> other;

  final String ownTitle;
  final String otherTitle;

  @override
  Widget build(BuildContext context) {
    void open() => showModalBottomSheet<void>(
      context: context,
      backgroundColor: KomColors.room,
      // Viele Stiche sind höher als der halbe Bildschirm.
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _TricksSheet(
        // Der Tisch kann weiterspielen, während die Stiche offen sind.
        own: List.of(own),
        first: other.firstOrNull,
        ownTitle: ownTitle,
        otherTitle: otherTitle,
      ),
    );
    return Semantics(
      button: true,
      label:
          'Stiche: eigene ${own.length}, Gegenseite ${other.length}. '
          'Stiche ansehen',
      onTap: open,
      excludeSemantics: true,
      child: TableCorner(
        label: 'Stiche',
        onTap: open,
        child: Text(
          '${own.length} : ${other.length}',
          textScaler: TextScaler.noScaling,
          style: TableCorner.numbers,
        ),
      ),
    );
  }
}

class _TricksSheet extends StatelessWidget {
  const _TricksSheet({
    required this.own,
    required this.first,
    required this.ownTitle,
    required this.otherTitle,
  });

  final List<List<core.Card>> own;
  final List<core.Card>? first;
  final String ownTitle;
  final String otherTitle;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _title(ownTitle),
            _tricks(own),
            const SizedBox(height: 18),
            _title(otherTitle),
            _tricks([?first]),
            const SizedBox(height: 14),
            const Text(
              'Weitere Stiche der Gegenseite liegen verdeckt.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
          ],
        ),
      ),
    ),
  );

  static Widget _title(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
    ),
  );

  static Widget _tricks(List<List<core.Card>> tricks) => tricks.isEmpty
      ? const Text('kein Stich', style: TextStyle(fontSize: 16))
      : Wrap(
          alignment: WrapAlignment.center,
          spacing: 14,
          runSpacing: 10,
          children: [for (final cards in tricks) OverlappingCards(cards)],
        );
}

/// Kleine Karten nebeneinander, halb übereinander.
class OverlappingCards extends StatelessWidget {
  const OverlappingCards(this.cards, {super.key});
  final List<core.Card> cards;

  static const _width = 50.0;
  static const _step = _width * 0.56;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _width + _step * (cards.length - 1),
    height: _width * cardAspect,
    child: Stack(
      children: [
        for (final (i, card) in cards.indexed)
          Positioned(
            left: i * _step,
            child: PlayingCard(card: card, width: _width),
          ),
      ],
    ),
  );
}
