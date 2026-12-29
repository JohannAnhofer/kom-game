import 'package:krone_core/krone_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../krone_controller.dart';
import '../theme.dart';
import 'krone_figures.dart';
import 'playing_card.dart';
import 'table_scaffold.dart';

/// Worum es geht, als Überschrift.
String kroneHeading(core.KroneQuestion question) =>
    question.isSecret && question.ability!.isStatue
    ? 'Zwergenstatue'
    : question.ability?.label ??
          (question.isGift ? 'Dein Tribut' : 'Zwischenrunde');

/// Die Frage in einer Zeile.
String kroneAsk(
  core.KroneQuestion question,
  String Function(int player) nameOf,
) => switch (question.ability) {
  _ when question.isGift => [
    question.count == 1 ? 'Welche Karte' : 'Welche ${question.count} Karten',
    switch (question.ability) {
      core.KroneAbility.abyss || core.KroneAbility.moonTemple => 'legst du ab?',
      core.KroneAbility.tyrant => 'zeigst du?',
      _ => 'gibst du?',
    },
  ].join(' '),
  null => 'Was nutzt du?',
  _ when kroneOpensPlace(question) => 'Ort wechseln?',
  core.KroneAbility.huntress => 'Wen überspringst du?',
  core.KroneAbility.jailer => 'Wen sperrst du?',
  core.KroneAbility.collector => 'Wem gibst du den Zöllner?',
  core.KroneAbility.judge => 'Welche Karte verbietest du?',
  core.KroneAbility.thief => 'Nimmst du eine Karte?',
  core.KroneAbility.revenant => 'Was nimmst du zurück?',
  core.KroneAbility.fishmonger => 'Mit wem tauschst du?',
  core.KroneAbility.figurehead => 'Wehrst du das ab?',
  core.KroneAbility.breakwater => 'Welche Karten triffst du?',
  core.KroneAbility.loadmaster => 'Was legst du ab?',
  core.KroneAbility.messageBottle => 'Wem schenkst du etwas?',
  core.KroneAbility.klabauter when question.ask == core.KroneAsk.player =>
    'Wer bekommt ihn?',
  core.KroneAbility.klabauter => 'Gibst du ihn weiter?',
  core.KroneAbility.kraken => 'Was behältst du?',
  core.KroneAbility.maelstrom when question.ask == core.KroneAsk.order =>
    'Wer folgt dir?',
  core.KroneAbility.maelstrom => 'Wer bekommt was?',
  core.KroneAbility.siren => switch (question.ask) {
    core.KroneAsk.player => 'Für wen spielst du?',
    core.KroneAsk.play => 'Was legst du für ihn?',
    _ => 'Was sollen die Karten sein?',
  },
  core.KroneAbility.vampire => 'Ziehst du dich zurück?',
  core.KroneAbility.curseWeaver when question.ask == core.KroneAsk.player =>
    'Wen verfluchst du?',
  core.KroneAbility.curseWeaver ||
  core.KroneAbility.warlock => 'Welcher Würfel sagt was?',
  core.KroneAbility.poltergeist => 'Wen trifft es zuerst?',
  core.KroneAbility.necromancer when question.ask == core.KroneAsk.player =>
    'Von wem forderst du?',
  core.KroneAbility.necromancer => 'Was forderst du?',
  core.KroneAbility.willOWisp => 'Welche Höhe hat das Irrlicht?',
  core.KroneAbility.ward => 'Was soll er tun?',
  core.KroneAbility.reaper => 'Was müssen sie ablegen?',
  core.KroneAbility.spy => 'Die Karten der anderen',
  core.KroneAbility.gambler => 'Wen sperrst du?',
  core.KroneAbility.shellGamer => 'Welche zwei tauschen?',
  core.KroneAbility.coiner => 'Welche Farbe zählt nicht?',
  core.KroneAbility.fence => 'Wer bekommt was?',
  core.KroneAbility.graveRobber => 'Was holst du dir?',
  core.KroneAbility.stringPuller => 'Bestimmst du mit?',
  core.KroneAbility.wingedShoes => 'Holst du dir den Stich?',
  core.KroneAbility.snakeDagger => 'Sperrst du ${nameOf(question.to!)}?',
  core.KroneAbility.cornucopia => 'Was nimmst du an?',
  core.KroneAbility.worldKey => 'Danach eine Nebenrunde?',
  core.KroneAbility.shackle => 'Welche Karte fesselst du?',
  core.KroneAbility.goldenScepter => 'Welche Karte erhöhst du?',
  core.KroneAbility.lodestone when question.single.isEmpty =>
    'Wer zeigt eine andere?',
  core.KroneAbility.lodestone => 'Was nimmst du?',
  core.KroneAbility.runeShield => 'Verhinderst du das?',
  core.KroneAbility.banSeal => 'Welche Höhe verbietest du?',
  core.KroneAbility.twinBlade when question.to != null =>
    'Was hat ${nameOf(question.to!)}?',
  core.KroneAbility.twinBlade => 'Welche Karten nennst du?',
  core.KroneAbility.courier => 'Schickst du sie los?',
  core.KroneAbility.cook => 'Was schenkst du ${nameOf(question.to!)}?',
  core.KroneAbility.treasury => 'Hinein oder heraus?',
  core.KroneAbility.monastery => 'Welche Karte verstummt?',
  core.KroneAbility.postStation => 'Karte nehmen?',
  core.KroneAbility.tavern when question.optional => 'Neu würfeln?',
  core.KroneAbility.tavern => 'Was soll gelten?',
  core.KroneAbility.schemer => 'Welche Karte?',
  core.KroneAbility.scholar => 'Beibringen?',
  core.KroneAbility.masterBuilder when question.ask == core.KroneAsk.cards =>
    'Welchen Ort?',
  core.KroneAbility.masterBuilder => 'Was tut er?',
  _ when question.isSecret => 'Verhinderst du das?',
  final ability when ability.isPirate => 'Schatz stehlen?',
  core.KroneAbility.captain when question.ask == core.KroneAsk.cards =>
    'Welcher Pirat kommt mit?',
  core.KroneAbility.captain => 'Schatz stehlen?',
  core.KroneAbility.dinghy when question.cause == null =>
    'Welchen Ort schließt du?',
  core.KroneAbility.dinghy => 'Welcher Ort weicht?',
  core.KroneAbility.navigator when question.ask == core.KroneAsk.option =>
    'Länger oder kürzer?',
  core.KroneAbility.navigator => 'Welche Karte steuerst du?',
  core.KroneAbility.mutineer => 'Auf welche Karte wartet er?',
  core.KroneAbility.seaDog => 'Legst du ihn ab?',
  core.KroneAbility.ricochet => 'Wendest du das ab?',
  core.KroneAbility.blackSpot => 'Vor wen legst du ihn?',
  core.KroneAbility.goldVein => 'Legst du sie ab?',
  core.KroneAbility.caveIn => 'Bringst du ihn zum Einsturz?',
  core.KroneAbility.mineLift => 'Alles rückgängig machen?',
  core.KroneAbility.mineRescue => 'Welche Karte rettest du?',
  core.KroneAbility.echo => 'Wen trifft es?',
  core.KroneAbility.goldDwarf when question.cause != null => 'Noch einmal?',
  final ability when ability.isStatue => switch (question.ask) {
    core.KroneAsk.option when question.to != null =>
      'Welche Höhe von ${nameOf(question.to!)}?',
    core.KroneAsk.option => 'Was tut er?',
    core.KroneAsk.player when question.count > 0 =>
      question.count == 1
          ? 'Wer bekommt die letzte Runde?'
          : 'Wer setzt aus? Noch ${question.count}',
    core.KroneAsk.player => 'Wen trifft es?',
    _ when question.to != null => 'Was nimmst du?',
    _ => 'Welchen Zwerg beendest du?',
  },
  core.KroneAbility.blackCat => 'Wen trifft sie?',
  core.KroneAbility.midnight => 'Hältst du die Zeit an?',
  core.KroneAbility.mindReader when question.ask == core.KroneAsk.cards =>
    'Was nimmst du?',
  core.KroneAbility.mindReader =>
    'Liest du die Gedanken von ${nameOf(question.to!)}?',
  core.KroneAbility.secretSociety => 'Hinter welcher Karte steht er?',
  core.KroneAbility.secretPassage => 'Welchen Ort von ${nameOf(question.to!)}?',
  core.KroneAbility.sphinx => 'Was soll gelten?',
  core.KroneAbility.privyCouncil when question.ask == core.KroneAsk.order =>
    'Wer folgt ${question.to == KroneController.human ? 'dir' : nameOf(question.to!)}?',
  core.KroneAbility.privyCouncil => 'Erlaubst du das?',
  core.KroneAbility.phantom => 'Behältst du es?',
  core.KroneAbility.nameless => 'Behältst du das?',
  core.KroneAbility.tallier => 'Was bekommst du?',
  core.KroneAbility.seer => 'Welche Karte willst du?',
  core.KroneAbility.moonTemple when question.ask == core.KroneAsk.option =>
    'Länger oder kürzer?',
  core.KroneAbility.moonTemple => 'Welche Zeit änderst du?',
  core.KroneAbility.sunTemple when question.ask == core.KroneAsk.option =>
    'Welche Höhe von ${nameOf(question.to!)}?',
  core.KroneAbility.sunTemple => 'Von wem forderst du?',
  core.KroneAbility.conqueror => 'Welche Fähigkeit eroberst du?',
  core.KroneAbility.tyrant when question.cards.isNotEmpty => 'Wohin damit?',
  core.KroneAbility.tyrant => 'Wer zeigt dir eine Karte?',
  core.KroneAbility.duelist => 'Legst du noch einmal?',
  core.KroneAbility.archmage => 'Was macht er nach?',
  core.KroneAbility.minotaur => 'Wen sperrst du?',
  _ => 'Nutzt du die Fähigkeit?',
};

