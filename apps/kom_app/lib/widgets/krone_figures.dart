import 'package:krone_core/krone_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'playing_card.dart';
import 'table_scaffold.dart';

/// Zeichen der Fähigkeit auf Karte und Tafeln.
IconData kroneIcon(core.KroneAbility ability) => switch (ability) {
  core.KroneAbility.goblin => Icons.exposure_plus_1,
  core.KroneAbility.juggler => Icons.theater_comedy,
  core.KroneAbility.huntress => Icons.redo,
  core.KroneAbility.guard => Icons.shield,
  core.KroneAbility.thief => Icons.back_hand,
  core.KroneAbility.judge => Icons.gavel,
  core.KroneAbility.collector => Icons.paid,
  core.KroneAbility.revenant => Icons.restore,
  core.KroneAbility.giant => Icons.landscape,
  core.KroneAbility.shifter => Icons.change_circle,
  core.KroneAbility.jailer => Icons.lock,
  core.KroneAbility.dragon => Icons.local_fire_department,
  core.KroneAbility.frostwolf => Icons.pets,
  core.KroneAbility.forger => Icons.edit_document,
  core.KroneAbility.merchant => Icons.swap_horiz,
  core.KroneAbility.shieldmaiden => Icons.security,
  core.KroneAbility.herald => Icons.campaign,
  core.KroneAbility.breaker => Icons.link_off,
  core.KroneAbility.gravedigger => Icons.delete_sweep,
  core.KroneAbility.patron => Icons.card_giftcard,
  core.KroneAbility.plague => Icons.coronavirus,
  core.KroneAbility.robber => Icons.savings,
  core.KroneAbility.whirlwind => Icons.cyclone,
  core.KroneAbility.puppeteer => Icons.control_camera,
  core.KroneAbility.imp => Icons.terrain,
  core.KroneAbility.sleeper => Icons.bedtime,
  core.KroneAbility.alchemist => Icons.science,
  core.KroneAbility.hermit => Icons.cabin,
  core.KroneAbility.poisoner => Icons.trending_down,
  core.KroneAbility.smith => Icons.hardware,
  core.KroneAbility.frostKing => Icons.ac_unit,
  core.KroneAbility.mimic => Icons.face_retouching_natural,
  core.KroneAbility.knight => Icons.fort,
  core.KroneAbility.mermaid => Icons.water,
  core.KroneAbility.ember => Icons.whatshot,
  core.KroneAbility.glutton => Icons.restaurant,
};

/// Name von [card], bei Karten mit Fähigkeit der ihrer Figur.
String kroneCardName(core.Card card) =>
    core.kroneAbilityOf(card)?.label ?? cardName(card);

/// Zeigt [card] groß mit ihrer Fähigkeit.
void showKroneCard(
  BuildContext context,
  core.Card card, {
  required bool spent,
}) {
  final ability = core.kroneAbilityOf(card)!;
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
            PanelHeading(ability.label),
            Text(
              '${cardName(card)} · ${ability.kindLabel}',
              style: const TextStyle(fontSize: 16, color: KomColors.brass),
            ),
            const SizedBox(height: 14),
            PlayingCard(
              card: card,
              width: 120,
              figure: CardFigure(
                name: ability.label,
                icon: kroneIcon(ability),
                spent: spent,
              ),
            ),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Text(
                [
                  ability.text,
                  if (spent) 'In dieser Runde ist die Fähigkeit verbraucht.',
                ].join('\n\n'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17, height: 1.4),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
