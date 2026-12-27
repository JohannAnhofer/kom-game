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
  core.KroneAbility.sailor => Icons.sailing,
  core.KroneAbility.smuggler => Icons.luggage,
  core.KroneAbility.fishmonger => Icons.set_meal,
  core.KroneAbility.figurehead => Icons.security,
  core.KroneAbility.pilot => Icons.explore,
  core.KroneAbility.breakwater => Icons.tsunami,
  core.KroneAbility.loadmaster => Icons.anchor,
  core.KroneAbility.messageBottle => Icons.mail,
  core.KroneAbility.klabauter => Icons.mood_bad,
  core.KroneAbility.kraken => Icons.hub,
  core.KroneAbility.maelstrom => Icons.cyclone,
  core.KroneAbility.siren => Icons.music_note,
  core.KroneAbility.skeleton => Icons.accessibility_new,
  core.KroneAbility.apprentice => Icons.auto_fix_off,
  core.KroneAbility.darkMage => Icons.auto_awesome,
  core.KroneAbility.vampire => Icons.nights_stay,
  core.KroneAbility.curseWeaver => Icons.trending_down,
  core.KroneAbility.warlock => Icons.auto_fix_high,
  core.KroneAbility.poltergeist => Icons.blur_on,
  core.KroneAbility.doppelganger => Icons.people_alt,
  core.KroneAbility.necromancer => Icons.church,
  core.KroneAbility.willOWisp => Icons.flare,
  core.KroneAbility.ward => Icons.track_changes,
  core.KroneAbility.reaper => Icons.hourglass_bottom,
  core.KroneAbility.rogue => Icons.directions_run,
  core.KroneAbility.spy => Icons.visibility,
  core.KroneAbility.gangBoss => Icons.groups,
  core.KroneAbility.gambler => Icons.casino,
  core.KroneAbility.trapper => Icons.crisis_alert,
  core.KroneAbility.shellGamer => Icons.swap_horiz,
  core.KroneAbility.impostor => Icons.badge,
  core.KroneAbility.coiner => Icons.money_off,
  core.KroneAbility.fence => Icons.storefront,
  core.KroneAbility.traitor => Icons.heart_broken,
  core.KroneAbility.graveRobber => Icons.hardware,
  core.KroneAbility.stringPuller => Icons.pinch,
  core.KroneAbility.wingedShoes => Icons.ice_skating,
  core.KroneAbility.magicMirror => Icons.flip,
  core.KroneAbility.strengthBelt => Icons.fitness_center,
  core.KroneAbility.snakeDagger => Icons.colorize,
  core.KroneAbility.cornucopia => Icons.redeem,
  core.KroneAbility.worldKey => Icons.key,
  core.KroneAbility.cursedRing => Icons.trip_origin,
  core.KroneAbility.shackle => Icons.link,
  core.KroneAbility.goldenScepter => Icons.arrow_circle_up,
  core.KroneAbility.lodestone => Icons.close_fullscreen,
  core.KroneAbility.runeShield => Icons.gpp_good,
  core.KroneAbility.banSeal => Icons.block,
  core.KroneAbility.warBanner => Icons.flag,
  core.KroneAbility.berserkerAxe => Icons.bolt,
  core.KroneAbility.twinBlade => Icons.content_cut,
};

/// Name von [card], bei Karten mit Fähigkeit der ihrer Figur vor jedem Tausch.
String kroneCardName(core.Card card) =>
    core.kroneAbilityOf(card)?.label ?? cardName(card);

/// Zeigt [card] groß mit der [ability], die sie jetzt hat.
void showKroneCard(
  BuildContext context,
  core.Card card,
  core.KroneAbility ability, {
  required bool spent,
  bool idle = false,
}) {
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
                spent: spent || idle,
              ),
            ),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Text(
                [
                  ability.text,
                  if (ability != core.kroneAbilityOf(card))
                    'Sie hat ihre Fähigkeit beim Hütchenspieler getauscht.',
                  if (spent) 'In dieser Runde ist die Fähigkeit verbraucht.',
                  if (idle) 'Im Moment kannst du die Fähigkeit nicht nutzen.',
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
