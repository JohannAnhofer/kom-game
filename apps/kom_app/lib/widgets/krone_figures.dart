import 'package:card_core/card_core.dart' show tr;
import 'package:krone_core/krone_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'playing_card.dart';
import 'table_scaffold.dart';

/// Schrift mit eigenen Zeichen, gebaut in `art/kronenkampf`.
const _signs = 'KroneZeichen';

/// Bild der Figur.
String kronePicture(core.KroneAbility ability) =>
    'assets/figures/${ability.name}.webp';

/// Zeichen der Fähigkeit auf Karte und Tafeln.
IconData kroneIcon(core.KroneAbility ability) => switch (ability) {
  core.KroneAbility.goblin => const IconData(0xE90C, fontFamily: _signs),
  core.KroneAbility.juggler => const IconData(0xE90D, fontFamily: _signs),
  core.KroneAbility.huntress => const IconData(0xE90E, fontFamily: _signs),
  core.KroneAbility.guard => const IconData(0xE90F, fontFamily: _signs),
  core.KroneAbility.thief => const IconData(0xE910, fontFamily: _signs),
  core.KroneAbility.judge => const IconData(0xE911, fontFamily: _signs),
  core.KroneAbility.collector => const IconData(0xE912, fontFamily: _signs),
  core.KroneAbility.revenant => const IconData(0xE913, fontFamily: _signs),
  core.KroneAbility.giant => const IconData(0xE914, fontFamily: _signs),
  core.KroneAbility.shifter => const IconData(0xE915, fontFamily: _signs),
  core.KroneAbility.jailer => const IconData(0xE916, fontFamily: _signs),
  core.KroneAbility.dragon => const IconData(0xE917, fontFamily: _signs),
  core.KroneAbility.sailor => const IconData(0xE918, fontFamily: _signs),
  core.KroneAbility.smuggler => const IconData(0xE919, fontFamily: _signs),
  core.KroneAbility.fishmonger => const IconData(0xE91B, fontFamily: _signs),
  core.KroneAbility.figurehead => const IconData(0xE91D, fontFamily: _signs),
  core.KroneAbility.pilot => const IconData(0xE91F, fontFamily: _signs),
  core.KroneAbility.breakwater => const IconData(0xE91A, fontFamily: _signs),
  core.KroneAbility.loadmaster => const IconData(0xE91C, fontFamily: _signs),
  core.KroneAbility.messageBottle => const IconData(0xE91E, fontFamily: _signs),
  core.KroneAbility.klabauter => const IconData(0xE920, fontFamily: _signs),
  core.KroneAbility.kraken => const IconData(0xE921, fontFamily: _signs),
  core.KroneAbility.maelstrom => const IconData(0xE922, fontFamily: _signs),
  core.KroneAbility.siren => const IconData(0xE923, fontFamily: _signs),
  core.KroneAbility.skeleton => const IconData(0xE900, fontFamily: _signs),
  core.KroneAbility.apprentice => const IconData(0xE901, fontFamily: _signs),
  core.KroneAbility.darkMage => const IconData(0xE902, fontFamily: _signs),
  core.KroneAbility.vampire => const IconData(0xE903, fontFamily: _signs),
  core.KroneAbility.curseWeaver => const IconData(0xE904, fontFamily: _signs),
  core.KroneAbility.warlock => const IconData(0xE905, fontFamily: _signs),
  core.KroneAbility.poltergeist => const IconData(0xE906, fontFamily: _signs),
  core.KroneAbility.doppelganger => const IconData(0xE907, fontFamily: _signs),
  core.KroneAbility.necromancer => const IconData(0xE908, fontFamily: _signs),
  core.KroneAbility.willOWisp => const IconData(0xE909, fontFamily: _signs),
  core.KroneAbility.ward => const IconData(0xE90A, fontFamily: _signs),
  core.KroneAbility.reaper => const IconData(0xE90B, fontFamily: _signs),
  core.KroneAbility.rogue => const IconData(0xE924, fontFamily: _signs),
  core.KroneAbility.spy => const IconData(0xE925, fontFamily: _signs),
  core.KroneAbility.gangBoss => const IconData(0xE927, fontFamily: _signs),
  core.KroneAbility.gambler => const IconData(0xE929, fontFamily: _signs),
  core.KroneAbility.trapper => const IconData(0xE92B, fontFamily: _signs),
  core.KroneAbility.shellGamer => const IconData(0xE926, fontFamily: _signs),
  core.KroneAbility.impostor => const IconData(0xE928, fontFamily: _signs),
  core.KroneAbility.coiner => const IconData(0xE92A, fontFamily: _signs),
  core.KroneAbility.fence => const IconData(0xE92C, fontFamily: _signs),
  core.KroneAbility.traitor => const IconData(0xE92D, fontFamily: _signs),
  core.KroneAbility.graveRobber => const IconData(0xE92E, fontFamily: _signs),
  core.KroneAbility.stringPuller => const IconData(0xE92F, fontFamily: _signs),
  core.KroneAbility.wingedShoes => const IconData(0xE930, fontFamily: _signs),
  core.KroneAbility.magicMirror => const IconData(0xE931, fontFamily: _signs),
  core.KroneAbility.strengthBelt => const IconData(0xE932, fontFamily: _signs),
  core.KroneAbility.snakeDagger => const IconData(0xE933, fontFamily: _signs),
  core.KroneAbility.cornucopia => const IconData(0xE934, fontFamily: _signs),
  core.KroneAbility.worldKey => const IconData(0xE936, fontFamily: _signs),
  core.KroneAbility.cursedRing => const IconData(0xE938, fontFamily: _signs),
  core.KroneAbility.shackle => const IconData(0xE93A, fontFamily: _signs),
  core.KroneAbility.goldenScepter => const IconData(0xE935, fontFamily: _signs),
  core.KroneAbility.lodestone => const IconData(0xE937, fontFamily: _signs),
  core.KroneAbility.runeShield => const IconData(0xE939, fontFamily: _signs),
  core.KroneAbility.banSeal => const IconData(0xE93B, fontFamily: _signs),
  core.KroneAbility.warBanner => const IconData(0xE93C, fontFamily: _signs),
  core.KroneAbility.berserkerAxe => const IconData(0xE93D, fontFamily: _signs),
  core.KroneAbility.twinBlade => const IconData(0xE93E, fontFamily: _signs),
  core.KroneAbility.tiltyard => const IconData(0xE93F, fontFamily: _signs),
  core.KroneAbility.fairyGrove => const IconData(0xE940, fontFamily: _signs),
  core.KroneAbility.cityWall => const IconData(0xE941, fontFamily: _signs),
  core.KroneAbility.barracks => const IconData(0xE942, fontFamily: _signs),
  core.KroneAbility.courier => const IconData(0xE943, fontFamily: _signs),
  core.KroneAbility.cook => const IconData(0xE944, fontFamily: _signs),
  core.KroneAbility.treasury => const IconData(0xE945, fontFamily: _signs),
  core.KroneAbility.monastery => const IconData(0xE946, fontFamily: _signs),
  core.KroneAbility.postStation => const IconData(0xE947, fontFamily: _signs),
  core.KroneAbility.tavern => const IconData(0xE948, fontFamily: _signs),
  core.KroneAbility.schemer => const IconData(0xE949, fontFamily: _signs),
  core.KroneAbility.scholar => const IconData(0xE94A, fontFamily: _signs),
  core.KroneAbility.dungeon => const IconData(0xE94B, fontFamily: _signs),
  core.KroneAbility.masterBuilder => const IconData(0xE94C, fontFamily: _signs),
  core.KroneAbility.basilisk => const IconData(0xE94D, fontFamily: _signs),
  core.KroneAbility.lookout => const IconData(0xE94E, fontFamily: _signs),
  core.KroneAbility.boatswain => const IconData(0xE94F, fontFamily: _signs),
  core.KroneAbility.gunner => const IconData(0xE950, fontFamily: _signs),
  core.KroneAbility.anchorWatch => const IconData(0xE951, fontFamily: _signs),
  core.KroneAbility.shipRat => const IconData(0xE952, fontFamily: _signs),
  core.KroneAbility.dinghy => const IconData(0xE953, fontFamily: _signs),
  core.KroneAbility.navigator => const IconData(0xE954, fontFamily: _signs),
  core.KroneAbility.captain => const IconData(0xE955, fontFamily: _signs),
  core.KroneAbility.letterOfMarque => const IconData(
    0xE956,
    fontFamily: _signs,
  ),
  core.KroneAbility.mutineer => const IconData(0xE957, fontFamily: _signs),
  core.KroneAbility.seaDog => const IconData(0xE958, fontFamily: _signs),
  core.KroneAbility.ricochet => const IconData(0xE959, fontFamily: _signs),
  core.KroneAbility.giantPirate => const IconData(0xE95A, fontFamily: _signs),
  core.KroneAbility.pirateTreasure => const IconData(
    0xE95B,
    fontFamily: _signs,
  ),
  core.KroneAbility.blackSpot => const IconData(0xE95C, fontFamily: _signs),
  core.KroneAbility.goldVein => const IconData(0xE95D, fontFamily: _signs),
  core.KroneAbility.caveIn => const IconData(0xE95E, fontFamily: _signs),
  core.KroneAbility.mineLift => const IconData(0xE95F, fontFamily: _signs),
  core.KroneAbility.mineRescue => const IconData(0xE960, fontFamily: _signs),
  core.KroneAbility.ladderShaft => const IconData(0xE961, fontFamily: _signs),
  core.KroneAbility.stubborn => const IconData(0xE962, fontFamily: _signs),
  core.KroneAbility.hotSpring => const IconData(0xE963, fontFamily: _signs),
  core.KroneAbility.echo => const IconData(0xE964, fontFamily: _signs),
  core.KroneAbility.goldDwarf => const IconData(0xE965, fontFamily: _signs),
  core.KroneAbility.leadDwarf => const IconData(0xE966, fontFamily: _signs),
  core.KroneAbility.silverDwarf => const IconData(0xE967, fontFamily: _signs),
  core.KroneAbility.ironDwarf => const IconData(0xE968, fontFamily: _signs),
  core.KroneAbility.pitLord => const IconData(0xE969, fontFamily: _signs),
  core.KroneAbility.rockfall => const IconData(0xE96A, fontFamily: _signs),
  core.KroneAbility.aftershock => const IconData(0xE96B, fontFamily: _signs),
  core.KroneAbility.masked => const IconData(0xE96C, fontFamily: _signs),
  core.KroneAbility.blackCat => const IconData(0xE96D, fontFamily: _signs),
  core.KroneAbility.sphinx => const IconData(0xE96E, fontFamily: _signs),
  core.KroneAbility.midnight => const IconData(0xE96F, fontFamily: _signs),
  core.KroneAbility.secretPassage => const IconData(0xE970, fontFamily: _signs),
  core.KroneAbility.mindReader => const IconData(0xE971, fontFamily: _signs),
  core.KroneAbility.secretSociety => const IconData(0xE972, fontFamily: _signs),
  core.KroneAbility.abyss => const IconData(0xE973, fontFamily: _signs),
  core.KroneAbility.privyCouncil => const IconData(0xE974, fontFamily: _signs),
  core.KroneAbility.phantom => const IconData(0xE975, fontFamily: _signs),
  core.KroneAbility.seventhSense => const IconData(0xE976, fontFamily: _signs),
  core.KroneAbility.nameless => const IconData(0xE977, fontFamily: _signs),
  core.KroneAbility.bannerman => const IconData(0xE978, fontFamily: _signs),
  core.KroneAbility.tallier => const IconData(0xE979, fontFamily: _signs),
  core.KroneAbility.conqueror => const IconData(0xE97A, fontFamily: _signs),
  core.KroneAbility.rebel => const IconData(0xE97B, fontFamily: _signs),
  core.KroneAbility.tyrant => const IconData(0xE97C, fontFamily: _signs),
  core.KroneAbility.seer => const IconData(0xE97D, fontFamily: _signs),
  core.KroneAbility.duelist => const IconData(0xE97E, fontFamily: _signs),
  core.KroneAbility.moonTemple => const IconData(0xE97F, fontFamily: _signs),
  core.KroneAbility.sunTemple => const IconData(0xE980, fontFamily: _signs),
  core.KroneAbility.archmage => const IconData(0xE981, fontFamily: _signs),
  core.KroneAbility.minotaur => const IconData(0xE982, fontFamily: _signs),
  core.KroneAbility.hydra => const IconData(0xE983, fontFamily: _signs),
};