/// Ob es darum geht, einen verdeckten Ort zu öffnen.
bool kroneOpensPlace(core.KroneQuestion question) =>
    (question.ability?.isPlace ?? false) &&
    question.ask == core.KroneAsk.option &&
    question.options.length == 1 &&
    question.options.single.length == 1;

/// Beschriftung der Tasten zum Ablehnen und Bestätigen.
(String, String) kroneAnswers(core.KroneQuestion question) =>
    switch (question.ask) {
      core.KroneAsk.gift => (
        '',
        switch (question.ability) {
          core.KroneAbility.abyss || core.KroneAbility.moonTemple => 'Ablegen',
          core.KroneAbility.tyrant => 'Zeigen',
          _ => 'Geben',
        },
      ),
      core.KroneAsk.play => ('Passen', 'Legen'),
      core.KroneAsk.look => ('', 'Weiter'),
      core.KroneAsk.pair => ('Nein', 'Tauschen'),
      core.KroneAsk.deal => ('Nein', 'Verteilen'),
      core.KroneAsk.order => ('So lassen', 'Fertig'),
      core.KroneAsk.discard => ('Nein', 'Ablegen'),
      _ when kroneOpensPlace(question) => ('Nein', 'Wechseln'),
      _ when !question.optional => ('', 'Fertig'),
      _ => switch (question.ability) {
        core.KroneAbility.stringPuller => ('Nein', 'Lenken'),
        core.KroneAbility.runeShield => ('Nein', 'Verhindern'),
        core.KroneAbility.cornucopia => ('Nichts', 'Nehmen'),
        core.KroneAbility.graveRobber => ('Nein', 'Nehmen'),
        core.KroneAbility.lodestone when question.single.isEmpty => (
          'Passt',
          'Andere',
        ),
        core.KroneAbility.lodestone => ('Nichts', 'Nehmen'),
        core.KroneAbility.twinBlade when question.to != null => (
          'Höchste',
          'Nennen',
        ),
        core.KroneAbility.twinBlade => ('Nein', 'Nennen'),
        core.KroneAbility.cook => ('Nichts', 'Geben'),
        core.KroneAbility.postStation => ('Nein', 'Nehmen'),
        core.KroneAbility.treasury => ('Nein', 'Fertig'),
        core.KroneAbility.scholar => ('Nein', 'Ja'),
        _ when question.isSecret => ('Nein', 'Verhindern'),
        final ability? when ability.isPirate => ('Nein', 'Stehlen'),
        core.KroneAbility.captain => ('Nein', 'Nehmen'),
        core.KroneAbility.mineRescue => ('Nein', 'Nehmen'),
        core.KroneAbility.ricochet => ('Nein', 'Abwenden'),
        core.KroneAbility.goldVein ||
        core.KroneAbility.caveIn ||
        core.KroneAbility.mineLift ||
        core.KroneAbility.seaDog => ('Nein', 'Ablegen'),
        core.KroneAbility.silverDwarf => ('Nichts', 'Fertig'),
        core.KroneAbility.ironDwarf => ('Aufhören', 'Sperren'),
        core.KroneAbility.midnight => ('Nein', 'Ablegen'),
        core.KroneAbility.mindReader when question.ask == core.KroneAsk.cards =>
          ('Nichts', 'Nehmen'),
        core.KroneAbility.privyCouncil => ('Zulassen', 'Zurücknehmen'),
        core.KroneAbility.nameless => ('Behalten', 'Neu ziehen'),
        core.KroneAbility.seer => ('Nein', 'Bestimmen'),
        core.KroneAbility.sunTemple => ('Nein', 'Fordern'),
        core.KroneAbility.conqueror => ('Nein', 'Erobern'),
        core.KroneAbility.tyrant when question.cards.isNotEmpty => (
          'Ablegen',
          'Geben',
        ),
        core.KroneAbility.tyrant => ('Aufhören', 'Auffordern'),
        core.KroneAbility.minotaur => ('Nein', 'Sperren'),
        _ => _usual(question),
      },
    };

