import 'package:card_core/card_core.dart' show tr;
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
    ? tr('Zwergenstatue', 'Dwarf statue')
    : question.ability?.label ??
          (question.isGift
              ? tr('Dein Tribut', 'Your tribute')
              : tr('Zwischenrunde', 'Interlude'));

/// Die Frage in einer Zeile.
String kroneAsk(
  core.KroneQuestion question,
  String Function(int player) nameOf,
) => switch (question.ability) {
  _ when question.isGift => [
    question.count == 1
        ? tr('Welche Karte', 'Which card')
        : tr(
            'Welche ${question.count} Karten',
            'Which ${question.count} cards',
          ),
    switch (question.ability) {
      core.KroneAbility.abyss ||
      core.KroneAbility.moonTemple => tr('legst du ab?', 'do you discard?'),
      core.KroneAbility.tyrant => tr('zeigst du?', 'do you show?'),
      _ => tr('gibst du?', 'do you give?'),
    },
  ].join(' '),
  null => tr('Was nutzt du?', 'What do you use?'),
  _ when kroneOpensPlace(question) => tr('Ort wechseln?', 'Change places?'),
  core.KroneAbility.huntress => tr('Wen überspringst du?', 'Who do you skip?'),
  core.KroneAbility.jailer => tr('Wen sperrst du?', 'Who do you lock?'),
  core.KroneAbility.collector => tr(
    'Wem gibst du den Zöllner?',
    'Who gets the toll collector?',
  ),
  core.KroneAbility.judge => tr(
    'Welche Karte verbietest du?',
    'Which card do you ban?',
  ),
  core.KroneAbility.thief => tr('Nimmst du eine Karte?', 'Do you take a card?'),
  core.KroneAbility.revenant => tr(
    'Was nimmst du zurück?',
    'What do you take back?',
  ),
  core.KroneAbility.fishmonger => tr(
    'Mit wem tauschst du?',
    'Who do you trade with?',
  ),
  core.KroneAbility.figurehead => tr(
    'Wehrst du das ab?',
    'Do you fend it off?',
  ),
  core.KroneAbility.breakwater => tr(
    'Welche Karten triffst du?',
    'Which cards do you hit?',
  ),
  core.KroneAbility.loadmaster => tr(
    'Was legst du ab?',
    'What do you discard?',
  ),
  core.KroneAbility.messageBottle => tr(
    'Wem schenkst du etwas?',
    'Who do you give something to?',
  ),
  core.KroneAbility.klabauter when question.ask == core.KroneAsk.player => tr(
    'Wer bekommt ihn?',
    'Who gets him?',
  ),
  core.KroneAbility.klabauter => tr(
    'Gibst du ihn weiter?',
    'Do you pass him on?',
  ),
  core.KroneAbility.kraken => tr('Was behältst du?', 'What do you keep?'),
  core.KroneAbility.maelstrom when question.ask == core.KroneAsk.order => tr(
    'Wer folgt dir?',
    'Who comes after you?',
  ),
  core.KroneAbility.maelstrom => tr('Wer bekommt was?', 'Who gets what?'),
  core.KroneAbility.siren => switch (question.ask) {
    core.KroneAsk.player => tr('Für wen spielst du?', 'Who do you play for?'),
    core.KroneAsk.play => tr(
      'Was legst du für ihn?',
      'What do you play for them?',
    ),
    _ => tr('Was sollen die Karten sein?', 'What should the cards be?'),
  },
  core.KroneAbility.vampire => tr('Ziehst du dich zurück?', 'Do you retreat?'),
  core.KroneAbility.curseWeaver when question.ask == core.KroneAsk.player => tr(
    'Wen verfluchst du?',
    'Who do you curse?',
  ),
  core.KroneAbility.curseWeaver || core.KroneAbility.warlock => tr(
    'Welcher Würfel sagt was?',
    'Which die says what?',
  ),
  core.KroneAbility.poltergeist => tr(
    'Wen trifft es zuerst?',
    'Who is hit first?',
  ),
  core.KroneAbility.necromancer when question.ask == core.KroneAsk.player => tr(
    'Von wem forderst du?',
    'Who do you demand from?',
  ),
  core.KroneAbility.necromancer => tr(
    'Was forderst du?',
    'What do you demand?',
  ),
  core.KroneAbility.willOWisp => tr(
    'Welche Höhe hat das Irrlicht?',
    "Which rank for the will-o'-the-wisp?",
  ),
  core.KroneAbility.ward => tr('Was soll er tun?', 'What should it do?'),
  core.KroneAbility.reaper => tr(
    'Was müssen sie ablegen?',
    'What must they discard?',
  ),
  core.KroneAbility.spy => tr(
    'Die Karten der anderen',
    'The cards of the others',
  ),
  core.KroneAbility.gambler => tr('Wen sperrst du?', 'Who do you lock?'),
  core.KroneAbility.shellGamer => tr(
    'Welche zwei tauschen?',
    'Which two swap?',
  ),
  core.KroneAbility.coiner => tr(
    'Welche Farbe zählt nicht?',
    "Which suit doesn't count?",
  ),
  core.KroneAbility.fence => tr('Wer bekommt was?', 'Who gets what?'),
  core.KroneAbility.graveRobber => tr(
    'Was holst du dir?',
    'What do you fetch?',
  ),
  core.KroneAbility.stringPuller => tr(
    'Bestimmst du mit?',
    'Do you take over?',
  ),
  core.KroneAbility.wingedShoes => tr(
    'Holst du dir den Stich?',
    'Do you claim the trick?',
  ),
  core.KroneAbility.snakeDagger => tr(
    'Sperrst du ${nameOf(question.to!)}?',
    'Do you lock ${nameOf(question.to!)}?',
  ),
  core.KroneAbility.cornucopia => tr(
    'Was nimmst du an?',
    'What do you accept?',
  ),
  core.KroneAbility.worldKey => tr(
    'Danach eine Nebenrunde?',
    'A side round afterwards?',
  ),
  core.KroneAbility.shackle => tr(
    'Welche Karte fesselst du?',
    'Which card do you shackle?',
  ),
  core.KroneAbility.goldenScepter => tr(
    'Welche Karte erhöhst du?',
    'Which card do you raise?',
  ),
  core.KroneAbility.lodestone when question.single.isEmpty => tr(
    'Wer zeigt eine andere?',
    'Who shows a different one?',
  ),
  core.KroneAbility.lodestone => tr('Was nimmst du?', 'What do you take?'),
  core.KroneAbility.runeShield => tr(
    'Verhinderst du das?',
    'Do you prevent it?',
  ),
  core.KroneAbility.banSeal => tr(
    'Welche Höhe verbietest du?',
    'Which rank do you ban?',
  ),
  core.KroneAbility.twinBlade when question.to != null => tr(
    'Was hat ${nameOf(question.to!)}?',
    'What does ${nameOf(question.to!)} have?',
  ),
  core.KroneAbility.twinBlade => tr(
    'Welche Karten nennst du?',
    'Which cards do you name?',
  ),
  core.KroneAbility.courier => tr(
    'Schickst du sie los?',
    'Do you send her off?',
  ),
  core.KroneAbility.cook => tr(
    'Was schenkst du ${nameOf(question.to!)}?',
    'What do you give ${nameOf(question.to!)}?',
  ),
  core.KroneAbility.treasury => tr('Hinein oder heraus?', 'In or out?'),
  core.KroneAbility.monastery => tr(
    'Welche Karte verstummt?',
    'Which card falls silent?',
  ),
  core.KroneAbility.postStation => tr('Karte nehmen?', 'Take a card?'),
  core.KroneAbility.tavern when question.optional => tr(
    'Neu würfeln?',
    'Roll again?',
  ),
  core.KroneAbility.tavern => tr('Was soll gelten?', 'What should apply?'),
  core.KroneAbility.schemer => tr('Welche Karte?', 'Which card?'),
  core.KroneAbility.scholar => tr('Beibringen?', 'Teach it?'),
  core.KroneAbility.masterBuilder when question.ask == core.KroneAsk.cards =>
    tr('Welchen Ort?', 'Which place?'),
  core.KroneAbility.masterBuilder => tr('Was tut er?', 'What does he do?'),
  _ when question.isSecret => tr('Verhinderst du das?', 'Do you prevent it?'),
  final ability when ability.isPirate => tr(
    'Schatz stehlen?',
    'Steal the treasure?',
  ),
  core.KroneAbility.captain when question.ask == core.KroneAsk.cards => tr(
    'Welcher Pirat kommt mit?',
    'Which pirate comes along?',
  ),
  core.KroneAbility.captain => tr('Schatz stehlen?', 'Steal the treasure?'),
  core.KroneAbility.dinghy when question.cause == null => tr(
    'Welchen Ort schließt du?',
    'Which place do you close?',
  ),
  core.KroneAbility.dinghy => tr(
    'Welcher Ort weicht?',
    'Which place gives way?',
  ),
  core.KroneAbility.navigator when question.ask == core.KroneAsk.option => tr(
    'Länger oder kürzer?',
    'Longer or shorter?',
  ),
  core.KroneAbility.navigator => tr(
    'Welche Karte steuerst du?',
    'Which card do you steer?',
  ),
  core.KroneAbility.mutineer => tr(
    'Auf welche Karte wartet er?',
    'Which card is he waiting for?',
  ),
  core.KroneAbility.seaDog => tr('Legst du ihn ab?', 'Do you discard him?'),
  core.KroneAbility.ricochet => tr(
    'Wendest du das ab?',
    'Do you turn it back?',
  ),
  core.KroneAbility.blackSpot => tr(
    'Vor wen legst du ihn?',
    'Who do you put it in front of?',
  ),
  core.KroneAbility.goldVein => tr('Legst du sie ab?', 'Do you discard it?'),
  core.KroneAbility.caveIn => tr(
    'Bringst du ihn zum Einsturz?',
    'Do you make it collapse?',
  ),
  core.KroneAbility.mineLift => tr(
    'Alles rückgängig machen?',
    'Undo everything?',
  ),
  core.KroneAbility.mineRescue => tr(
    'Welche Karte rettest du?',
    'Which card do you rescue?',
  ),
  core.KroneAbility.echo => tr('Wen trifft es?', 'Who is hit?'),
  core.KroneAbility.goldDwarf when question.cause != null => tr(
    'Noch einmal?',
    'Once more?',
  ),
  final ability when ability.isStatue => switch (question.ask) {
    core.KroneAsk.option when question.to != null => tr(
      'Welche Höhe von ${nameOf(question.to!)}?',
      'Which rank from ${nameOf(question.to!)}?',
    ),
    core.KroneAsk.option => tr('Was tut er?', 'What does he do?'),
    core.KroneAsk.player when question.count > 0 =>
      question.count == 1
          ? tr('Wer bekommt die letzte Runde?', 'Who gets the last round?')
          : tr(
              'Wer setzt aus? Noch ${question.count}',
              'Who sits out? ${question.count} left',
            ),
    core.KroneAsk.player => tr('Wen trifft es?', 'Who is hit?'),
    _ when question.to != null => tr('Was nimmst du?', 'What do you take?'),
    _ => tr('Welchen Zwerg beendest du?', 'Which dwarf do you end?'),
  },
  core.KroneAbility.blackCat => tr('Wen trifft sie?', 'Who does it hit?'),
  core.KroneAbility.midnight => tr(
    'Hältst du die Zeit an?',
    'Do you stop time?',
  ),
  core.KroneAbility.mindReader when question.ask == core.KroneAsk.cards => tr(
    'Was nimmst du?',
    'What do you take?',
  ),
  core.KroneAbility.mindReader => tr(
    'Liest du die Gedanken von ${nameOf(question.to!)}?',
    "Do you read ${nameOf(question.to!)}'s mind?",
  ),
  core.KroneAbility.secretSociety => tr(
    'Hinter welcher Karte steht er?',
    'Which card does it back?',
  ),
  core.KroneAbility.secretPassage => tr(
    'Welchen Ort von ${nameOf(question.to!)}?',
    'Which place of ${nameOf(question.to!)}?',
  ),
  core.KroneAbility.sphinx => tr('Was soll gelten?', 'What should apply?'),
  core.KroneAbility.privyCouncil when question.ask == core.KroneAsk.order => tr(
    'Wer folgt ${question.to == 0 ? 'dir' : nameOf(question.to!)}?',
    'Who follows ${question.to == 0 ? 'you' : nameOf(question.to!)}?',
  ),
  core.KroneAbility.privyCouncil => tr(
    'Erlaubst du das?',
    'Do you allow that?',
  ),
  core.KroneAbility.phantom => tr('Behältst du es?', 'Do you keep it?'),
  core.KroneAbility.nameless => tr('Behältst du das?', 'Do you keep that?'),
  core.KroneAbility.tallier => tr('Was bekommst du?', 'What do you get?'),
  core.KroneAbility.seer => tr(
    'Welche Karte willst du?',
    'Which card do you want?',
  ),
  core.KroneAbility.moonTemple when question.ask == core.KroneAsk.option => tr(
    'Länger oder kürzer?',
    'Longer or shorter?',
  ),
  core.KroneAbility.moonTemple => tr(
    'Welche Zeit änderst du?',
    'Which duration do you change?',
  ),
  core.KroneAbility.sunTemple when question.ask == core.KroneAsk.option => tr(
    'Welche Höhe von ${nameOf(question.to!)}?',
    'Which rank from ${nameOf(question.to!)}?',
  ),
  core.KroneAbility.sunTemple => tr(
    'Von wem forderst du?',
    'Who do you demand from?',
  ),
  core.KroneAbility.conqueror => tr(
    'Welche Fähigkeit eroberst du?',
    'Which ability do you conquer?',
  ),
  core.KroneAbility.tyrant when question.cards.isNotEmpty => tr(
    'Wohin damit?',
    'Where should it go?',
  ),
  core.KroneAbility.tyrant => tr(
    'Wer zeigt dir eine Karte?',
    'Who shows you a card?',
  ),
  core.KroneAbility.duelist => tr(
    'Legst du noch einmal?',
    'Do you play again?',
  ),
  core.KroneAbility.archmage => tr(
    'Was macht er nach?',
    'What does he imitate?',
  ),
  core.KroneAbility.minotaur => tr('Wen sperrst du?', 'Who do you lock?'),
  _ => tr('Nutzt du die Fähigkeit?', 'Do you use the ability?'),
};