/// Name von [card], bei Karten mit Fähigkeit der ihrer Figur vor jedem Tausch.
String kroneCardName(core.Card card) =>
    core.kroneAbilityOf(card)?.label ?? cardName(card);

/// Zeigt [card] groß mit der [ability], die sie jetzt hat. Beim Gelehrten
/// gehört dazu, was er schon [learned] hat.
void showKroneCard(
  BuildContext context,
  core.Card card,
  core.KroneAbility ability, {
  required bool spent,
  bool idle = false,
  List<core.KroneAbility> learned = const [],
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
              // Das Bild soll man hier auch in Ruhe ansehen können.
              width: 200,
              figure: CardFigure(
                name: ability.label,
                icon: kroneIcon(ability),
                picture: kronePicture(ability),
                spent: spent || idle,
              ),
            ),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Text(
                [
                  if (learned.isEmpty)
                    ability.text
                  else ...[
                    tr(
                      'Er kann jetzt zwei Fähigkeiten zugleich.',
                      'He can now do two abilities at once.',
                    ),
                    for (final a in learned) '${a.label}: ${a.text}',
                  ],
                  if (core.kroneAbilityOf(card) == core.KroneAbility.nameless)
                    tr(
                      'Das ist der Namenlose. Was er kann, hast du gezogen.',
                      'This is the nameless one. What he can do is what you drew.',
                    )
                  else if (ability != core.kroneAbilityOf(card))
                    tr(
                      'Sie hat ihre Fähigkeit beim Hütchenspieler getauscht.',
                      'It swapped its ability through the shell gamer.',
                    ),
                  if (spent)
                    tr(
                      'In dieser Runde ist die Fähigkeit verbraucht.',
                      'The ability is used up in this round.',
                    ),
                  if (idle)
                    tr(
                      'Im Moment kannst du die Fähigkeit nicht nutzen.',
                      'You cannot use the ability at the moment.',
                    ),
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