(String, String) _usual(core.KroneQuestion question) => switch (question.ask) {
  core.KroneAsk.option when question.options.length == 1 => ('Nein', 'Ja'),
  _ => ('Nein', 'Nutzen'),
};

/// Der Mensch muss etwas entscheiden: wen oder was eine Fähigkeit trifft oder
/// welche von gleich hohen Karten er abgibt.
class KroneQuestionPanel extends StatelessWidget {
  const KroneQuestionPanel({
    super.key,
    required this.game,
    required this.question,
  });

  final KroneController game;
  final core.KroneQuestion question;

  String _hint() => switch (question.ability) {
    null => 'Der Stich ist vorbei. Du darfst eins davon tun.',
    _ when kroneOpensPlace(question) => _move(),
    core.KroneAbility.huntress =>
      'Alle bis zum gewählten Spieler setzen in diesem Stich und in der '
          'Runde darauf aus.',
    core.KroneAbility.jailer =>
      'Der Sechser-Würfel zeigt, wie viele Runden er aussetzt.',
    core.KroneAbility.collector =>
      question.limit == 1
          ? 'Du bekommst dafür seine höchste Karte.'
          : 'Du bekommst dafür seine zwei höchsten Karten.',
    core.KroneAbility.judge =>
      'Der Achter-Würfel zeigt, wie viele Runden sie niemand legen darf.',
    core.KroneAbility.revenant when question.single.isNotEmpty =>
      'Den Wiedergänger, deine Könige und '
          '${question.limit == 1 ? 'eine Karte' : 'zwei Karten'} der anderen.',
    core.KroneAbility.revenant => 'Er wurde gestochen, darf aber zurück.',
    core.KroneAbility.thief =>
      'Du darfst ${question.limit == 1 ? 'eine Karte' : 'zwei Karten'} aus dem '
          'Stich nehmen.',
    core.KroneAbility.fishmonger =>
      'Du gibst eine Karte her und bekommst eine höhere.',
    core.KroneAbility.figurehead =>
      '${question.cause!.label} von ${game.nameOf(question.to!)} trifft dich. '
          'Sie wehrt das ab und schützt dich noch ein paar Runden.',
    core.KroneAbility.breakwater =>
      'Bis zu ${question.limit} Karten verlieren ihre Fähigkeit.',
    core.KroneAbility.loadmaster when question.cards.isEmpty =>
      'Du legst nur ihn selbst ab.',
    core.KroneAbility.loadmaster =>
      'Bis zu zwei Karten oder beliebig viele einer Höhe.',
    core.KroneAbility.messageBottle =>
      'Bis zu ${question.limit} Karten. Tippe Karten an, dann den Spieler, der '
          'sie bekommt.',
    core.KroneAbility.klabauter when question.ask == core.KroneAsk.option =>
      'Dafür setzt du in dieser Runde aus. Danach suchst du aus, wer ihn '
          'bekommt.',
    core.KroneAbility.klabauter => 'Nicht der, von dem du ihn hast.',
    core.KroneAbility.kraken =>
      question.limit == 1
          ? 'Beide Karten von einem Spieler oder eine von jedem.'
          : 'Alle Karten von einem Spieler oder bis zu zwei von jedem.',
    core.KroneAbility.maelstrom when question.ask == core.KroneAsk.order =>
      'Tippe die anderen der Reihe nach an. Das gilt bis zum Ende der Runde.',
    core.KroneAbility.maelstrom =>
      'Tippe Karten an, dann den Spieler, der sie bekommt.',
    core.KroneAbility.siren when question.ask == core.KroneAsk.player =>
      'Du siehst seine Karten und spielst für ihn '
          '${question.limit == 1 ? 'bis zum nächsten Stich' : 'zwei Stiche lang'}.',
    core.KroneAbility.siren => 'Höchstens zwei Karten.',
    core.KroneAbility.vampire =>
      'Du setzt zwei Stiche aus, danach ist die Vampirin ein Joker.',
    core.KroneAbility.curseWeaver when question.ask == core.KroneAsk.player =>
      'Seine Karten werden niedriger.',
    core.KroneAbility.curseWeaver => 'So viel niedriger und so lange:',
    core.KroneAbility.warlock => 'So viel höher und so lange:',
    core.KroneAbility.poltergeist =>
      'Zwei Runden gesperrt, dann der Nächste. Du nur eine Runde.',
    core.KroneAbility.necromancer when question.ask == core.KroneAsk.player =>
      'Hat er die Karte, bekommt er dafür den Totenbeschwörer.',
    core.KroneAbility.necromancer =>
      '${question.limit == 1 ? 'Eine Karte' : 'Bis zu zwei Karten'} '
          'von ${game.nameOf(question.to!)}. Was er wirklich hat, weißt du '
          'nicht.',
    core.KroneAbility.willOWisp => 'Wer in diesem Stich stechen kann, muss.',
    core.KroneAbility.ward =>
      'Der Vierer-Würfel zeigt, wie viele Runden es gilt.',
    core.KroneAbility.reaper => 'Von jedem Spieler eine Karte.',
    core.KroneAbility.spy => '',
    core.KroneAbility.gambler => 'Der Würfel hat entschieden, wie lange.',
    core.KroneAbility.shellGamer =>
      'Zwei gleich hohe Karten, egal wer sie hat. Wähle zuerst die Höhe.',
    core.KroneAbility.coiner =>
      'Bei den anderen zählen Karten dieser Farbe nicht mehr mit. Der '
          'Vierer-Würfel zeigt, wie viele Runden.',
    core.KroneAbility.fence =>
      'Tippe Karten an, dann den Spieler, der sie bekommt. Was unter '
          '„Bleibt“ steht, geht an niemanden.',
    core.KroneAbility.graveRobber =>
      '${question.limit == 1 ? 'Eine Karte' : 'Bis zu zwei Karten'} aus '
          'früheren Stichen.',
    core.KroneAbility.stringPuller =>
      '${game.nameOf(question.to!)} nutzt gleich eine Fähigkeit. Du kannst '
          'einmal bestimmen, was sie tut.',
    core.KroneAbility.wingedShoes =>
      'Deine Karten sind gestochen. Mit den Flügelschuhen gewinnst du den '
          'Stich trotzdem.',
    core.KroneAbility.snakeDagger =>
      'Du hast seine Karten gestochen. '
          '${question.options.length == 1 ? 'Mit dem Dolch sperrst du ihn für eine Runde.' : 'Der Dolch reicht noch für zweimal.'}',
    core.KroneAbility.cornucopia => 'Das schenken dir die anderen.',
    core.KroneAbility.worldKey =>
      'Nach diesem Stich spielst du einen zusätzlichen an, in dem nur du '
          'Fähigkeiten nutzt.',
    core.KroneAbility.shackle =>
      'Wer sie hat, darf einige Runden nur mit ihr legen.',
    core.KroneAbility.goldenScepter =>
      'Der Vierer-Würfel zeigt, um wie viel. Das gilt bis zum nächsten '
          'Austeilen.',
    core.KroneAbility.lodestone when question.single.isEmpty =>
      'Tippe an, was du nicht willst. Das geht bei jedem einmal.',
    core.KroneAbility.lodestone => 'Bis zu ${question.limit} Karten.',
    core.KroneAbility.runeShield => [
      '${game.nameOf(question.to!)} nutzt: ${question.cause!.label}',
      if (question.players.firstOrNull case final target?)
        'gegen ${target == KroneController.human ? 'dich' : game.nameOf(target)}',
    ].join(' '),
    core.KroneAbility.banSeal =>
      'Die anderen dürfen sie nicht ausspielen. Der Vierer-Würfel zeigt, wie '
          'viele Runden.',
    core.KroneAbility.twinBlade when question.to != null =>
      'Triffst du, legt ${game.nameOf(question.to!)} sie ab. Du kannst auch '
          'gleich die höchste Karte treffen.',
    core.KroneAbility.twinBlade =>
      'Bis zu ${question.limit} Karten. Wer sie hat, legt sie ab. Danach '
          'raten die anderen, was du hast.',
    core.KroneAbility.courier =>
      'Alles, was gerade für eine Zeit läuft, dauert nur noch halb so lange, '
          'auch deines.',
    core.KroneAbility.cook =>
      '${question.limit == 1 ? '' : 'Bis zu zwei Karten. '}Du musst nichts '
          'geben.',
    core.KroneAbility.treasury => [
      switch (question.limit) {
        0 => 'Sie ist voll. Heraus darf, was du willst.',
        1 => 'Eine Karte hinein, heraus so viele, wie du willst.',
        final n => 'Bis zu $n Karten hinein, heraus so viele, wie du willst.',
      },
      if (_stored.isNotEmpty) 'Darin: ${KroneController.inWords(_stored)}.',
    ].join(' '),
    core.KroneAbility.monastery => 'Sie hat in dieser Runde keine Fähigkeit.',
    core.KroneAbility.postStation =>
      '${question.limit == 1 ? 'Eine Karte' : 'Bis zu zwei Karten'} aus dem '
          'Stich für deine Hand.',
    core.KroneAbility.tavern when question.optional =>
      'Du hast ${_tavern(question.options.single.last)}. Weil die Köchin schon '
          'da war, darfst du einmal neu würfeln.',
    core.KroneAbility.tavern =>
      'Du hast eine 3 und suchst dir aus, was in dieser Runde gilt.',
    core.KroneAbility.schemer =>
      '${question.limit == 1 ? '' : 'Bis zu zwei Karten, jede mit eigenem Wurf. '}'
          'Der Vierer-Würfel zeigt, um wie viel. Das gilt bis zum nächsten '
          'Austeilen.',
    core.KroneAbility.scholar => [
      'Er lernt ${question.cause!.label}.',
      switch (question.options) {
        [[0]] => 'Du nutzt die Fähigkeit trotzdem auch selbst.',
        [[1]] => 'Du nutzt die Fähigkeit dann nicht selbst.',
        _ when question.limit > 1 =>
          'Zwei der vier, die er lernt, darfst du vorher auch nutzen.',
        _ => 'Nur eine der beiden, die er lernt, darfst du vorher auch nutzen.',
      },
    ].join(' '),
    core.KroneAbility.masterBuilder when question.ask == core.KroneAsk.cards =>
      question.limit == 1 ? 'Du reißt ihn ab.' : 'Du reißt bis zu zwei ab.',
    core.KroneAbility.masterBuilder => switch (question.options) {
      [[1]] when game.mayDouble(question) =>
        'Du kannst bis zu zwei aktive Orte abreißen.',
      [[1]] => 'Du kannst einen aktiven Ort abreißen.',
      _ => _upgrade(),
    },
    _ when question.isSecret =>
      '${game.nameOf(question.to!)} nutzt: ${question.cause!.label}. Legst du '
          'eine Statue ab, passiert das nicht.',
    final ability when ability.isPirate => _plunder(
      'Stiehlst du ihn, bleibt der Pirat vor dir liegen.',
    ),
    core.KroneAbility.captain when question.ask == core.KroneAsk.cards =>
      'Er liegt danach vor dir und hilft dir mit dem Piratenschatz.',
    core.KroneAbility.captain => _plunder(
      'Stiehlst du ihn, kommt ein Pirat mit, der vor einem Mitspieler liegt.',
    ),
    core.KroneAbility.dinghy when question.cause == null =>
      'Die Schaluppe ist nicht mehr bei dir. Der Ort liegt dann verdeckt neben '
          'dem anderen.',
    core.KroneAbility.dinghy =>
      'Du öffnest: ${question.cause!.label}. Auch mit der Schaluppe gehen nur '
          'zwei Orte zugleich.',
    core.KroneAbility.navigator when question.ask == core.KroneAsk.option =>
      '${game.nameOfCard(question.cards.single)} von '
          '${game.nameOf(question.owners.single)}.',
    core.KroneAbility.navigator =>
      'Sie wirkt zwei Runden länger oder kürzer. Das suchst du danach aus.',
    core.KroneAbility.mutineer =>
      'Spielt jemand diese Karte aus, bestimmst du, was sie tut.',
    core.KroneAbility.seaDog => [
      if (question.options.single.single == 0)
        'Gerade stört dich nichts.'
      else
        'Gerade stört dich etwas von den anderen.',
      'Legst du ihn ab, stört dich diese Runde lang nichts, was sie gerade '
          'bewirken.',
    ].join(' '),
    core.KroneAbility.ricochet =>
      '${game.nameOf(question.to!)} nutzt: ${question.cause!.label}. Mit dem '
          'Querschläger trifft es ${game.nameOf(question.to!)} selbst.',
    core.KroneAbility.blackSpot =>
      'Nach dem nächsten gewonnenen Stich ist der Spieler gesperrt, und du '
          'spielst an.',
    core.KroneAbility.goldVein =>
      'Deine Karten sind dann drei Runden lang um '
          '${question.options.single.single} höher.',
    core.KroneAbility.caveIn =>
      '${game.nameOf(question.to!)} hat gerade Karten abgelegt. Jetzt kannst '
          'du alle anderen zwingen, ihre '
          '${game.mayDouble(question) ? 'zwei höchsten Karten' : 'höchste Karte'} '
          'abzulegen.',
    core.KroneAbility.mineLift =>
      'Alles, was du in dieser Runde gelegt hast, kommt zurück auf deine '
          'Hand.',
    core.KroneAbility.mineRescue =>
      '${question.limit == 1 ? 'Eine Karte' : 'Bis zu zwei Karten'} aus den '
          'Stichen, in denen du gesperrt warst.',
    core.KroneAbility.echo =>
      'Schädliche Fähigkeiten treffen den Spieler dann selbst. Der '
          'Vierer-Würfel zeigt, wie viele Runden.',
    core.KroneAbility.goldDwarf when question.cause != null =>
      'Mit dem Goldzwerg wirkt ${question.cause!.label} gleich ein zweites '
          'Mal.',
    final ability when ability.isStatue => switch (question.ask) {
      core.KroneAsk.option when question.to != null =>
        'Von dieser Höhe siehst du zwei Karten. Jede Höhe geht nur bei einem '
            'Spieler.',
      core.KroneAsk.option =>
        '${_statue(ability)} Oder er beendet, was ein anderer Zwerg bewirkt.',
      core.KroneAsk.player when ability == core.KroneAbility.leadDwarf =>
        'Alle Karten sind bis zum nächsten Austeilen um '
            '${game.mayDouble(question) ? 'zwei' : 'eins'} niedriger, nur '
            'Joker nicht.',
      core.KroneAsk.player =>
        'Du verteilst ${KroneController.rounds(question.count)} Sperre, eine '
            'nach der anderen.',
      _ when question.to != null =>
        '${question.limit == 1 ? 'Eine Karte' : 'Beide Karten'} von '
            '${game.nameOf(question.to!)} darfst du nehmen.',
      _ => 'Was dieser Zwerg bewirkt, ist dann vorbei.',
    },
    core.KroneAbility.blackCat =>
      'Seine Karten zählen dann als zwei weniger. Der Vierer-Würfel zeigt, wie '
          'viele Runden.',
    core.KroneAbility.midnight =>
      '${KroneController.rounds(question.options.single.single)} lang vergeht '
          'dann keine Zeit. Was gerade läuft, dauert so viel länger.',
    core.KroneAbility.mindReader when question.ask == core.KroneAsk.cards =>
      'Das sind die höchsten Karten. Eine davon darfst du nehmen.',
    core.KroneAbility.mindReader =>
      'Du hast die Karten von ${game.nameOf(question.to!)} gestochen. Jetzt '
          'kannst du dir die zwei höchsten zeigen lassen und eine nehmen.',
    core.KroneAbility.secretSociety =>
      '${question.limit == 1 ? '' : 'Bis zu zwei Karten, jede mit eigenem Wurf. '}'
          'Wenn du sie legst, darf mehr zählen. Der Vierer-Würfel zeigt, wie '
          'viel.',
    core.KroneAbility.secretPassage =>
      'Diesen einen nutzt du, solange der Geheimgang offen ist.',
    core.KroneAbility.sphinx =>
      'Du hast eine 4 und suchst dir aus, was dich in dieser Runde trifft.',
    core.KroneAbility.privyCouncil when question.ask == core.KroneAsk.order =>
      'Tippe die anderen der Reihe nach an. Das gilt nur für diesen Stich.',
    core.KroneAbility.privyCouncil =>
      '${game.nameOf(question.to!)} will '
          '${question.options.single.last == 1 ? '' : '${question.options.single.last} × '}'
          '${rankName(core.Rank.values[question.options.single.first])} legen. '
          'Lässt du das zurücknehmen, ist der Geheimrat verbraucht.',
    core.KroneAbility.phantom =>
      'Behältst du es, zeigt der Sechser-Würfel, wie lange höchstens.',
    core.KroneAbility.nameless => switch (_mask) {
      final mask => 'Bei dir ist er: ${mask.label}. ${mask.text}',
    },
    core.KroneAbility.tallier => switch (question.options.first.last) {
      final n =>
        'So viele Stiche hast du damit gewonnen'
            '${game.mayDouble(question) ? ', verdoppelt' : ''}: $n. Es gilt '
            '${KroneController.rounds(n)} lang.',
    },
    core.KroneAbility.seer =>
      '${question.limit == 1 ? '' : 'Bis zu zwei Karten. '}Du bekommst sie, '
          'sobald sie jemand ausspielt oder ablegt.',
    core.KroneAbility.moonTemple when question.ask == core.KroneAsk.option =>
      '${game.nameOfCard(question.cards.single)} von '
          '${game.nameOf(question.owners.single)}.',
    core.KroneAbility.moonTemple =>
      'Dafür legst du eine Karte ab Bube ab. Die Zeit ändert sich um eine '
          'Runde.',
    core.KroneAbility.sunTemple when question.ask == core.KroneAsk.option =>
      'Hat ${game.nameOf(question.to!)} so eine Karte, bekommst du sie.',
    core.KroneAbility.sunTemple => 'Danach nennst du eine Höhe bis 10.',
    core.KroneAbility.conqueror =>
      'Sie wirkt dann für dich statt für ${game.nameOf(question.to!)}.',
    core.KroneAbility.tyrant when question.cards.isNotEmpty =>
      'Diese Karte zeigt dir ${game.nameOf(question.to!)}. Du kannst sie auch '
          'ablegen lassen.',
    core.KroneAbility.tyrant =>
      'Es muss eine mit Fähigkeit sein, aber welche, sucht der Spieler aus.',
    core.KroneAbility.duelist when question.cards.isNotEmpty =>
      'Der Stich ist eigentlich vorbei. Legst du den Duellanten ab, bist du '
          'gleich noch einmal dran und darfst auch deine eigenen Karten '
          'stechen.',
    core.KroneAbility.duelist =>
      'Der Stich ist eigentlich vorbei. Mit dem Duellanten darfst du noch '
          'einmal stechen, auch deine eigenen Karten.',
    core.KroneAbility.archmage =>
      'Was schon ausgespielt wurde, kann er nachmachen, jedes nur einmal.',
    core.KroneAbility.minotaur =>
      'Für diese Runde. Jeden kannst du höchstens zweimal sperren.',
    _ => '',
  };