/// Ob es darum geht, einen verdeckten Ort zu öffnen.
bool kroneOpensPlace(core.KroneQuestion question) =>
    (question.ability?.isPlace ?? false) &&
    question.ask == core.KroneAsk.option &&
    question.options.length == 1 &&
    question.options.single.length == 1;

/// Beschriftung der Tasten zum Ablehnen und Bestätigen.
(String, String) kroneAnswers(
  core.KroneQuestion question,
) => switch (question.ask) {
  core.KroneAsk.gift => (
    '',
    switch (question.ability) {
      core.KroneAbility.abyss ||
      core.KroneAbility.moonTemple => tr('Ablegen', 'Discard'),
      core.KroneAbility.tyrant => tr('Zeigen', 'Show'),
      _ => tr('Geben', 'Give'),
    },
  ),
  core.KroneAsk.play => (tr('Passen', 'Pass'), tr('Legen', 'Play')),
  core.KroneAsk.look => ('', tr('Weiter', 'Continue')),
  core.KroneAsk.pair => (tr('Nein', 'No'), tr('Tauschen', 'Swap')),
  core.KroneAsk.deal => (tr('Nein', 'No'), tr('Verteilen', 'Hand out')),
  core.KroneAsk.order => (tr('So lassen', 'Leave as is'), tr('Fertig', 'Done')),
  core.KroneAsk.discard => (tr('Nein', 'No'), tr('Ablegen', 'Discard')),
  _ when kroneOpensPlace(question) => (
    tr('Nein', 'No'),
    tr('Wechseln', 'Change'),
  ),
  _ when !question.optional => ('', tr('Fertig', 'Done')),
  _ => switch (question.ability) {
    core.KroneAbility.stringPuller => (
      tr('Nein', 'No'),
      tr('Lenken', 'Take over'),
    ),
    core.KroneAbility.runeShield => (
      tr('Nein', 'No'),
      tr('Verhindern', 'Prevent'),
    ),
    core.KroneAbility.cornucopia => (
      tr('Nichts', 'Nothing'),
      tr('Nehmen', 'Take'),
    ),
    core.KroneAbility.graveRobber => (tr('Nein', 'No'), tr('Nehmen', 'Take')),
    core.KroneAbility.lodestone when question.single.isEmpty => (
      tr('Passt', 'Fine'),
      tr('Andere', 'Different'),
    ),
    core.KroneAbility.lodestone => (
      tr('Nichts', 'Nothing'),
      tr('Nehmen', 'Take'),
    ),
    core.KroneAbility.twinBlade when question.to != null => (
      tr('Höchste', 'Highest'),
      tr('Nennen', 'Name'),
    ),
    core.KroneAbility.twinBlade => (tr('Nein', 'No'), tr('Nennen', 'Name')),
    core.KroneAbility.cook => (tr('Nichts', 'Nothing'), tr('Geben', 'Give')),
    core.KroneAbility.postStation => (tr('Nein', 'No'), tr('Nehmen', 'Take')),
    core.KroneAbility.treasury => (tr('Nein', 'No'), tr('Fertig', 'Done')),
    core.KroneAbility.scholar => (tr('Nein', 'No'), tr('Ja', 'Yes')),
    _ when question.isSecret => (tr('Nein', 'No'), tr('Verhindern', 'Prevent')),
    final ability? when ability.isPirate => (
      tr('Nein', 'No'),
      tr('Stehlen', 'Steal'),
    ),
    core.KroneAbility.captain => (tr('Nein', 'No'), tr('Nehmen', 'Take')),
    core.KroneAbility.mineRescue => (tr('Nein', 'No'), tr('Nehmen', 'Take')),
    core.KroneAbility.ricochet => (
      tr('Nein', 'No'),
      tr('Abwenden', 'Turn back'),
    ),
    core.KroneAbility.goldVein ||
    core.KroneAbility.caveIn ||
    core.KroneAbility.mineLift ||
    core.KroneAbility.seaDog => (tr('Nein', 'No'), tr('Ablegen', 'Discard')),
    core.KroneAbility.silverDwarf => (
      tr('Nichts', 'Nothing'),
      tr('Fertig', 'Done'),
    ),
    core.KroneAbility.ironDwarf => (
      tr('Aufhören', 'Stop'),
      tr('Sperren', 'Lock'),
    ),
    core.KroneAbility.midnight => (tr('Nein', 'No'), tr('Ablegen', 'Discard')),
    core.KroneAbility.mindReader when question.ask == core.KroneAsk.cards => (
      tr('Nichts', 'Nothing'),
      tr('Nehmen', 'Take'),
    ),
    core.KroneAbility.privyCouncil => (
      tr('Zulassen', 'Allow'),
      tr('Zurücknehmen', 'Take back'),
    ),
    core.KroneAbility.nameless => (
      tr('Behalten', 'Keep'),
      tr('Neu ziehen', 'Redraw'),
    ),
    core.KroneAbility.seer => (tr('Nein', 'No'), tr('Bestimmen', 'Choose')),
    core.KroneAbility.sunTemple => (tr('Nein', 'No'), tr('Fordern', 'Demand')),
    core.KroneAbility.conqueror => (tr('Nein', 'No'), tr('Erobern', 'Conquer')),
    core.KroneAbility.tyrant when question.cards.isNotEmpty => (
      tr('Ablegen', 'Discard'),
      tr('Geben', 'Give'),
    ),
    core.KroneAbility.tyrant => (
      tr('Aufhören', 'Stop'),
      tr('Auffordern', 'Demand'),
    ),
    core.KroneAbility.minotaur => (tr('Nein', 'No'), tr('Sperren', 'Lock')),
    _ => _usual(question),
  },
};

