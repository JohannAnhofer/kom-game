import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';
import 'package:schnapsen_core/schnapsen_core.dart' as core;

import '../theme.dart';
import 'playing_card.dart';
import 'table_corner.dart';

/// Rückfrage, ob 66 gemeldet wird. Mit einem gewählten Paar für [meld] Augen
/// geht es auch ohne Melden weiter.
List<Widget> claimActions(
  int meld, {
  required VoidCallback cancel,
  required VoidCallback onlyMeld,
  required VoidCallback claim,
}) => confirmActions(
  tr('66 melden', 'Claim 66'),
  noLabel: meld > 0 ? tr('Nur $meld', 'Only $meld') : tr('Nein', 'No'),
  no: meld > 0 ? onlyMeld : cancel,
  yes: claim,
);

/// Rückfrage mit [noLabel] und [label], das Eigentliche steht im Hinweis
/// daneben.
List<Widget> confirmActions(
  String label, {
  String? noLabel,
  required VoidCallback no,
  required VoidCallback yes,
}) => [
  TextButton(
    style: TextButton.styleFrom(foregroundColor: KomColors.paper),
    onPressed: no,
    child: Text(noLabel ?? tr('Nein', 'No')),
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
      child: Text('66', semanticsLabel: tr('66 melden', 'Claim 66')),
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
    this.closed = false,
  });

  /// Die Karten jedes Stichs.
  final List<List<core.Card>> own;
  final List<List<core.Card>> other;

  final String ownTitle;
  final String otherTitle;

  /// Zuschauer sehen nur, wie viele es sind.
  final bool closed;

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
      button: !closed,
      label: closed
          ? tr(
              'Stiche: ${own.length} zu ${other.length}',
              'Tricks: ${own.length} to ${other.length}',
            )
          : tr(
              'Stiche: eigene ${own.length}, Gegenseite ${other.length}. '
                  'Stiche ansehen',
              'Tricks: own ${own.length}, other side ${other.length}. View tricks',
            ),
      onTap: closed ? null : open,
      excludeSemantics: true,
      child: TableCorner(
        label: tr('Stiche', 'Tricks'),
        onTap: closed ? null : open,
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
            Text(
              tr(
                'Weitere Stiche der Gegenseite liegen verdeckt.',
                'Further tricks of the other side are face down.',
              ),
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
      ? Text(tr('kein Stich', 'no trick'), style: TextStyle(fontSize: 16))
      : Wrap(
          alignment: WrapAlignment.center,
          spacing: 14,
          runSpacing: 10,
          children: [for (final cards in tricks) OverlappingCards(cards)],
        );
}