  /// Die Karten stehen hier nur für ihre Fähigkeit.
  bool get _isBook => question.ability == core.KroneAbility.archmage;

  /// Was der Namenlose bei dem ist, der gefragt wird.
  core.KroneAbility get _mask =>
      core.KroneAbility.values[question.options.single.single];

  /// Was die Statue [ability] selbst kann.
  static String _statue(core.KroneAbility ability) => switch (ability) {
    core.KroneAbility.goldDwarf =>
      'Er bleibt vor dir liegen und lässt eine Fähigkeit zweimal wirken.',
    core.KroneAbility.leadDwarf =>
      'Er macht die Karten eines Mitspielers bis zum Austeilen niedriger.',
    core.KroneAbility.silverDwarf =>
      'Er holt dir von jedem Mitspieler eine Karte einer Höhe, die du nennst.',
    _ => 'Er verteilt so viele Runden Sperre, wie der Würfel zeigt.',
  };

  /// Was der Schatz bringt, den ein Pirat stehlen kann.
  String _plunder(String result) => [
    question.to == null
        ? 'Der Piratenschatz ist schon gespielt.'
        : 'Den Piratenschatz hat ${game.nameOf(question.to!)}.',
    result,
  ].join(' ');

  /// Was es bringt, den eigenen Ort auszubauen.
  String _upgrade() {
    final place = question.on == KroneController.human
        ? game.unbuiltPlace
        : null;
    final ability = place == null ? null : game.situation.ownAbilityOf(place);
    return switch (ability) {
      core.KroneAbility.tiltyard =>
        'Ausgebaut stichst du auch mit Karten, die um eins niedriger sind.',
      core.KroneAbility.fairyGrove =>
        'Ausgebaut stichst du auch mit zwei Karten weniger.',
      core.KroneAbility.cityWall =>
        'Ausgebaut müssen die anderen um drei höher sein.',
      core.KroneAbility.barracks =>
        'Ausgebaut stichst du mit bis zu vier Karten mehr.',
      core.KroneAbility.treasury => 'Ausgebaut passen vier Karten hinein.',
      core.KroneAbility.postStation =>
        'Ausgebaut nimmst du nach jedem Stich bis zu zwei Karten.',
      core.KroneAbility.ladderShaft =>
        'Ausgebaut darfst du zwei solche Karten dazulegen.',
      core.KroneAbility.hotSpring =>
        'Ausgebaut dauert alles, was dir schadet, zwei Runden kürzer.',
      final ability? => 'Ausgebaut: ${ability.label} wirkt jede Runde.',
      null => 'Ausgebaut wirkt dein Ort stärker oder in jeder Runde.',
    };
  }