(String, String) _usual(core.KroneQuestion question) => switch (question.ask) {
  core.KroneAsk.option when question.options.length == 1 => (
    tr('Nein', 'No'),
    tr('Ja', 'Yes'),
  ),
  _ => (tr('Nein', 'No'), tr('Nutzen', 'Use')),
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
    null => tr(
      'Der Stich ist vorbei. Du darfst eins davon tun.',
      'The trick is over. You may do one of these.',
    ),
    _ when kroneOpensPlace(question) => _move(),
    core.KroneAbility.huntress => tr(
      'Alle bis zum gewählten Spieler setzen in diesem Stich und in der '
          'Runde darauf aus.',
      'Everyone up to the chosen player sits out in this trick and the '
          'round after it.',
    ),
    core.KroneAbility.jailer => tr(
      'Der Sechser-Würfel zeigt, wie viele Runden er aussetzt.',
      'The six-sided die shows how many rounds they sit out.',
    ),
    core.KroneAbility.collector =>
      question.limit == 1
          ? tr(
              'Du bekommst dafür seine höchste Karte.',
              'You get their highest card in return.',
            )
          : tr(
              'Du bekommst dafür seine zwei höchsten Karten.',
              'You get their two highest cards in return.',
            ),
    core.KroneAbility.judge => tr(
      'Der Achter-Würfel zeigt, wie viele Runden sie niemand legen darf.',
      'The eight-sided die shows for how many rounds nobody may play it.',
    ),
    core.KroneAbility.revenant when question.single.isNotEmpty => tr(
      'Den Wiedergänger, deine Könige und '
          '${question.limit == 1 ? 'eine Karte' : 'zwei Karten'} der anderen.',
      'The revenant, your kings and '
          '${question.limit == 1 ? 'one card' : 'two cards'} of the others.',
    ),
    core.KroneAbility.revenant => tr(
      'Er wurde gestochen, darf aber zurück.',
      'He was beaten but may still come back.',
    ),
    core.KroneAbility.thief => tr(
      'Du darfst ${question.limit == 1 ? 'eine Karte' : 'zwei Karten'} aus dem '
          'Stich nehmen.',
      'You may take ${question.limit == 1 ? 'one card' : 'two cards'} '
          'from the trick.',
    ),
    core.KroneAbility.fishmonger => tr(
      'Du gibst eine Karte her und bekommst eine höhere.',
      'You give away a card and get a higher one.',
    ),
    core.KroneAbility.figurehead => tr(
      '${question.cause!.label} von ${game.nameOf(question.to!)} trifft dich. '
          'Sie wehrt das ab und schützt dich noch ein paar Runden.',
      '${question.cause!.label} from ${game.nameOf(question.to!)} hits '
          'you. She fends it off and protects you for a few more rounds.',
    ),
    core.KroneAbility.breakwater => tr(
      'Bis zu ${question.limit} Karten verlieren ihre Fähigkeit.',
      'Up to ${question.limit} cards lose their ability.',
    ),
    core.KroneAbility.loadmaster when question.cards.isEmpty => tr(
      'Du legst nur ihn selbst ab.',
      'You only discard him himself.',
    ),
    core.KroneAbility.loadmaster => tr(
      'Bis zu zwei Karten oder beliebig viele einer Höhe.',
      'Up to two cards, or any number of one rank.',
    ),
    core.KroneAbility.messageBottle => tr(
      'Bis zu ${question.limit} Karten. Tippe Karten an, dann den Spieler, der '
          'sie bekommt.',
      'Up to ${question.limit} cards. Tap cards, then the player who '
          'gets them.',
    ),
    core.KroneAbility.klabauter when question.ask == core.KroneAsk.option => tr(
      'Dafür setzt du in dieser Runde aus. Danach suchst du aus, wer ihn '
          'bekommt.',
      'You sit out this round for it. Then you choose who gets him.',
    ),
    core.KroneAbility.klabauter => tr(
      'Nicht der, von dem du ihn hast.',
      'Not the player you got him from.',
    ),
    core.KroneAbility.kraken =>
      question.limit == 1
          ? tr(
              'Beide Karten von einem Spieler oder eine von jedem.',
              'Both cards from one player or one from each.',
            )
          : tr(
              'Alle Karten von einem Spieler oder bis zu zwei von jedem.',
              'All cards from one player or up to two from each.',
            ),
    core.KroneAbility.maelstrom when question.ask == core.KroneAsk.order => tr(
      'Tippe die anderen der Reihe nach an. Das gilt bis zum Ende der Runde.',
      'Tap the others in order. It lasts until the end of the round.',
    ),
    core.KroneAbility.maelstrom => tr(
      'Tippe Karten an, dann den Spieler, der sie bekommt.',
      'Tap cards, then the player who gets them.',
    ),
    core.KroneAbility.siren when question.ask == core.KroneAsk.player => tr(
      'Du siehst seine Karten und spielst für ihn '
          '${question.limit == 1 ? 'bis zum nächsten Stich' : 'zwei Stiche lang'}.',
      'You see their cards and play for them '
          '${question.limit == 1 ? 'until the next trick' : 'for two tricks'}.',
    ),
    core.KroneAbility.siren => tr(
      'Höchstens zwei Karten.',
      'Two cards at most.',
    ),
    core.KroneAbility.vampire => tr(
      'Du setzt zwei Stiche aus, danach ist die Vampirin ein Joker.',
      'You sit out two tricks, then the vampire is a joker.',
    ),
    core.KroneAbility.curseWeaver when question.ask == core.KroneAsk.player =>
      tr('Seine Karten werden niedriger.', 'Their cards become lower.'),
    core.KroneAbility.curseWeaver => tr(
      'So viel niedriger und so lange:',
      'This much lower and this long:',
    ),
    core.KroneAbility.warlock => tr(
      'So viel höher und so lange:',
      'This much higher and this long:',
    ),
    core.KroneAbility.poltergeist => tr(
      'Zwei Runden gesperrt, dann der Nächste. Du nur eine Runde.',
      'Locked for two rounds, then the next player. You only for one '
          'round.',
    ),
    core.KroneAbility.necromancer when question.ask == core.KroneAsk.player =>
      tr(
        'Hat er die Karte, bekommt er dafür den Totenbeschwörer.',
        'If they have the card, they get the necromancer in return.',
      ),
    core.KroneAbility.necromancer => tr(
      '${question.limit == 1 ? 'Eine Karte' : 'Bis zu zwei Karten'} '
          'von ${game.nameOf(question.to!)}. Was er wirklich hat, weißt du '
          'nicht.',
      '${question.limit == 1 ? 'One card' : 'Up to two cards'} from '
          '${game.nameOf(question.to!)}. You do not know what they really '
          'have.',
    ),
    core.KroneAbility.willOWisp => tr(
      'Wer in diesem Stich stechen kann, muss.',
      'Whoever can beat it in this trick has to.',
    ),
    core.KroneAbility.ward => tr(
      'Der Vierer-Würfel zeigt, wie viele Runden es gilt.',
      'The four-sided die shows for how many rounds it applies.',
    ),
    core.KroneAbility.reaper => tr(
      'Von jedem Spieler eine Karte.',
      'One card from each player.',
    ),
    core.KroneAbility.spy => '',
    core.KroneAbility.gambler => tr(
      'Der Würfel hat entschieden, wie lange.',
      'The die has decided how long.',
    ),
    core.KroneAbility.shellGamer => tr(
      'Zwei gleich hohe Karten, egal wer sie hat. Wähle zuerst die Höhe.',
      'Two cards of the same rank, no matter who has them. Choose the '
          'rank first.',
    ),
    core.KroneAbility.coiner => tr(
      'Bei den anderen zählen Karten dieser Farbe nicht mehr mit. Der '
          'Vierer-Würfel zeigt, wie viele Runden.',
      "The others' cards of this suit no longer count. The four-sided "
          'die shows for how many rounds.',
    ),
    core.KroneAbility.fence => tr(
      'Tippe Karten an, dann den Spieler, der sie bekommt. Was unter '
          '„Bleibt“ steht, geht an niemanden.',
      'Tap cards, then the player who gets them. What is listed under '
          '“Stays” goes to nobody.',
    ),
    core.KroneAbility.graveRobber => tr(
      '${question.limit == 1 ? 'Eine Karte' : 'Bis zu zwei Karten'} aus '
          'früheren Stichen.',
      '${question.limit == 1 ? 'One card' : 'Up to two cards'} from '
          'earlier tricks.',
    ),
    core.KroneAbility.stringPuller => tr(
      '${game.nameOf(question.to!)} nutzt gleich eine Fähigkeit. Du kannst '
          'einmal bestimmen, was sie tut.',
      '${game.nameOf(question.to!)} is about to use an ability. You can '
          'decide once what it does.',
    ),
    core.KroneAbility.wingedShoes => tr(
      'Deine Karten sind gestochen. Mit den Flügelschuhen gewinnst du den '
          'Stich trotzdem.',
      'Your cards have been beaten. With the winged shoes you win the '
          'trick anyway.',
    ),
    core.KroneAbility.snakeDagger => tr(
      'Du hast seine Karten gestochen. '
          '${question.options.length == 1 ? 'Mit dem Dolch sperrst du ihn für eine Runde.' : 'Der Dolch reicht noch für zweimal.'}',
      'You have beaten their cards. '
          '${question.options.length == 1 ? 'With the dagger you lock them for one round.' : 'The dagger is good for two more uses.'}',
    ),
    core.KroneAbility.cornucopia => tr(
      'Das schenken dir die anderen.',
      'This is what the others give you.',
    ),
    core.KroneAbility.worldKey => tr(
      'Nach diesem Stich spielst du einen zusätzlichen an, in dem nur du '
          'Fähigkeiten nutzt.',
      'After this trick you lead an extra one in which only you use '
          'abilities.',
    ),
    core.KroneAbility.shackle => tr(
      'Wer sie hat, darf einige Runden nur mit ihr legen.',
      'Whoever has it may only play together with it for some rounds.',
    ),
    core.KroneAbility.goldenScepter => tr(
      'Der Vierer-Würfel zeigt, um wie viel. Das gilt bis zum nächsten '
          'Austeilen.',
      'The four-sided die shows by how much. It lasts until the next '
          'deal.',
    ),
    core.KroneAbility.lodestone when question.single.isEmpty => tr(
      'Tippe an, was du nicht willst. Das geht bei jedem einmal.',
      'Tap what you do not want. This works once with each player.',
    ),
    core.KroneAbility.lodestone => tr(
      'Bis zu ${question.limit} Karten.',
      'Up to ${question.limit} cards.',
    ),
    core.KroneAbility.runeShield => [
      tr(
        '${game.nameOf(question.to!)} nutzt: ${question.cause!.label}',
        '${game.nameOf(question.to!)} uses: ${question.cause!.label}',
      ),
      if (question.players.firstOrNull case final target?)
        tr(
          'gegen ${target == game.human ? 'dich' : game.nameOf(target)}',
          'against ${target == game.human ? 'you' : game.nameOf(target)}',
        ),
    ].join(' '),
    core.KroneAbility.banSeal => tr(
      'Die anderen dürfen sie nicht ausspielen. Der Vierer-Würfel zeigt, wie '
          'viele Runden.',
      'The others may not play it. The four-sided die shows for how many '
          'rounds.',
    ),
    core.KroneAbility.twinBlade when question.to != null => tr(
      'Triffst du, legt ${game.nameOf(question.to!)} sie ab. Du kannst auch '
          'gleich die höchste Karte treffen.',
      'If you guess right, ${game.nameOf(question.to!)} discards it. You '
          'can also go straight for the highest card.',
    ),
    core.KroneAbility.twinBlade => tr(
      'Bis zu ${question.limit} Karten. Wer sie hat, legt sie ab. Danach '
          'raten die anderen, was du hast.',
      'Up to ${question.limit} cards. Whoever has them discards them. '
          'Then the others guess what you have.',
    ),
    core.KroneAbility.courier => tr(
      'Alles, was gerade für eine Zeit läuft, dauert nur noch halb so lange, '
          'auch deines.',
      'Everything that currently lasts for a time lasts only half as '
          'long, yours included.',
    ),
    core.KroneAbility.cook => tr(
      '${question.limit == 1 ? '' : 'Bis zu zwei Karten. '}Du musst nichts '
          'geben.',
      '${question.limit == 1 ? '' : 'Up to two cards. '}You do not have '
          'to give anything.',
    ),
    core.KroneAbility.treasury => [
      switch (question.limit) {
        0 => tr(
          'Sie ist voll. Heraus darf, was du willst.',
          'It is full. You can take out whatever you like.',
        ),
        1 => tr(
          'Eine Karte hinein, heraus so viele, wie du willst.',
          'One card in, as many out as you like.',
        ),
        final n => tr(
          'Bis zu $n Karten hinein, heraus so viele, wie du willst.',
          'Up to $n cards in, as many out as you like.',
        ),
      },
      if (_stored.isNotEmpty)
        tr(
          'Darin: ${KroneController.inWords(_stored)}.',
          'Inside: ${KroneController.inWords(_stored)}.',
        ),
    ].join(' '),
    core.KroneAbility.monastery => tr(
      'Sie hat in dieser Runde keine Fähigkeit.',
      'It has no ability in this round.',
    ),
    core.KroneAbility.postStation => tr(
      '${question.limit == 1 ? 'Eine Karte' : 'Bis zu zwei Karten'} aus dem '
          'Stich für deine Hand.',
      '${question.limit == 1 ? 'One card' : 'Up to two cards'} from the '
          'trick for your hand.',
    ),
    core.KroneAbility.tavern when question.optional => tr(
      'Du hast ${_tavern(question.options.single.last)}. Weil die Köchin schon '
          'da war, darfst du einmal neu würfeln.',
      'You have ${_tavern(question.options.single.last)}. Because the '
          'cook has already been here, you may roll again once.',
    ),
    core.KroneAbility.tavern => tr(
      'Du hast eine 3 und suchst dir aus, was in dieser Runde gilt.',
      'You have a 3 and choose what applies in this round.',
    ),
    core.KroneAbility.schemer => tr(
      '${question.limit == 1 ? '' : 'Bis zu zwei Karten, jede mit eigenem Wurf. '}'
          'Der Vierer-Würfel zeigt, um wie viel. Das gilt bis zum nächsten '
          'Austeilen.',
      '${question.limit == 1 ? '' : 'Up to two cards, each with its own roll. '}The '
          'four-sided die shows by how much. It lasts until the next deal.',
    ),
    core.KroneAbility.scholar => [
      tr(
        'Er lernt ${question.cause!.label}.',
        'He learns ${question.cause!.label}.',
      ),
      switch (question.options) {
        [[0]] => tr(
          'Du nutzt die Fähigkeit trotzdem auch selbst.',
          'You still use the ability yourself as well.',
        ),
        [[1]] => tr(
          'Du nutzt die Fähigkeit dann nicht selbst.',
          'You then do not use the ability yourself.',
        ),
        _ when question.limit > 1 => tr(
          'Zwei der vier, die er lernt, darfst du vorher auch nutzen.',
          'You may use two of the four he learns yourself first.',
        ),
        _ => tr(
          'Nur eine der beiden, die er lernt, darfst du vorher auch nutzen.',
          'You may use only one of the two he learns yourself first.',
        ),
      },
    ].join(' '),
    core.KroneAbility.masterBuilder when question.ask == core.KroneAsk.cards =>
      question.limit == 1
          ? tr('Du reißt ihn ab.', 'You tear it down.')
          : tr('Du reißt bis zu zwei ab.', 'You tear down up to two.'),
    core.KroneAbility.masterBuilder => switch (question.options) {
      [[1]] when game.mayDouble(question) => tr(
        'Du kannst bis zu zwei aktive Orte abreißen.',
        'You can tear down up to two active places.',
      ),
      [[1]] => tr(
        'Du kannst einen aktiven Ort abreißen.',
        'You can tear down an active place.',
      ),
      _ => _upgrade(),
    },
    _ when question.isSecret => tr(
      '${game.nameOf(question.to!)} nutzt: ${question.cause!.label}. Legst du '
          'eine Statue ab, passiert das nicht.',
      '${game.nameOf(question.to!)} uses: ${question.cause!.label}. If '
          'you discard a statue, that does not happen.',
    ),
    final ability when ability.isPirate => _plunder(
      tr(
        'Stiehlst du ihn, bleibt der Pirat vor dir liegen.',
        'If you steal it, the pirate stays in front of you.',
      ),
    ),
    core.KroneAbility.captain when question.ask == core.KroneAsk.cards => tr(
      'Er liegt danach vor dir und hilft dir mit dem Piratenschatz.',
      'They then lie in front of you and help you with the pirate '
          'treasure.',
    ),
    core.KroneAbility.captain => _plunder(
      tr(
        'Stiehlst du ihn, kommt ein Pirat mit, der vor einem Mitspieler liegt.',
        'If you steal it, a pirate lying in front of another player comes '
            'along.',
      ),
    ),
    core.KroneAbility.dinghy when question.cause == null => tr(
      'Die Schaluppe ist nicht mehr bei dir. Der Ort liegt dann verdeckt neben '
          'dem anderen.',
      'The sloop is no longer with you. The place then lies face down '
          'next to the other one.',
    ),
    core.KroneAbility.dinghy => tr(
      'Du öffnest: ${question.cause!.label}. Auch mit der Schaluppe gehen nur '
          'zwei Orte zugleich.',
      'You open: ${question.cause!.label}. Even with the sloop, only two '
          'places are possible at once.',
    ),
    core.KroneAbility.navigator when question.ask == core.KroneAsk.option => tr(
      '${game.nameOfCard(question.cards.single)} von '
          '${game.nameOf(question.owners.single)}.',
      '${game.whose(question.owners.single, first: true)} '
          '${game.nameOfCard(question.cards.single)}.',
    ),
    core.KroneAbility.navigator => tr(
      'Sie wirkt zwei Runden länger oder kürzer. Das suchst du danach aus.',
      'It lasts two rounds longer or shorter. You choose which '
          'afterwards.',
    ),
    core.KroneAbility.mutineer => tr(
      'Spielt jemand diese Karte aus, bestimmst du, was sie tut.',
      'When someone plays this card, you decide what it does.',
    ),
    core.KroneAbility.seaDog => [
      if (question.options.single.single == 0)
        tr('Gerade stört dich nichts.', 'Nothing bothers you right now.')
      else
        tr(
          'Gerade stört dich etwas von den anderen.',
          'Something from the others bothers you right now.',
        ),
      tr(
        'Legst du ihn ab, stört dich diese Runde lang nichts, was sie gerade '
            'bewirken.',
        'If you discard him, nothing they are currently causing bothers '
            'you for this round.',
      ),
    ].join(' '),
    core.KroneAbility.ricochet => tr(
      '${game.nameOf(question.to!)} nutzt: ${question.cause!.label}. Mit dem '
          'Querschläger trifft es ${game.nameOf(question.to!)} selbst.',
      '${game.nameOf(question.to!)} uses: ${question.cause!.label}. With '
          'the ricochet it hits ${game.nameOf(question.to!)} instead.',
    ),
    core.KroneAbility.blackSpot => tr(
      'Nach dem nächsten gewonnenen Stich ist der Spieler gesperrt, und du '
          'spielst an.',
      'After the next trick they win, the player is locked, and you lead.',
    ),
    core.KroneAbility.goldVein => tr(
      'Deine Karten sind dann drei Runden lang um '
          '${question.options.single.single} höher.',
      'Your cards are then ${question.options.single.single} higher for '
          'three rounds.',
    ),
    core.KroneAbility.caveIn => tr(
      '${game.nameOf(question.to!)} hat gerade Karten abgelegt. Jetzt kannst '
          'du alle anderen zwingen, ihre '
          '${game.mayDouble(question) ? 'zwei höchsten Karten' : 'höchste Karte'} '
          'abzulegen.',
      '${game.nameOf(question.to!)} has just discarded cards. Now you '
          'can force everyone else to discard their '
          '${game.mayDouble(question) ? 'two highest cards' : 'highest card'}.',
    ),
    core.KroneAbility.mineLift => tr(
      'Alles, was du in dieser Runde gelegt hast, kommt zurück auf deine '
          'Hand.',
      'Everything you have played in this round returns to your hand.',
    ),
    core.KroneAbility.mineRescue => tr(
      '${question.limit == 1 ? 'Eine Karte' : 'Bis zu zwei Karten'} aus den '
          'Stichen, in denen du gesperrt warst.',
      '${question.limit == 1 ? 'One card' : 'Up to two cards'} from the '
          'tricks in which you were locked.',
    ),
    core.KroneAbility.echo => tr(
      'Schädliche Fähigkeiten treffen den Spieler dann selbst. Der '
          'Vierer-Würfel zeigt, wie viele Runden.',
      'Harmful abilities then hit that player instead. The four-sided '
          'die shows for how many rounds.',
    ),
    core.KroneAbility.goldDwarf when question.cause != null => tr(
      'Mit dem Goldzwerg wirkt ${question.cause!.label} gleich ein zweites '
          'Mal.',
      'With the gold dwarf, ${question.cause!.label} takes effect a '
          'second time right away.',
    ),
    final ability when ability.isStatue => switch (question.ask) {
      core.KroneAsk.option when question.to != null => tr(
        'Von dieser Höhe siehst du zwei Karten. Jede Höhe geht nur bei einem '
            'Spieler.',
        'You see two cards of this rank. Each rank works with one player '
            'only.',
      ),
      core.KroneAsk.option => tr(
        '${_statue(ability)} Oder er beendet, was ein anderer Zwerg bewirkt.',
        '${_statue(ability)} Or he ends what another dwarf is causing.',
      ),
      core.KroneAsk.player when ability == core.KroneAbility.leadDwarf => tr(
        'Alle Karten sind bis zum nächsten Austeilen um '
            '${game.mayDouble(question) ? 'zwei' : 'eins'} niedriger, nur '
            'Joker nicht.',
        'All cards are ${game.mayDouble(question) ? 'two' : 'one'} lower '
            'until the next deal, except jokers.',
      ),
      core.KroneAsk.player => tr(
        'Du verteilst ${KroneController.rounds(question.count)} Sperre, eine '
            'nach der anderen.',
        'You hand out ${KroneController.rounds(question.count)} of lock, '
            'one after another.',
      ),
      _ when question.to != null => tr(
        '${question.limit == 1 ? 'Eine Karte' : 'Beide Karten'} von '
            '${game.nameOf(question.to!)} darfst du nehmen.',
        'You may take ${question.limit == 1 ? 'one card' : 'both cards'} '
            'from ${game.nameOf(question.to!)}.',
      ),
      _ => tr(
        'Was dieser Zwerg bewirkt, ist dann vorbei.',
        'What this dwarf is causing is then over.',
      ),
    },
    core.KroneAbility.blackCat => tr(
      'Seine Karten zählen dann als zwei weniger. Der Vierer-Würfel zeigt, wie '
          'viele Runden.',
      'Their cards then count as two fewer. The four-sided die shows for '
          'how many rounds.',
    ),
    core.KroneAbility.midnight => tr(
      '${KroneController.rounds(question.options.single.single)} lang vergeht '
          'dann keine Zeit. Was gerade läuft, dauert so viel länger.',
      'No time passes for '
          '${KroneController.rounds(question.options.single.single)}. '
          'Whatever is running lasts that much longer.',
    ),
    core.KroneAbility.mindReader when question.ask == core.KroneAsk.cards => tr(
      'Das sind die höchsten Karten. Eine davon darfst du nehmen.',
      'These are the highest cards. You may take one of them.',
    ),
    core.KroneAbility.mindReader => tr(
      'Du hast die Karten von ${game.nameOf(question.to!)} gestochen. Jetzt '
          'kannst du dir die zwei höchsten zeigen lassen und eine nehmen.',
      "You have beaten ${game.nameOf(question.to!)}'s cards. Now you can "
          'have the two highest shown to you and take one.',
    ),
    core.KroneAbility.secretSociety => tr(
      '${question.limit == 1 ? '' : 'Bis zu zwei Karten, jede mit eigenem Wurf. '}'
          'Wenn du sie legst, darf mehr zählen. Der Vierer-Würfel zeigt, wie '
          'viel.',
      '${question.limit == 1 ? '' : 'Up to two cards, each with its own roll. '}When '
          'you play it, it may count as more. The four-sided die shows how '
          'much.',
    ),
    core.KroneAbility.secretPassage => tr(
      'Diesen einen nutzt du, solange der Geheimgang offen ist.',
      'You use this one as long as the secret passage is open.',
    ),
    core.KroneAbility.sphinx => tr(
      'Du hast eine 4 und suchst dir aus, was dich in dieser Runde trifft.',
      'You have a 4 and choose what hits you in this round.',
    ),
    core.KroneAbility.privyCouncil when question.ask == core.KroneAsk.order =>
      tr(
        'Tippe die anderen der Reihe nach an. Das gilt nur für diesen Stich.',
        'Tap the others in order. It applies to this trick only.',
      ),
    core.KroneAbility.privyCouncil => tr(
      '${game.nameOf(question.to!)} will '
          '${question.options.single.last == 1 ? '' : '${question.options.single.last} × '}'
          '${rankName(core.Rank.values[question.options.single.first])} legen. '
          'Lässt du das zurücknehmen, ist der Geheimrat verbraucht.',
      '${game.nameOf(question.to!)} wants to play '
          '${question.options.single.last == 1 ? '' : '${question.options.single.last} × '}${rankName(core.Rank.values[question.options.single.first])}. '
          'If you make them take it back, the privy adviser is used up.',
    ),
    core.KroneAbility.phantom => tr(
      'Behältst du es, zeigt der Sechser-Würfel, wie lange höchstens.',
      'If you keep it, the six-sided die shows for how long at most.',
    ),
    core.KroneAbility.nameless => switch (_mask) {
      final mask => tr(
        'Bei dir ist er: ${mask.label}. ${mask.text}',
        'For you he is: ${mask.label}. ${mask.text}',
      ),
    },
    core.KroneAbility.tallier => switch (question.options.first.last) {
      final n => tr(
        'So viele Stiche hast du damit gewonnen'
            '${game.mayDouble(question) ? ', verdoppelt' : ''}: $n. Es gilt '
            '${KroneController.rounds(n)} lang.',
        'This is how many tricks you won with '
            'her${game.mayDouble(question) ? ', doubled' : ''}: $n. It lasts '
            'for ${KroneController.rounds(n)}.',
      ),
    },
    core.KroneAbility.seer => tr(
      '${question.limit == 1 ? '' : 'Bis zu zwei Karten. '}Du bekommst sie, '
          'sobald sie jemand ausspielt oder ablegt.',
      '${question.limit == 1 ? '' : 'Up to two cards. '}You get '
          '${question.limit == 1 ? 'it' : 'them'} as soon as someone plays '
          'or discards ${question.limit == 1 ? 'it' : 'them'}.',
    ),
    core.KroneAbility.moonTemple when question.ask == core.KroneAsk.option =>
      tr(
        '${game.nameOfCard(question.cards.single)} von '
            '${game.nameOf(question.owners.single)}.',
        '${game.whose(question.owners.single, first: true)} '
            '${game.nameOfCard(question.cards.single)}.',
      ),
    core.KroneAbility.moonTemple => tr(
      'Dafür legst du eine Karte ab Bube ab. Die Zeit ändert sich um eine '
          'Runde.',
      'You discard a card from jack upwards for it. The duration changes '
          'by one round.',
    ),
    core.KroneAbility.sunTemple when question.ask == core.KroneAsk.option => tr(
      'Hat ${game.nameOf(question.to!)} so eine Karte, bekommst du sie.',
      'If ${game.nameOf(question.to!)} has such a card, you get it.',
    ),
    core.KroneAbility.sunTemple => tr(
      'Danach nennst du eine Höhe bis 10.',
      'Then you name a rank up to 10.',
    ),
    core.KroneAbility.conqueror => tr(
      'Sie wirkt dann für dich statt für ${game.nameOf(question.to!)}.',
      'It then works for you instead of ${game.nameOf(question.to!)}.',
    ),
    core.KroneAbility.tyrant when question.cards.isNotEmpty => tr(
      'Diese Karte zeigt dir ${game.nameOf(question.to!)}. Du kannst sie auch '
          'ablegen lassen.',
      '${game.nameOf(question.to!)} shows you this card. You can also '
          'have it discarded.',
    ),
    core.KroneAbility.tyrant => tr(
      'Es muss eine mit Fähigkeit sein, aber welche, sucht der Spieler aus.',
      'It has to be one with an ability, but the player chooses which '
          'one.',
    ),
    core.KroneAbility.duelist when question.cards.isNotEmpty => tr(
      'Der Stich ist eigentlich vorbei. Legst du den Duellanten ab, bist du '
          'gleich noch einmal dran und darfst auch deine eigenen Karten '
          'stechen.',
      'The trick is actually over. If you discard the duelist, it is '
          'your turn again at once and you may even beat your own cards.',
    ),
    core.KroneAbility.duelist => tr(
      'Der Stich ist eigentlich vorbei. Mit dem Duellanten darfst du noch '
          'einmal stechen, auch deine eigenen Karten.',
      'The trick is actually over. With the duelist you may beat it once '
          'more, even your own cards.',
    ),
    core.KroneAbility.archmage => tr(
      'Was schon ausgespielt wurde, kann er nachmachen, jedes nur einmal.',
      'He can imitate whatever has already been played, each only once.',
    ),
    core.KroneAbility.minotaur => tr(
      'Für diese Runde. Jeden kannst du höchstens zweimal sperren.',
      'For this round. You can lock each player twice at most.',
    ),
    _ => '',
  };

  /// Die Karten stehen hier nur für ihre Fähigkeit.
  bool get _isBook => question.ability == core.KroneAbility.archmage;

  /// Was der Namenlose bei dem ist, der gefragt wird.
  core.KroneAbility get _mask =>
      core.KroneAbility.values[question.options.single.single];

  /// Was die Statue [ability] selbst kann.
  static String _statue(core.KroneAbility ability) => switch (ability) {
    core.KroneAbility.goldDwarf => tr(
      'Er bleibt vor dir liegen und lässt eine Fähigkeit zweimal wirken.',
      'He stays in front of you and makes one ability work twice.',
    ),
    core.KroneAbility.leadDwarf => tr(
      'Er macht die Karten eines Mitspielers bis zum Austeilen niedriger.',
      "He makes another player's cards lower until the next deal.",
    ),
    core.KroneAbility.silverDwarf => tr(
      'Er holt dir von jedem Mitspieler eine Karte einer Höhe, die du nennst.',
      'He gets you a card of a rank you name from each other player.',
    ),
    _ => tr(
      'Er verteilt so viele Runden Sperre, wie der Würfel zeigt.',
      'He hands out as many rounds of lock as the die shows.',
    ),
  };

  /// Was der Schatz bringt, den ein Pirat stehlen kann.
  String _plunder(String result) => [
    question.to == null
        ? tr(
            'Der Piratenschatz ist schon gespielt.',
            'The pirate treasure has already been played.',
          )
        : tr(
            'Den Piratenschatz hat ${game.nameOf(question.to!)}.',
            '${game.nameOf(question.to!)} has the pirate treasure.',
          ),
    result,
  ].join(' ');

  /// Was es bringt, den eigenen Ort auszubauen.
  String _upgrade() {
    final place = question.on == game.human ? game.unbuiltPlace : null;
    final ability = place == null ? null : game.situation.ownAbilityOf(place);
    return switch (ability) {
      core.KroneAbility.tiltyard => tr(
        'Ausgebaut stichst du auch mit Karten, die um eins niedriger sind.',
        'Extended, you also beat with cards that are one lower.',
      ),
      core.KroneAbility.fairyGrove => tr(
        'Ausgebaut stichst du auch mit zwei Karten weniger.',
        'Extended, you also beat with two cards fewer.',
      ),
      core.KroneAbility.cityWall => tr(
        'Ausgebaut müssen die anderen um drei höher sein.',
        'Extended, the others have to be three higher.',
      ),
      core.KroneAbility.barracks => tr(
        'Ausgebaut stichst du mit bis zu vier Karten mehr.',
        'Extended, you beat with up to four cards more.',
      ),
      core.KroneAbility.treasury => tr(
        'Ausgebaut passen vier Karten hinein.',
        'Extended, four cards fit in.',
      ),
      core.KroneAbility.postStation => tr(
        'Ausgebaut nimmst du nach jedem Stich bis zu zwei Karten.',
        'Extended, you take up to two cards after every trick.',
      ),
      core.KroneAbility.ladderShaft => tr(
        'Ausgebaut darfst du zwei solche Karten dazulegen.',
        'Extended, you may add two such cards.',
      ),
      core.KroneAbility.hotSpring => tr(
        'Ausgebaut dauert alles, was dir schadet, zwei Runden kürzer.',
        'Extended, everything that harms you lasts two rounds less.',
      ),
      final ability? => tr(
        'Ausgebaut: ${ability.label} wirkt jede Runde.',
        'Extended: ${ability.label} works every round.',
      ),
      null => tr(
        'Ausgebaut wirkt dein Ort stärker oder in jeder Runde.',
        'Extended, your place works more strongly or in every round.',
      ),
    };
  }

  /// Was aus dem jetzigen Ort wird, wenn man wechselt.
  String _move() {
    final next = question.ability!.label;
    if (question.on != game.human || game.hasRoom) {
      return tr(
        'Der aktive Ort ist dann: $next.',
        'The active place is then: $next.',
      );
    }
    if (game.openPlaces.length > 1) {
      return tr(
        'Welcher Ort für $next weicht, suchst du danach aus.',
        'You choose afterwards which place gives way to $next.',
      );
    }
    final old = game.openPlaces.single;
    final stays = game
        .laidBy(game.human)
        .any(
          (c) =>
              game.isClosed(c) &&
              game.situation.ownAbilityOf(c) == question.ability &&
              game.situation.rankOf(c) == game.situation.rankOf(old),
        );
    return tr(
      'Dein aktiver Ort ist dann: $next. '
          '${game.nameOfCard(old)} ${stays ? 'bleibt verdeckt liegen, weil beide gleich hoch sind' : 'legst du dafür ab'}.',
      'Your active place is then: $next. '
          '${stays ? '${game.nameOfCard(old)} stays face down because both have the same rank' : 'You discard ${game.nameOfCard(old)} for it'}.',
    );
  }

  List<String> get _stored => [
    for (final c in game.sortedHand)
      if (game.situation.stored.contains(c)) game.nameOfCard(c),
  ];

  static String _tavern(int roll) => switch (roll) {
    1 => tr('eine 1: Deine Karten sind höher', 'a 1: your cards are higher'),
    2 => tr(
      'eine 2: Deine Karten zählen mehrfach',
      'a 2: your cards count as more',
    ),
    3 => tr(
      'eine 3: Du suchst dir aus, was gilt',
      'a 3: you choose what applies',
    ),
    _ => tr(
      'eine 4: Deine Karten sind höher und zählen mehrfach',
      'a 4: your cards are higher and count as more',
    ),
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
    final count = question.count == 1 ? tr('eine', 'one') : '${question.count}';
    return [
      if (question.ability == null)
        tr(
          '${game.nameOf(to)} bekommt deine höchsten Karten.',
          '${game.nameOf(to)} gets your highest cards.',
        )
      else
        _reason(game.nameOf(to), many: many),
      if (question.need.isNotEmpty)
        tr(
          'Mindestens eine mit Fähigkeit muss dabei sein.',
          'At least one with an ability has to be included.',
        )
      else if (question.ability != null &&
          (question.cause != null ||
              question.ability != core.KroneAbility.collector))
        ''
      else if (sure.isEmpty)
        tr(
          'Wähle $count von den gleich hohen.',
          'Choose $count of those with the same rank.',
        )
      else
        tr(
          '${KroneController.inWords(sure)} ist dabei, wähle noch $count.',
          '${KroneController.inWords(sure)} '
              '${sure.length == 1 ? 'is' : 'are'} included, choose $count more.',
        ),
    ].join(' ').trim();
  }

  String _reason(String other, {required bool many}) =>
      switch (question.ability!) {
        _ when question.cause == core.KroneAbility.smuggler => tr(
          '$other fordert ${many ? 'zwei Karten' : 'eine Karte'}. Mit der '
              'Schmugglerin gibst du, was du willst, nur nichts Negatives.',
          '$other demands ${many ? 'two cards' : 'a card'}. With the '
              'smuggler you give whatever you like, just nothing negative.',
        ),
        core.KroneAbility.collector => tr(
          '$other schickt ihn dir und bekommt deine '
              '${many ? 'zwei höchsten Karten' : 'höchste Karte'}.',
          '$other sends him to you and gets your '
              '${many ? 'two highest cards' : 'highest card'}.',
        ),
        core.KroneAbility.fishmonger when question.on != question.player => tr(
          '$other bekommt sie.',
          '$other gets it.',
        ),
        core.KroneAbility.fishmonger when question.optional => '',
        core.KroneAbility.fishmonger => tr(
          'Der Tausch mit $other.',
          'The trade with $other.',
        ),
        core.KroneAbility.abyss => tr(
          'Der Abgrund von $other verschlingt sie. Es müssen Karten ab Bube '
              'sein.',
          "$other's abyss devours them. They have to be cards from jack "
              'upwards.',
        ),
        core.KroneAbility.moonTemple => tr(
          'Dafür ändert sich die Zeit.',
          'The duration changes in return.',
        ),
        core.KroneAbility.tyrant => tr(
          '$other bestimmt, ob du sie ablegst oder wer sie bekommt.',
          '$other decides whether you discard it or who gets it.',
        ),
        core.KroneAbility.mindReader => tr(
          '$other sieht deine zwei höchsten Karten und darf eine nehmen.',
          '$other sees your two highest cards and may take one.',
        ),
        core.KroneAbility.reaper => tr(
          '$other sieht deine zwei höchsten Karten, eine davon legst du ab.',
          '$other sees your two highest cards, one of them is discarded.',
        ),
        core.KroneAbility.maelstrom when question.to == question.player => tr(
          'Lege ${question.count} Karten vor dich. Du verteilst sie gleich mit '
              'den anderen neu.',
          'Put ${question.count} cards in front of you. You then deal them '
              'out again together with the others.',
        ),
        core.KroneAbility.maelstrom => tr(
          'Lege ${question.count} Karten ab Bube vor dich. $other verteilt sie '
              'gleich neu.',
          'Put ${question.count} cards from jack upwards in front of you. '
              '$other then deals them out again.',
        ),
        _ => tr('$other bekommt sie.', '$other gets them.'),
      };

  /// Auf eine Karte zeigt sie, was man sonst nicht wüsste.
  bool get _isDemand => question.isGift && question.to != null;

  @override
  Widget build(BuildContext context) {
    final foreign = question.on != game.human;
    final text = [
      _isDemand ? _demand(question.to!) : _hint(),
      if (game.mayDouble(question))
        tr(
          'Verdoppelt durch die Schwarzmagierin.',
          'Doubled by the dark sorceress.',
        ),
    ].join(' ').trim();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(kroneHeading(question)),
        if (foreign)
          Text(
            tr(
              'für ${game.nameOf(question.on)}',
              'for ${game.nameOf(question.on)}',
            ),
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
          ? tr('Andere ohne Fähigkeiten', 'Others without abilities')
          : tr('Ich vor Negativem sicher', 'I am safe from negatives'),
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
      option.single == 1
          ? tr('Höhere Karten', 'Higher cards')
          : tr('Mehr Karten', 'More cards'),
    core.KroneAbility.scholar =>
      option.single == 0
          ? tr('Nutzen und beibringen', 'Use and teach')
          : tr('Nur beibringen', 'Only teach'),
    core.KroneAbility.sphinx => switch (option.single) {
      1 => tr('Niedrigere Karten', 'Lower cards'),
      2 => tr('Zwei Karten weniger', 'Two cards fewer'),
      _ => tr('Keine Fähigkeiten', 'No abilities'),
    },
    core.KroneAbility.phantom =>
      option.single == 0
          ? tr('Behalten', 'Keep')
          : tr('Weitergeben', 'Pass on'),
    core.KroneAbility.tallier => switch (option) {
      [final up, 0, _] => tr('Um $up höher', '$up higher'),
      [0, final more, _] => tr('$more Karten mehr', '$more cards more'),
      [final up, final more, _] => tr(
        'Um $up höher, $more mehr',
        '$up higher, $more more',
      ),
      _ => '',
    },
    core.KroneAbility.sunTemple =>
      option.single < 0
          ? tr('Ab Bube', 'Jack or higher')
          : rankName(core.Rank.values[option.single]),
    core.KroneAbility.navigator || core.KroneAbility.moonTemple =>
      '${KroneController.rounds(option.single.abs())} '
          '${option.single < 0 ? tr('kürzer', 'shorter') : tr('länger', 'longer')}',
    core.KroneAbility.silverDwarf when question.to != null => rankName(
      core.Rank.values[option.single],
    ),
    final ability? when ability.isStatue =>
      option.single == 1
          ? tr('Anderen Zwerg beenden', 'End another dwarf')
          : _power(ability),
    core.KroneAbility.masterBuilder =>
      option.single == 0
          ? tr('Meinen Ort ausbauen', 'Extend my place')
          : tr('Einen Ort abreißen', 'Tear down a place'),
    _ => tr(
      'um ${option[0]}, ${KroneController.rounds(option[1])}',
      'by ${option[0]}, ${KroneController.rounds(option[1])}',
    ),
  };

  /// Die erste Fähigkeit einer Statue in zwei Worten.
  static String _power(core.KroneAbility statue) => switch (statue) {
    core.KroneAbility.goldDwarf => tr('Hinlegen', 'Put him down'),
    core.KroneAbility.leadDwarf => tr('Karten beschweren', 'Weigh cards down'),
    core.KroneAbility.silverDwarf => tr('Höhen nennen', 'Name ranks'),
    _ => tr('Sperren verteilen', 'Hand out locks'),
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
        _ when game.isClosed(question.cards[i]) => tr(
          'Wechseln zu ${game.nameOfCard(question.cards[i])}',
          'Change to ${game.nameOfCard(question.cards[i])}',
        ),
        (final own, final used) when own == used => own.label,
        (final own, final used) => tr(
          '${own.label} als ${used.label}',
          '${own.label} as ${used.label}',
        ),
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
                      ? tr('Bleibt', 'Stays')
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
            (tr('Deine', 'Yours'), shown.where(isMine)),
            (
              tr('Von den anderen', 'From the others'),
              shown.where((e) => !isMine(e)),
            ),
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
      shape == null ? what : tr('$what mit $shape', '$what with $shape'),
      if (mimicked != null)
        tr('Doppelgänger wie $mimicked', 'doppelganger as $mimicked'),
      for (final item in play.items.toSet())
        [
          tr('mit ${nameOf(item)}', 'with ${nameOf(item)}'),
          if (play.items.where((i) => i == item).length > 1)
            tr('zweimal', 'twice'),
        ].join(' '),
      if (play.sense case final sense?)
        tr('mit ${nameOf(sense)}', 'with ${nameOf(sense)}'),
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      PanelHeading(tr('Wie legst du?', 'How do you play?')),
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
