import 'package:material_ui/material_ui.dart';
import 'package:tarock_core/tarock_core.dart' as core;

import '../theme.dart';
import 'playing_card.dart';
import 'table_scaffold.dart';

/// Zeigt eine Tarockkarte groß, damit man ihr Bild in Ruhe ansehen kann.
void showTarockCard(BuildContext context, core.TarockCard card) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: KomColors.room,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Der Bogen soll so breit sein wie sonst auch.
            const SizedBox(width: double.infinity),
            PanelHeading(cardName(card)),
            const SizedBox(height: 14),
            PlayingCard(card: card, width: 260),
          ],
        ),
      ),
    ),
  );
}