  /// Was aus dem jetzigen Ort wird, wenn man wechselt.
  String _move() {
    final next = question.ability!.label;
    if (question.on != KroneController.human || game.hasRoom) {
      return 'Der aktive Ort ist dann: $next.';
    }
    if (game.openPlaces.length > 1) {
      return 'Welcher Ort für $next weicht, suchst du danach aus.';
    }
    final old = game.openPlaces.single;
    final stays = game
        .laidBy(KroneController.human)
        .any(
          (c) =>
              game.isClosed(c) &&
              game.situation.ownAbilityOf(c) == question.ability &&
              game.situation.rankOf(c) == game.situation.rankOf(old),
        );
    return 'Dein aktiver Ort ist dann: $next. '
        '${game.nameOfCard(old)} ${stays ? 'bleibt verdeckt liegen, weil beide gleich hoch sind' : 'legst du dafür ab'}.';
  }

  List<String> get _stored => [
    for (final c in game.sortedHand)
      if (game.situation.stored.contains(c)) game.nameOfCard(c),
  ];

  static String _tavern(int roll) => switch (roll) {
    1 => 'eine 1: Deine Karten sind höher',
    2 => 'eine 2: Deine Karten zählen mehrfach',
    3 => 'eine 3: Du suchst dir aus, was gilt',
    _ => 'eine 4: Deine Karten sind höher und zählen mehrfach',
  };

  /// Was [to] bekommt.
  String _demand(int to) {
    final rankOf = game.situation.rankOf;
    final tied = rankOf(question.cards.first);
    final highest =
        question.ability == null ||
        question.ability == core.KroneAbility.collector &&
            question.cause == null;
    final sure = [
      if (highest)
        for (final c in game.sortedHand.reversed)
          if (rankOf(c) > tied &&
              !(question.ability == null
                  ? core.kronePurelyNegative(c)
                  : core.kroneAbilityOf(c) == core.KroneAbility.klabauter))
            game.nameOfCard(c),
    ];
    final many = question.count + sure.length > 1;
    final count = question.count == 1 ? 'eine' : '${question.count}';
    return [
      if (question.ability == null)
        '${game.nameOf(to)} bekommt deine höchsten Karten.'
      else
        _reason(game.nameOf(to), many: many),
      if (question.need.isNotEmpty)
        'Mindestens eine mit Fähigkeit muss dabei sein.'
      else if (question.ability != null &&
          (question.cause != null ||
              question.ability != core.KroneAbility.collector))
        ''
      else if (sure.isEmpty)
        'Wähle $count von den gleich hohen.'
      else
        '${KroneController.inWords(sure)} ist dabei, wähle noch $count.',
    ].join(' ').trim();
  }

  String _reason(String other, {required bool many}) =>
      switch (question.ability!) {
        _ when question.cause == core.KroneAbility.smuggler =>
          '$other fordert ${many ? 'zwei Karten' : 'eine Karte'}. Mit der '
              'Schmugglerin gibst du, was du willst, nur nichts Negatives.',
        core.KroneAbility.collector =>
          '$other schickt ihn dir und bekommt deine '
              '${many ? 'zwei höchsten Karten' : 'höchste Karte'}.',
        core.KroneAbility.fishmonger when question.on != question.player =>
          '$other bekommt sie.',
        core.KroneAbility.fishmonger when question.optional => '',
        core.KroneAbility.fishmonger => 'Der Tausch mit $other.',
        core.KroneAbility.abyss =>
          'Der Abgrund von $other verschlingt sie. Es müssen Karten ab Bube '
              'sein.',
        core.KroneAbility.moonTemple => 'Dafür ändert sich die Zeit.',
        core.KroneAbility.tyrant =>
          '$other bestimmt, ob du sie ablegst oder wer sie bekommt.',
        core.KroneAbility.mindReader =>
          '$other sieht deine zwei höchsten Karten und darf eine nehmen.',
        core.KroneAbility.reaper =>
          '$other sieht deine zwei höchsten Karten, eine davon legst du ab.',
        core.KroneAbility.maelstrom when question.to == question.player =>
          'Lege ${question.count} Karten vor dich. Du verteilst sie gleich mit '
              'den anderen neu.',
        core.KroneAbility.maelstrom =>
          'Lege ${question.count} Karten ab Bube vor dich. $other verteilt sie '
              'gleich neu.',
        _ => '$other bekommt sie.',
      };

  /// Auf eine Karte zeigt sie, was man sonst nicht wüsste.
  bool get _isDemand => question.isGift && question.to != null;

  @override
  Widget build(BuildContext context) {
    final foreign = question.on != KroneController.human;
    final text = [
      _isDemand ? _demand(question.to!) : _hint(),
      if (game.mayDouble(question)) 'Verdoppelt durch die Schwarzmagierin.',
    ].join(' ').trim();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(kroneHeading(question)),
        if (foreign)
          Text(
            'für ${game.nameOf(question.on)}',
            style: const TextStyle(fontSize: 16, color: KomColors.brass),
          ),
        const SizedBox(height: 6),
        if (text.isNotEmpty)
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, height: 1.25),
          ),
        const SizedBox(height: 12),
        if (question.ability == core.KroneAbility.nameless &&
            MediaQuery.sizeOf(context).height >= 480)
          FigurePicture(KroneController.printedFigure(_mask), width: 88),
        // Hier geht es um diese Karten, aber auszuwählen ist etwas anderes.
        if (question.cards.isNotEmpty &&
            const {
              core.KroneAsk.player,
              core.KroneAsk.option,
            }.contains(question.ask)) ...[
          _CardChoices(
            game: game,
            enabled: false,
            cards: [for (final c in question.cards) (-1, c)],
          ),
          const SizedBox(height: 10),
        ],
        switch (question.ask) {
          core.KroneAsk.player || core.KroneAsk.order => _players(context),
          core.KroneAsk.option => _options(context),
          core.KroneAsk.deal => _Deal(game: game, question: question),
          core.KroneAsk.loot ||
          core.KroneAsk.oneEach ||
          core.KroneAsk.look => _byOwner(),
          // Hier sagt die Karte nicht, welche Fähigkeit gemeint ist.
          core.KroneAsk.cards when question.options.isNotEmpty => _abilities(
            context,
          ),
          core.KroneAsk.cards when question.owners.isNotEmpty => _shown(),
          core.KroneAsk.cards
              when const {
                    core.KroneAbility.goldenScepter,
                    core.KroneAbility.schemer,
                  }.contains(question.ability) &&
                  !foreign =>
            _CardPicker(
              key: ObjectKey(question),
              game: game,
              question: question,
              byOwner: true,
            ),
          core.KroneAsk.cards ||
          core.KroneAsk.pair when question.cards.length > 14 => _CardPicker(
            key: ObjectKey(question),
            game: game,
            question: question,
            printed: _isBook,
          ),
          _ => _CardChoices(
            game: game,
            cards: question.cards.indexed,
            printed: _isBook,
          ),
        },
        if ((question.limit > 1 && question.ask == core.KroneAsk.cards ||
                question.cards.any((c) => game.figureOf(c) != null)) &&
            !const {
              core.KroneAsk.look,
              core.KroneAsk.player,
              core.KroneAsk.option,
            }.contains(question.ask) &&
            question.options.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              KroneController.inWords([
                for (final i in game.choices)
                  if (_isBook)
                    core.kroneAbilityOf(question.cards[i])!.label
                  else
                    game.nameOfCard(question.cards[i]),
              ]),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: KomColors.brass),
            ),
          ),
      ],
    );
  }

  Widget _wrap(List<Widget> children) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    runSpacing: 4,
    children: children,
  );

  Widget _choice(BuildContext context, int index, String text) => _Choice(
    text: text,
    selected: game.choices.contains(index),
    onTap: () {
      tickHaptic(context);
      game.choose(index);
    },
  );

  /// Ein Tipp genügt: Eine einzige Möglichkeit steht schon im Text.
  Widget _options(BuildContext context) => question.options.length == 1
      ? const SizedBox.shrink()
      : _wrap([
          for (final (i, o) in question.options.indexed)
            _choice(context, i, _optionText(o)),
        ]);

  String _optionText(List<int> option) => switch (question.ability) {
    core.KroneAbility.willOWisp => rankName(core.Rank.values[option.single]),
    core.KroneAbility.ward =>
      option.single == 0
          ? 'Andere ohne Fähigkeiten'
          : 'Ich vor Negativem sicher',
    core.KroneAbility.siren => KroneReadingPanel.label(
      core.KronePlay(
        const [],
        rank: core.Rank.values[option[0]],
        size: option[1],
        copied: option[2] < 0 ? null : core.kroneDeck[option[2]],
        mimicked: option[3] < 0 ? null : core.kroneDeck[option[3]],
      ),
    ),
    core.KroneAbility.coiner => suitName(core.Suit.values[option.single]),
    core.KroneAbility.banSeal => rankName(core.Rank.values[option.single]),
    core.KroneAbility.snakeDagger => KroneController.rounds(option.single),
    core.KroneAbility.tavern =>
      option.single == 1 ? 'Höhere Karten' : 'Mehr Karten',
    core.KroneAbility.scholar =>
      option.single == 0 ? 'Nutzen und beibringen' : 'Nur beibringen',
    core.KroneAbility.sphinx => switch (option.single) {
      1 => 'Niedrigere Karten',
      2 => 'Zwei Karten weniger',
      _ => 'Keine Fähigkeiten',
    },
    core.KroneAbility.phantom =>
      option.single == 0 ? 'Behalten' : 'Weitergeben',
    core.KroneAbility.tallier => switch (option) {
      [final up, 0, _] => 'Um $up höher',
      [0, final more, _] => '$more Karten mehr',
      [final up, final more, _] => 'Um $up höher, $more mehr',
      _ => '',
    },
    core.KroneAbility.sunTemple =>
      option.single < 0 ? 'Ab Bube' : rankName(core.Rank.values[option.single]),
    core.KroneAbility.navigator || core.KroneAbility.moonTemple =>
      '${KroneController.rounds(option.single.abs())} '
          '${option.single < 0 ? 'kürzer' : 'länger'}',
    core.KroneAbility.silverDwarf when question.to != null => rankName(
      core.Rank.values[option.single],
    ),
    final ability? when ability.isStatue =>
      option.single == 1 ? 'Anderen Zwerg beenden' : _power(ability),
    core.KroneAbility.masterBuilder =>
      option.single == 0 ? 'Meinen Ort ausbauen' : 'Einen Ort abreißen',
    _ => 'um ${option[0]}, ${KroneController.rounds(option[1])}',
  };

  /// Die erste Fähigkeit einer Statue in zwei Worten.
  static String _power(core.KroneAbility statue) => switch (statue) {
    core.KroneAbility.goldDwarf => 'Hinlegen',
    core.KroneAbility.leadDwarf => 'Karten beschweren',
    core.KroneAbility.silverDwarf => 'Höhen nennen',
    _ => 'Sperren verteilen',
  };

  /// Je Spieler eine Karte, darunter sein Name.
  Widget _shown() => _wrap([
    for (final (i, card) in question.cards.indexed)
      Column(
        children: [
          _CardChoices(game: game, cards: [(i, card)]),
          const SizedBox(height: 2),
          Text(
            game.nameOf(question.owners[i]),
            style: const TextStyle(fontSize: 14),
          ),
        ],
      ),
  ]);

  Widget _abilities(BuildContext context) => _wrap([
    for (final (i, o) in question.options.indexed)
      _choice(context, i, switch ((
        game.situation.ownAbilityOf(question.cards[i])!,
        core.KroneAbility.values[o.single],
      )) {
        _ when game.isClosed(question.cards[i]) =>
          'Wechseln zu ${game.nameOfCard(question.cards[i])}',
        (final own, final used) when own == used => own.label,
        (final own, final used) => '${own.label} als ${used.label}',
      }),
  ]);

  Widget _byOwner() => Column(
    children: [
      for (final owner in {...question.owners})
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            children: [
              Text(game.nameOf(owner), style: const TextStyle(fontSize: 15)),
              const SizedBox(height: 4),
              _CardChoices(
                game: game,
                width: question.cards.length > 20 ? 38 : 50,
                enabled: question.ask != core.KroneAsk.look,
                cards: question.cards.indexed.where(
                  (e) => question.owners[e.$1] == owner,
                ),
              ),
            ],
          ),
        ),
    ],
  );

  Widget _players(BuildContext context) {
    final upTo = question.ability == core.KroneAbility.huntress;
    final ordered = question.ask == core.KroneAsk.order;
    final chosen = game.choices.firstOrNull;
    return _wrap([
      for (final (i, p) in question.players.indexed)
        _Choice(
          text: ordered && game.choices.contains(i)
              ? '${game.choices.toList().indexOf(i) + 1}. ${game.nameOf(p)}'
              : '${game.nameOf(p)} (${game.handSizes[p]})',
          selected: upTo
              ? chosen != null && i <= chosen
              : game.choices.contains(i),
          onTap: () {
            tickHaptic(context);
            game.choose(i);
          },
        ),
    ]);
  }
}

/// Karten neu verteilen: Karten antippen, dann den Spieler.
class _Deal extends StatelessWidget {
  const _Deal({required this.game, required this.question});

  final KroneController game;
  final core.KroneQuestion question;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, p) in question.players.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              SizedBox(
                width: 92,
                child: _Choice(
                  // Beim Hehler ist noch nichts verteilt.
                  text: question.ability == core.KroneAbility.fence && i == 0
                      ? 'Bleibt'
                      : game.nameOf(p),
                  selected: false,
                  onTap: game.choices.isEmpty
                      ? null
                      : () {
                          tickHaptic(context);
                          game.dealTo(i);
                        },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _CardChoices(
                  game: game,
                  width: 38,
                  cards: question.cards.indexed.where(
                    (e) => game.dealing[e.$1] == i,
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

/// Karten zum Antippen, jeweils mit ihrer Nummer in der Frage.
class _CardChoices extends StatelessWidget {
  const _CardChoices({
    required this.game,
    required this.cards,
    this.width = 50,
    this.enabled = true,
    this.printed = false,
  });

  /// Sie zeigen, was auf ihnen gedruckt ist, egal was gerade gilt.
  final bool printed;

  final KroneController game;
  final double width;

  /// Sonst gibt es sie nur anzusehen.
  final bool enabled;
  final Iterable<(int, core.Card)> cards;

  CardFigure? _figureOf(core.Card card) => printed
      ? KroneController.printedFigure(core.kroneAbilityOf(card)!)
      : game.figureOf(card);

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (i, c) in cards)
        Semantics(
          button: enabled,
          selected: game.choices.contains(i),
          label: [cardName(c), ?_figureOf(c)?.name].join(', '),
          child: GestureDetector(
            onTap: enabled
                ? () {
                    tickHaptic(context);
                    game.choose(i);
                  }
                : null,
            child: PlayingCard(
              card: c,
              width: width,
              selected: game.choices.contains(i),
              figure: _figureOf(c),
            ),
          ),
        ),
    ],
  );
}

/// Eine von vielen Karten: zuerst die Höhe, dann die Karte.
class _CardPicker extends StatefulWidget {
  const _CardPicker({
    super.key,
    required this.game,
    required this.question,
    this.byOwner = false,
    this.printed = false,
  });

  final bool printed;

  final KroneController game;
  final core.KroneQuestion question;

  /// Eigene Karten und die der anderen stehen getrennt.
  final bool byOwner;

  @override
  State<_CardPicker> createState() => _CardPickerState();
}

class _CardPickerState extends State<_CardPicker> {
  late core.Rank _rank = widget.byOwner
      ? widget.question.cards.first.rank
      : widget.question.cards.last.rank;

  @override
  Widget build(BuildContext context) {
    final cards = widget.question.cards;
    final present = {for (final c in cards) c.rank};
    final shown = cards.indexed.where((e) => e.$2.rank == _rank);
    bool isMine((int, core.Card) e) => widget.game.hand.contains(e.$2);
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 0,
          children: [
            for (final rank in core.Rank.values.where(present.contains))
              _Choice(
                text: rank.label,
                selected: rank == _rank,
                onTap: () {
                  tickHaptic(context);
                  setState(() => _rank = rank);
                },
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (widget.byOwner)
          for (final (title, some) in [
            ('Deine', shown.where(isMine)),
            ('Von den anderen', shown.where((e) => !isMine(e))),
          ])
            if (some.isNotEmpty) ...[
              Text(title, style: const TextStyle(fontSize: 15)),
              const SizedBox(height: 4),
              _CardChoices(game: widget.game, cards: some),
              const SizedBox(height: 10),
            ] else
              ...[]
        else
          _CardChoices(
            game: widget.game,
            cards: shown,
            printed: widget.printed,
          ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 40),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        backgroundColor: selected ? KomColors.brass : null,
        foregroundColor: selected ? KomColors.ink : KomColors.paper,
      ),
      onPressed: onTap,
      child: Text(text, textAlign: TextAlign.center, maxLines: 2),
    ),
  );
}

/// Dieselben Karten können Verschiedenes bedeuten: Was ist gemeint?
class KroneReadingPanel extends StatelessWidget {
  const KroneReadingPanel({super.key, required this.game});
  final KroneController game;

  /// [nameOf] weiß, welche Fähigkeit eine getauschte Karte jetzt hat.
  static String label(
    core.KronePlay play, [
    String Function(core.Card) nameOf = kroneCardName,
  ]) {
    final rank = rankName(play.rank);
    final what = play.size == 1 ? rank : '${play.size} × $rank';
    final shape = switch (play.copied) {
      final copied? when core.kroneAbilityOf(copied) != null => nameOf(copied),
      _ => null,
    };
    final mimicked = switch (play.mimicked) {
      null => null,
      final card => core.kroneAbilityOf(card)?.label,
    };
    return [
      shape == null ? what : '$what mit $shape',
      if (mimicked != null) 'Doppelgänger wie $mimicked',
      for (final item in play.items.toSet())
        [
          'mit ${nameOf(item)}',
          if (play.items.where((i) => i == item).length > 1) 'zweimal',
        ].join(' '),
      if (play.sense case final sense?) 'mit ${nameOf(sense)}',
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const PanelHeading('Wie legst du?'),
      const SizedBox(height: 10),
      for (final reading in game.readings)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () {
                thumpHaptic(context);
                game.playAs(reading);
              },
              child: Text(
                label(reading, game.nameOfCard),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
    ],
  );
}
