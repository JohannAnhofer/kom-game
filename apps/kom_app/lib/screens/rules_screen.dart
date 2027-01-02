import 'package:card_core/card_core.dart' show tr;
import 'package:kom_games/kom_games.dart';
import 'package:krone_core/krone_core.dart'
    show KroneAbility, kroneAbilityOf, kroneDeck, kronePackOf;
import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;
import 'package:schnapsen_core/schnapsen_core.dart'
    show Contract, ContractBidder, ContractSeats;
import 'package:tarock_core/tarock_core.dart' show TarockBonus, TarockContract;
import 'package:whist_core/whist_core.dart' show SoloCall;

import '../app_settings.dart';
import '../theme.dart';
import '../widgets/contract_table.dart' show contractHint;
import '../widgets/playing_card.dart' show cardName;
import '../widgets/tarock_table.dart' show tarockHint, tarockWorth;
import '../widgets/solo_table.dart' show soloHint, soloName;

/// Kurzfassung der Regeln von [game].
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key, required this.game});

  final GameKind game;

  static List<(String, String)> get _whist => [
    (
      tr('Ziel', 'Goal'),
      tr(
        'Vier Spieler bilden zwei Paare, Partner sitzen einander gegenüber. '
            'Gemeinsam wollt ihr mehr Stiche machen als die Gegner.',
        'Four players form two pairs, partners sit opposite each other. '
            'Together you want to take more tricks than your opponents.',
      ),
    ),
    (
      tr('Austeilen und Trumpf', 'Dealing and trumps'),
      tr(
        'Jeder bekommt 13 von 52 Karten, Joker gibt es nicht. Die letzte Karte '
            'wird offen gezeigt und gehört dem Geber. Ihre Farbe ist Trumpf. '
            'Nach jeder Runde gibt der linke Nachbar.',
        'Everyone gets 13 of 52 cards, there are no jokers. The last card '
            'is shown face up and belongs to the dealer. Its suit is trumps. '
            'After each round the deal passes to the left.',
      ),
    ),
    (
      tr('Kartenwerte', 'Card ranks'),
      tr(
        'Von niedrig nach hoch: 2, 3, 4, 5, 6, 7, 8, 9, 10, Bube, Dame, König, '
            'Ass.',
        'From low to high: 2, 3, 4, 5, 6, 7, 8, 9, 10, jack, queen, king, '
            'ace.',
      ),
    ),
    (
      tr('Ein Stich', 'A trick'),
      tr(
        'Links vom Geber wird angespielt. Reihum legt jeder eine Karte und muss '
            'die angespielte Farbe bedienen. Wer sie nicht hat, darf trumpfen '
            'oder eine beliebige Karte abwerfen. Der höchste Trumpf gewinnt, '
            'sonst die höchste Karte der angespielten Farbe. Wer den Stich '
            'macht, spielt den nächsten an.',
        'The player to the left of the dealer leads. In turn, everyone '
            'plays one card and has to follow the suit led. Whoever has none '
            'of it may trump or discard any card. The highest trump wins, '
            'otherwise the highest card of the suit led. Whoever wins the '
            'trick leads to the next one.',
      ),
    ),
    (
      tr('Punkte', 'Points'),
      tr(
        'Die Stiche der Partner zählen zusammen. Für jeden Stich über sechs '
            'bekommt das Paar einen Punkt. Wer zuerst die eingestellten Punkte '
            'erreicht (5, 7 oder 10), gewinnt die Partie.',
        "The partners' tricks are counted together. The pair gets one "
            'point for each trick above six. Whoever first reaches the chosen '
            'number of points (5, 7 or 10) wins the game.',
      ),
    ),
    (
      tr('Honneurs', 'Honours'),
      tr(
        'Auf Wunsch zählen auch die Honneurs: Ass, König, Dame und Bube in '
            'Trumpf. Hat ein Paar alle vier bekommen, sind das 4 Punkte, bei '
            'drei sind es 2. Es ist egal, wer sie gespielt oder gestochen hat. '
            'Zuerst zählen die Stiche: Ist die Partie damit gewonnen, bekommen '
            'die Gegner nichts mehr für Honneurs. Fehlt einem Paar vor der Runde '
            'nur noch ein Punkt, muss es ihn mit Stichen holen.',
        'If you like, honours count as well: ace, king, queen and jack of '
            'trumps. A pair that was dealt all four gets 4 points, for three '
            'it gets 2. It does not matter who played or beat them. Tricks are '
            'counted first: if they win the game, the opponents get nothing '
            'more for honours. If a pair needs only one more point before the '
            'round, it has to get it with tricks.',
      ),
    ),
    (
      tr('Robber', 'Rubber'),
      tr(
        'Auf Wunsch spielt ihr mehrere Partien hintereinander. Jede beginnt '
            'wieder bei null Punkten. Wer zuerst zwei Partien gewonnen hat, '
            'gewinnt den Robber. Nach zwei Siegen in Folge entfällt die dritte '
            'Partie.',
        'If you like, you play several games in a row. Each starts again '
            'at zero points. Whoever wins two games first wins the rubber. '
            'After two wins in a row, the third game is not played.',
      ),
    ),
  ];

  /// „Kreuz Dame, Pack 1“; manche Figuren gibt es in jeder Farbe.
  static String _cardOf(KroneAbility ability) {
    final cards = kroneDeck.where((c) => kroneAbilityOf(c) == ability).toList();
    final name = cards.length > 1
        ? tr('alle Buben', 'all jacks')
        : cardName(cards.single);
    return tr(
      '$name, Pack ${kronePackOf(cards.first)}',
      '$name, pack ${kronePackOf(cards.first)}',
    );
  }

  static List<(String, String)> get _krone => [
    (
      tr('Ziel', 'Goal'),
      tr(
        'Wer als Erster alle Karten los ist, wird König. Der Letzte mit Karten '
            'auf der Hand wird Verstoßener. Gespielt wird zu viert bis zu acht.',
        'Whoever gets rid of all cards first becomes king. The last player '
            'with cards in hand becomes the outcast. The game is for four to '
            'eight players.',
      ),
    ),
    (
      'Packs',
      tr(
        'Es gibt zehn Packs mit je 52 Karten und 3 Jokern. Ihr sucht aus, '
            'welche mitspielen. Alle Karten werden reihum verteilt, übrige '
            'bekommen die Ersten links vom Geber. In Pack 2 steckt die '
            'Startkarte.',
        'There are ten packs with 52 cards and 3 jokers each. You choose '
            'which ones are in the game. All cards are dealt in turn, any left '
            'over go to the first players to the left of the dealer. Pack 2 '
            'contains the start card.',
      ),
    ),
    (
      tr('Kartenwerte', 'Card ranks'),
      tr(
        'Von niedrig nach hoch: 3, 4, 5, 6, 7, 8, 9, 10, Bube, Dame, König, '
            'Ass, 2, Joker.',
        'From low to high: 3, 4, 5, 6, 7, 8, 9, 10, jack, queen, king, '
            'ace, 2, joker.',
      ),
    ),
    (
      tr('Wer beginnt?', 'Who starts?'),
      tr(
        'Die Startkarte ist die Pik-Dame aus Pack 2. Wer sie hat, legt sie ab '
            'und spielt an. Ist Pack 2 nicht dabei, würfeln alle mit einem '
            'zwanzigseitigen Würfel. Der höchste Wurf beginnt, bei Gleichstand '
            'würfeln die Besten noch einmal.',
        'The start card is the queen of spades from pack 2. Whoever has it '
            'discards it and leads. If pack 2 is not in the game, everyone '
            'rolls a twenty-sided die. The highest roll starts. If there is a '
            'tie, the best roll again.',
      ),
    ),
    (
      tr('Ein Stich', 'A trick'),
      tr(
        'Lege eine oder mehrere Karten gleicher Höhe. Danach ist reihum jeder '
            'genau einmal dran: Er legt gleich viele Karten einer höheren Höhe '
            'oder passt. Wer zuletzt gestochen hat, gewinnt den Stich und spielt '
            'neu an. Ist er schon fertig, spielt sein linker Nachbar an.',
        'Play one or more cards of the same rank. After that, everyone '
            'gets exactly one turn: they play the same number of cards of a '
            'higher rank or pass. Whoever beat the trick last wins it and '
            'leads again. If they are already finished, the player to their '
            'left leads.',
      ),
    ),
    (
      tr('Ränge und Punkte', 'Titles and points'),
      tr(
        'Der Erste wird König und bekommt 4 Punkte, der Zweite wird Prinz und '
            'bekommt 2. Der Vorletzte ist Hofnarr, der Letzte Verstoßener, beide '
            'gehen leer aus. Alle dazwischen sind Bürger mit 1 Punkt. Nach 3 bis '
            '5 Runden gewinnt, wer die meisten Punkte hat.',
        'The first player becomes king and gets 4 points, the second '
            'becomes prince and gets 2. The last but one is the jester, the '
            'last the outcast, and both get nothing. Everyone in between is a '
            'citizen with 1 point. After 3 to 5 rounds, whoever has the most '
            'points wins.',
      ),
    ),
    (
      tr('Tribut', 'Tribute'),
      tr(
        'Ab der zweiten Runde gibt der Verstoßene dem König seine 2 höchsten '
            'Karten, der Hofnarr dem Prinzen seine höchste. Sind mehrere gleich '
            'hoch, sucht sich aus, wer sie abgibt, welche er hergibt.',
        'From the second round on, the outcast gives the king their 2 '
            'highest cards, and the jester gives the prince their highest. If '
            'several cards are equally high, the player giving them away '
            'chooses which ones.',
      ),
    ),
    (
      tr('Almosen', 'Alms'),
      tr(
        'Dafür schenkt der König dem Verstoßenen alle seine Karten einer Höhe, '
            'die er selbst aussucht. Der Prinz macht dasselbe mit dem Hofnarren. '
            'Erst danach steht fest, wer beginnt.',
        'In return, the king gives the outcast all their cards of one '
            'rank, which the king chooses. The prince does the same with the '
            'jester. Only after that is it decided who starts.',
      ),
    ),
    (
      tr('Fähigkeiten', 'Abilities'),
      tr(
        'Bube, Dame, König und Joker zeigen in jedem Pack eine Figur. '
            'Ihre Fähigkeit darfst du nutzen, wenn du die Karte legst, du musst '
            'aber nicht. Negative wirken immer. Jede wirkt nur einmal, danach '
            'ist ihr Bild grau, ebenso, solange du sie nicht nutzen kannst. '
            'Halte eine Karte auf der Hand gedrückt, um ihre Regel zu lesen.',
        'Jack, queen, king and joker show a character in every pack. You '
            'may use its ability when you play the card, but you do not have '
            'to. Negative ones always take effect. Each works only once, after '
            'that its picture is grey, as it is while you cannot use it. Press '
            'and hold a card in your hand to read its rule.',
      ),
    ),
    (
      tr('Jägerin', 'Huntress'),
      tr(
        'Sie darfst du als Einzige legen, wenn jemand anderes dran ist, allein '
            'oder mit anderen Karten. Das geht, solange du im Stich noch nichts '
            'gelegt und nicht gepasst hast und nicht gesperrt bist. Stechen '
            'musst du trotzdem. Alle, die vor dir dran gewesen wären, sind '
            'übersprungen, weitere nicht. Die Computerspieler lassen dir dafür '
            'etwas mehr Zeit.',
        "She is the only card you may play when it is someone else's turn, "
            'alone or with other cards. This works as long as you have neither '
            'played nor passed in the trick and are not locked. You still have '
            'to beat the trick. Everyone who would have had a turn before you '
            'is skipped, but nobody else. The computer players give you a '
            'little more time for it.',
      ),
    ),
    (
      tr('Sperren', 'Locks'),
      tr(
        'Wer gesperrt ist, setzt aus, im Stich und in der Zwischenrunde. War '
            'er im laufenden Stich noch nicht dran, zählt dieser schon mit. '
            'Mehrere Sperren zählen nicht zusammen, es gilt die längste.',
        'Whoever is locked sits out, in the trick and in the interlude. If '
            'they had not had their turn yet in the current trick, it already '
            'counts. Several locks do not add up, the longest one applies.',
      ),
    ),
    (
      tr('Höher und niedriger', 'Higher and lower'),
      tr(
        'Manche Fähigkeiten machen alle Karten eines Spielers höher oder '
            'niedriger. Über dem Joker und unter der 3 geht es nicht weiter. '
            'Links unten am Tisch steht, was gerade auf dich wirkt.',
        'Some abilities make all cards of a player higher or lower. It '
            'never goes above the joker or below the 3. At the bottom left of '
            'the table you can see what is currently affecting you.',
      ),
    ),
    (
      tr('Zwischenrunde', 'Interlude'),
      tr(
        'Nach jedem Stich folgt eine Zwischenrunde für besondere Fähigkeiten, '
            'beginnend beim Gewinner. Die App fragt nur, wer etwas tun kann. '
            'Fordern darf nur, wer als Erster dran ist.',
        'After every trick there is an interlude for special abilities, '
            'starting with the winner. The app only asks players who can do '
            'something. Only the player whose turn is first may make demands.',
      ),
    ),
    (
      tr('Karten vor dir', 'Cards in front of you'),
      tr(
        'Manche Karten bleiben nach dem Ausspielen vor dir liegen und helfen dir '
            'später. Links unten steht, wie oft noch. Zauberspiegel und '
            'Kraftgürtel wählst du beim Legen, nach den anderen fragt die App. '
            'Hast du keine Karten mehr auf der Hand, nützen sie nichts mehr.',
        'Some cards stay in front of you after you play them and help you '
            'later. At the bottom left you can see how many uses are left. You '
            'choose magic mirror and strength belt when you play, the app asks '
            'you about the others. Once you have no cards left in your hand, '
            'they are of no more use.',
      ),
    ),
    (
      tr('Orte', 'Places'),
      tr(
        'Orte aus Pack 6, 8 und 10 bleiben nach dem Stich vor dir liegen. Der erste ist '
            'aktiv, jeder weitere liegt verdeckt daneben. In der Zwischenrunde '
            'darfst du einmal wechseln. Sind beide gleich hoch, wird der alte '
            'verdeckt, sonst kommt er weg. Dein Ort wirkt auch, wenn du gesperrt '
            'bist. Entfernen kann ihn nur der Baumeister.',
        'Places from packs 6, 8 and 10 stay in front of you after the '
            'trick. The first one is active, any further one lies face down '
            'next to it. In the interlude you may change once. If both have '
            'the same rank, the old one is turned face down, otherwise it is '
            'removed. Your place works even while you are locked. Only the '
            'master builder can remove it.',
      ),
    ),
    (
      tr('Piratenschatz und Piraten', 'Pirate treasure and pirates'),
      tr(
        'Der Schatz aus Pack 7 liegt immer offen vor dem, der ihn hat. Ausguck, '
            'Bootsmann, Kanonier und Ankerwache können ihn stehlen, sogar aus '
            'dem Stapel. Der Pirat bleibt dann vor dir liegen und macht den '
            'Schatz stärker, solange du ihn hast. Auch die Kapitänin stiehlt ihn '
            'und holt sich dazu einen Piraten, der vor jemand anderem liegt.',
        'The treasure from pack 7 always lies face up in front of the '
            'player who has it. Lookout, boatswain, gunner and anchor watch '
            'can steal it, even from the pile. The pirate then stays in front '
            'of you and makes the treasure stronger as long as you have it. '
            'The captain steals it, too, and also fetches a pirate that lies '
            'in front of someone else.',
      ),
    ),
    (
      tr('Ereignisse', 'Events'),
      tr(
        'Manche Karten aus Pack 8 wirken nicht, wenn du sie ausspielst, sondern '
            'wenn etwas geschieht, zum Beispiel wenn du einen Stich gewinnst. '
            'Hast du dann die passende Karte auf der Hand, fragt die App, ob du '
            'sie ablegen willst.',
        'Some cards from pack 8 have no effect when you play them, but '
            'when something happens, for example when you win a trick. If you '
            'hold the matching card at that moment, the app asks whether you '
            'want to discard it.',
      ),
    ),
    (
      tr('Zwergenstatuen', 'Dwarf statues'),
      tr(
        'Die vier Zwerge aus Pack 8 können beim Ausspielen entweder ihre eigene '
            'Fähigkeit nutzen oder beenden, was ein anderer Zwerg bewirkt. Hast '
            'du eine Statue auf der Hand, während jemand eine andere nutzt, '
            'kannst du sie ablegen und verhinderst das damit.',
        'When played, the four dwarves from pack 8 can either use their '
            'own ability or end what another dwarf is causing. If you hold a '
            'statue while someone uses another one, you can discard it to '
            'prevent that.',
      ),
    ),
    (
      tr('Zeit', 'Time'),
      tr(
        'Viele Fähigkeiten wirken einige Runden lang. Eine Runde vergeht mit '
            'jedem Stich und der Zwischenrunde danach. Mitternacht aus Pack 9 '
            'hält die Zeit für alle an: Was gerade läuft, dauert länger, auch '
            'Sperren.',
        'Many abilities last for several rounds. A round passes with each '
            'trick and the interlude after it. Midnight from pack 9 stops time '
            'for everyone: whatever is running lasts longer, locks included.',
      ),
    ),
    (
      tr('Der Namenlose', 'The nameless one'),
      tr(
        'Ist er dabei, zieht jeder vor dem ersten Stich heimlich die Fähigkeit '
            'eines anderen Jokers und darf einmal neu ziehen. Wer den Namenlosen '
            'hat, nutzt ihn mit seiner Fähigkeit. Danach würfeln alle um ihn, '
            'die ihn noch nicht hatten. So kann er mehrmals im Spiel sein, und '
            'jedes Mal kann er etwas anderes.',
        'If he is in the game, everyone secretly draws the ability of '
            'another joker before the first trick and may redraw once. Whoever '
            'has the nameless one uses him with their own ability. After that, '
            'everyone who has not had him yet rolls for him. So he can be in '
            'the game several times, and each time he can do something '
            'different.',
      ),
    ),
    (
      tr('Eingreifen', 'Stepping in'),
      tr(
        'Hat jemand den Runenschild, sagt die App jede Fähigkeit an, bevor sie '
            'wirkt. Wer ihn hat, kann sie drei Sekunden lang verhindern, mit der '
            'Taste oder einem Tipp auf die leuchtende Karte. Ein Ort bleibt '
            'dabei liegen und wirkt nur dieses eine Mal nicht. Wer ihn hat, '
            'verrät die App den anderen nicht.',
        'If someone has the rune shield, the app announces every ability '
            'before it takes effect. Whoever has it can prevent the ability '
            'for three seconds, with the button or by tapping the glowing '
            'card. A place stays on the table and just has no effect this one '
            'time. The app does not tell the others who has the shield.',
      ),
    ),
    (
      tr('Karten zurücknehmen', 'Taking cards back'),
      tr(
        'Wer keine Karten mehr auf der Hand hat, ist fertig und kann keine mehr '
            'bekommen, auch nicht durch eine Fähigkeit.',
        'Whoever has no cards left in their hand is finished and cannot '
            'get any more, not even through an ability.',
      ),
    ),
    for (final ability in KroneAbility.values)
      (
        '${ability.label} (${_cardOf(ability)})',
        '${ability.kindLabel}. ${ability.text}',
      ),
  ];

  static List<(String, String)> get _whistDuel => [
    (
      tr('Ziel', 'Goal'),
      tr(
        'Zu zweit hat jede Runde zwei Hälften. Zuerst kämpft ihr mit 13 Stichen '
            'um gute Karten vom Stapel. Erst die 13 Stiche danach zählen.',
        'With two players, each round has two halves. First you fight for '
            'good cards from the stock in 13 tricks. Only the 13 tricks after '
            'that count.',
      ),
    ),
    (
      tr('Austeilen und Trumpf', 'Dealing and trumps'),
      tr(
        'Jeder bekommt 13 von 52 Karten, Joker gibt es nicht. Die übrigen 26 '
            'bilden den Stapel. Seine oberste Karte wird aufgedeckt, ihre Farbe '
            'ist die ganze Runde Trumpf. Wer nicht gibt, spielt an. Gegeben '
            'wird abwechselnd.',
        'Everyone gets 13 of 52 cards, there are no jokers. The other 26 '
            'form the stock. Its top card is turned up, and its suit is trumps '
            'for the whole round. Whoever does not deal leads. The deal '
            'alternates.',
      ),
    ),
    (
      tr('Kartenwerte', 'Card ranks'),
      tr(
        'Von niedrig nach hoch: 2, 3, 4, 5, 6, 7, 8, 9, 10, Bube, Dame, König, '
            'Ass.',
        'From low to high: 2, 3, 4, 5, 6, 7, 8, 9, 10, jack, queen, king, '
            'ace.',
      ),
    ),
    (
      tr('Ein Stich', 'A trick'),
      tr(
        'Die angespielte Farbe muss bedient werden. Wer sie nicht hat, darf '
            'trumpfen oder eine beliebige Karte abwerfen. Der höhere Trumpf '
            'gewinnt, sonst die höhere Karte der angespielten Farbe. Wer den '
            'Stich macht, spielt den nächsten an.',
        'You have to follow the suit led. Whoever has none of it may trump '
            'or discard any card. The higher trump wins, otherwise the higher '
            'card of the suit led. Whoever wins the trick leads to the next '
            'one.',
      ),
    ),
    (
      tr('Mit Stapel', 'With the stock'),
      tr(
        'Wer den Stich macht, bekommt die offene Karte. Der andere zieht die '
            'verdeckte darunter und zeigt sie nicht her. Dann wird die nächste '
            'aufgedeckt. Liegt eine schlechte Karte offen, darf man den Stich '
            'ruhig verlieren: Die verdeckte ist vielleicht besser.',
        'Whoever wins the trick gets the face-up card. The other player '
            'draws the hidden one below it and does not show it. Then the next '
            'one is turned up. If a bad card is face up, you may well want to '
            'lose the trick: the hidden one may be better.',
      ),
    ),
    (
      tr('Ohne Stapel', 'Without the stock'),
      tr(
        'Ist der Stapel leer, hat jeder wieder 13 Karten, und ab jetzt zählen '
            'die Stiche. Wer sich gemerkt hat, was schon gespielt ist, kennt '
            'die Hand des anderen genau.',
        'Once the stock is empty, both players have 13 cards again, and '
            'from now on the tricks count. If you remember what has been '
            'played, you know the other hand exactly.',
      ),
    ),
    (
      tr('Punkte', 'Points'),
      tr(
        'Für jeden der letzten 13 Stiche über sechs gibt es einen Punkt. Wer '
            'zuerst die eingestellten Punkte erreicht (5, 7 oder 10), gewinnt '
            'die Partie.',
        'You get one point for each of the last 13 tricks above six. '
            'Whoever first reaches the chosen number of points (5, 7 or 10) '
            'wins the game.',
      ),
    ),
  ];

  static List<(String, String)> get _whistKnockout => [
    (
      tr('Ziel', 'Goal'),
      tr(
        'Jeder spielt für sich. Wer in einer Runde keinen Stich macht, fliegt '
            'raus. Wer als Letzter übrig bleibt, gewinnt.',
        'Everyone plays for themselves. Whoever takes no trick in a round '
            'is out. The last player left wins.',
      ),
    ),
    (
      tr('Runden', 'Rounds'),
      tr(
        'In der ersten Runde bekommt jeder 7 von 52 Karten, in jeder weiteren '
            'eine weniger. In der letzten hat jeder nur noch eine Karte, und '
            'dieser eine Stich entscheidet die Partie.',
        'In the first round everyone gets 7 of 52 cards, in each further '
            'round one fewer. In the last one everyone has only one card, and '
            'this single trick decides the game.',
      ),
    ),
    (
      tr('Trumpf', 'Trumps'),
      tr(
        'In der ersten Runde bestimmt eine aufgedeckte Karte den Trumpf. Danach '
            'wählt ihn, wer zuletzt die meisten Stiche hatte, und sieht dafür '
            'zuerst seine Karten an. Bei Gleichstand entscheidet das Los.',
        'In the first round a turned-up card decides trumps. After that, '
            'whoever took the most tricks last time chooses them and may look '
            'at their cards first. If there is a tie, a draw decides.',
      ),
    ),
    (
      tr('Kartenwerte', 'Card ranks'),
      tr(
        'Von niedrig nach hoch: 2, 3, 4, 5, 6, 7, 8, 9, 10, Bube, Dame, König, '
            'Ass.',
        'From low to high: 2, 3, 4, 5, 6, 7, 8, 9, 10, jack, queen, king, '
            'ace.',
      ),
    ),
    (
      tr('Ein Stich', 'A trick'),
      tr(
        'Links vom Geber wird angespielt. Die angespielte Farbe muss bedient '
            'werden. Wer sie nicht hat, darf trumpfen oder eine beliebige Karte '
            'abwerfen. Der höchste Trumpf gewinnt, sonst die höchste Karte der '
            'angespielten Farbe. Wer den Stich macht, spielt den nächsten an.',
        'The player to the left of the dealer leads. You have to follow '
            'the suit led. Whoever has none of it may trump or discard any '
            'card. The highest trump wins, otherwise the highest card of the '
            'suit led. Whoever wins the trick leads to the next one.',
      ),
    ),
    (
      tr('Gnadenkarte', "Dog's life"),
      tr(
        'Wer als Erster in der Partie ohne Stich bleibt, bekommt noch eine '
            'Chance: in der nächsten Runde eine einzige Karte. Trifft es dabei '
            'mehrere, bekommt jeder eine. Die Gnadenkarte darf man in jedem '
            'Stich legen oder aufheben, spätestens im letzten muss sie auf den '
            'Tisch. Macht sie einen Stich, ist man wieder voll dabei. Danach '
            'gibt es in der Partie keine Gnadenkarten mehr.',
        'The first player in the game to take no trick gets one more '
            'chance: a single card in the next round. If this happens to '
            "several players at once, each of them gets one. This dog's life "
            'card may be played in any trick or saved, but it has to be played '
            'in the last one at the latest. If it wins a trick, the player is '
            "fully back in the game. After that there are no more dog's lives "
            'in the game.',
      ),
    ),
  ];

  static List<(String, String)> get _whistSolo => [
    (
      tr('Ziel', 'Goal'),
      tr(
        'Vor jeder Runde wird angesagt, wer welches Spiel schafft. Wer am Ende '
            'die meisten Punkte hat, gewinnt. Du stellst ein, ob die Partie 4, 8 '
            'oder 12 Runden dauert.',
        'Before each round, players bid for the game they think they can '
            'make. Whoever has the most points in the end wins. You choose '
            'whether the game lasts 4, 8 or 12 rounds.',
      ),
    ),
    (
      tr('Austeilen und Trumpf', 'Dealing and trumps'),
      tr(
        'Jeder bekommt 13 von 52 Karten. Die letzte Karte wird aufgedeckt und '
            'gehört dem Geber. Ihre Farbe ist Trumpf, wenn das Spiel nichts '
            'anderes verlangt.',
        'Everyone gets 13 of 52 cards. The last card is turned up and '
            'belongs to the dealer. Its suit is trumps unless the game bid '
            'says otherwise.',
      ),
    ),
    (
      tr('Ansagen', 'Bidding'),
      tr(
        'Links vom Geber geht es los. Reihum sagt jeder ein höheres Spiel an '
            'oder passt. Wer gepasst hat, ist raus. Nur links vom Geber darf '
            'man danach noch bei einem Vorschlag mitgehen. Passen alle oder '
            'findet ein Vorschlag keinen Partner, wird neu gegeben, und die '
            'Runde zählt nicht mit.',
        'The player to the left of the dealer starts. In turn, everyone '
            'bids a higher game or passes. Whoever has passed is out of the '
            'bidding. Only the player to the left of the dealer may still '
            'accept a proposal afterwards. If everyone passes or a proposal '
            'finds no partner, the cards are dealt again and the round does '
            'not count.',
      ),
    ),
    for (final call in SoloCall.values)
      if (call != SoloCall.pass && call != SoloCall.cop)
        (
          '${soloName(call)}: ${call.units == 1 ? tr('1 Punkt', '1 point') : tr('${call.units} Punkte', '${call.units} points')}',
          soloHint(call),
        ),
    (
      tr('Kartenwerte', 'Card ranks'),
      tr(
        'Von niedrig nach hoch: 2, 3, 4, 5, 6, 7, 8, 9, 10, Bube, Dame, König, '
            'Ass.',
        'From low to high: 2, 3, 4, 5, 6, 7, 8, 9, 10, jack, queen, king, '
            'ace.',
      ),
    ),
    (
      tr('Ein Stich', 'A trick'),
      tr(
        'Links vom Geber wird angespielt, nur beim Schlemm vom Spieler selbst. '
            'Die angespielte Farbe muss bedient werden. Wer sie nicht hat, darf '
            'trumpfen oder eine beliebige Karte abwerfen. Wer den Stich macht, '
            'spielt den nächsten an. Steht das Ergebnis fest, ist die Runde '
            'vorbei.',
        'The player to the left of the dealer leads, only in a slam the '
            'declarer does. You have to follow the suit led. Whoever has none '
            'of it may trump or discard any card. Whoever wins the trick leads '
            'to the next one. Once the result is certain, the round is over.',
      ),
    ),
    (
      tr('Punkte', 'Points'),
      tr(
        'Wer allein spielt und gewinnt, bekommt die Punkte des Spiels von jedem '
            'der drei Gegner. Verliert er, zahlt er sie jedem. Beim Vorschlag '
            'bekommen oder zahlen beide Partner je einen Punkt. Stiche über das '
            'Ziel hinaus zählen nicht extra.',
        'Whoever plays alone and wins gets the points of the game from '
            'each of the three opponents. If they lose, they pay them to each. '
            'With a proposal, both partners get or pay one point each. Tricks '
            'beyond the goal do not count extra.',
      ),
    ),
  ];

  static List<(String, String)> get _tarock => [
    (
      tr('Ziel', 'Goal'),
      tr(
        'Gespielt wird Königrufen zu viert. In jeder Runde wird ausgemacht, '
            'wer welches Spiel spielt. Wer am Ende die meisten Punkte hat, '
            'gewinnt. Du stellst ein, ob die Partie 4, 8, 12 oder 16 Runden '
            'dauert.',
        'The game is Königrufen ("call the king") for four. In each round '
            'the players bid for who plays which game. Whoever has the most '
            'points in the end wins. You choose whether the game lasts 4, 8, '
            '12 or 16 rounds.',
      ),
    ),
    (
      tr('Die Karten', 'The cards'),
      tr(
        'Das Blatt hat 54 Karten: 22 Tarock und je acht in den vier Farben. '
            'Tarock sticht jede Farbe. Der niedrigste ist der Pagat (I), die '
            'höchsten sind der Mond (XXI) und der Sküs. Diese drei heißen '
            'Trull. In den Farben steht über dem Buben der Kavall, dann kommen '
            'Dame und König. Darunter zählt in Pik und Kreuz die 10 am meisten '
            'und die 7 am wenigsten, in Herz und Karo ist das Ass die höchste '
            'und die 4 die niedrigste.',
        'The deck has 54 cards: 22 tarocks and eight in each of the four '
            'suits. Tarocks beat every suit. The lowest is the Pagat (I), the '
            'highest are the Mond (XXI) and the Sküs. These three are called '
            'the Trull. In the suits, the cavalier ranks above the jack, '
            'followed by queen and king. Below them, in spades and clubs the '
            '10 is the highest and the 7 the lowest; in hearts and diamonds '
            'the ace is the highest and the 4 the lowest.',
      ),
    ),
    (
      tr('Kartenpunkte', 'Card points'),
      tr(
        'Trull und Könige zählen 5, Damen 4, Kavalle 3, Buben 2 und alle '
            'anderen 1. Gezählt wird in Dreiergruppen: Von je drei Karten '
            'werden zwei Punkte abgezogen. So kommen 70 Punkte zusammen. Zum '
            'Gewinnen braucht der Spieler mehr als die Hälfte, also 35 und '
            'zwei Drittel. Die App zählt für dich.',
        'Trull cards and kings count 5, queens 4, cavaliers 3, jacks 2 and '
            'all others 1. Cards are counted in threes: two points are taken '
            'off for every three cards. That makes 70 points in total. To win, '
            'the declarer needs more than half, which is 35 and two thirds. '
            'The app does the counting for you.',
      ),
    ),
    (
      tr('Austeilen und Bieten', 'Dealing and bidding'),
      tr(
        'Jeder bekommt zwölf Karten, sechs bleiben verdeckt im Talon. Gespielt '
            'wird gegen den Uhrzeigersinn. Rechts vom Geber sitzt die Vorhand. '
            'Der Spieler nach ihr beginnt zu bieten. Jeder sagt ein höheres '
            'Spiel an oder „Weiter“, und wer weiter gesagt hat, ist raus. Wer '
            'näher an der Vorhand sitzt, braucht nur gleich viel zu bieten. '
            'Passen alle anderen, sucht sich die Vorhand ein Spiel aus. Rufer, '
            'Trischaken und Sechserdreier gibt es nur so.',
        'Everyone gets twelve cards, and six stay face down in the talon. '
            'Play goes anticlockwise. The player to the right of the dealer is '
            'forehand. The player after forehand starts the bidding. Everyone '
            'bids a higher game or passes, and whoever has passed is out of '
            'the bidding. Whoever sits closer to forehand only needs to match '
            'the bid. If all others pass, forehand picks a game. Rufer, '
            'Trischaken and Sechserdreier can only be played this way.',
      ),
    ),
    for (final contract in TarockContract.values)
      (
        '${contract.label}: '
            '${contract == TarockContract.besserrufer
                ? tarockWorth(contract)
                : contract.value == 1
                ? tr('1 Punkt', '1 point')
                : tr('${contract.value} Punkte', '${contract.value} points')}',
        tarockHint(contract),
      ),
    (
      tr('Talon und Verlegen', 'Talon and discarding'),
      tr(
        'Bei Rufer, Besserrufer und Dreier wird der Talon in zwei Hälften '
            'aufgedeckt. Der Spieler nimmt eine davon und legt drei andere '
            'Karten verdeckt ab, die für ihn zählen. Die andere Hälfte gehört '
            'den Gegnern. Könige und Trull darf man nicht verlegen, andere '
            'Tarock nur, wenn die Farbkarten nicht reichen, und dann offen. '
            'Liegt beim Rufer der gerufene König im Talon, kann der Spieler '
            'aufgeben und jedem einen Punkt zahlen, beim Besserrufer drei, '
            'oder allein weiterspielen.',
        'In a Rufer, Besserrufer and Dreier the talon is turned up in two halves. The '
            'declarer takes one of them and puts three other cards away face '
            'down, which count for them. The other half belongs to the '
            'opponents. Kings and Trull cards cannot be put away, other '
            'tarocks only if there are not enough suit cards, and then face '
            'up. If the called king turns up in the talon of a Rufer, the '
            'declarer can give up and pay everyone one point, three in a '
            'Besserrufer, or go on playing alone.',
      ),
    ),
    (
      tr('Ansagen und Kontra', 'Announcements and Kontra'),
      tr(
        'Vor dem ersten Stich darf jeder der Reihe nach etwas ansagen, der '
            'Spieler beginnt. Sagen alle anderen nach der letzten Ansage '
            '„Weiter“, geht es los. Eine angesagte Prämie zählt doppelt, '
            'gelingt sie aber nicht, bekommen die anderen die Punkte. Ein '
            'angesagter Vogel bleibt auf der Hand, bis sein Stich kommt, und '
            'muss dann fallen, wenn es geht. Ansagen kann man ihn nur, wenn '
            'man ihn hat. Die Gegner können zum Spiel oder zu einer Ansage '
            'Kontra sagen (doppelt), die andere Seite darauf Rekontra '
            '(vierfach) und die Gegner noch einmal Subkontra (achtfach). Das '
            'gilt immer für die ganze Seite. Mit einer Ansage zeigt man, zu '
            'wem man gehört. Ein Gegner darf deshalb Prämien erst ansagen, '
            'wenn ihn alle kennen, zum Beispiel weil er Kontra gesagt hat. '
            'Beim Trischaken gibt es keine Ansagen, bei Piccolo und Bettler '
            'nur Kontra.',
        'Before the first trick everyone may announce something in turn, '
            'starting with the declarer. Once all others have passed after '
            'the last announcement, play begins. An announced bonus counts '
            'double, but if it fails, the others get the points. An announced '
            'bird stays in your hand until its trick comes and must then be '
            'played if possible. You can only announce a bird you hold. The '
            'opponents can say Kontra to the game or to an announcement '
            '(double), the other side can answer with Rekontra (four times), '
            'and the opponents once more with Subkontra (eight times). This '
            'always goes for the whole side. An announcement shows which side '
            'you are on. An opponent may therefore only announce bonuses once '
            'everyone knows them, for example because they said Kontra. In a '
            'Trischaken there are no announcements, in Piccolo and Bettler '
            'only Kontra.',
      ),
    ),
    (
      tr('Ein Stich', 'A trick'),
      tr(
        'Die Vorhand spielt den ersten Stich an, danach immer, wer den letzten '
            'gemacht hat. Die angespielte Farbe muss bedient werden. Wer sie '
            'nicht hat, muss Tarock spielen, und erst wer auch keines hat, '
            'legt eine beliebige Karte. Liegen Pagat, Mond und Sküs in einem '
            'Stich, gewinnt der Pagat (Kaiserstich). Beim Trischaken, Piccolo '
            'und Bettler muss man außerdem stechen, wenn man kann, und der '
            'Pagat darf erst als letztes Tarock fallen. Bei Piccolo und '
            'Bettler spielt der Spieler den ersten Stich an, und die Runde ist '
            'vorbei, sobald er einen Stich zu viel hat.',
        'Forehand leads to the first trick, after that whoever won the last '
            'one. You have to follow the suit led. Whoever has none of it must '
            'play a tarock, and only whoever has none of those either may play '
            "any card. If Pagat, Mond and Sküs meet in one trick, the Pagat "
            "wins (the emperor's trick). In Trischaken, Piccolo and Bettler "
            'you also have to beat the trick if you can, and the Pagat may '
            'only be played as your last tarock. In Piccolo and Bettler the '
            'declarer leads to the first trick, and the round is over as soon '
            'as they have taken one trick too many.',
      ),
    ),
    (
      tr('Prämien', 'Bonuses'),
      tr(
        'Trull und vier Könige (je ${TarockBonus.trull.value}) bekommt, wer '
            'alle davon in seinen Stichen hat. König ultimo '
            '(${TarockBonus.kingUltimo.value}): Der gerufene König fällt im '
            'letzten Stich, und die eigene Seite macht ihn. Vögel: Der Pagat '
            '(${TarockBonus.pagat.value}) macht den letzten Stich, der Uhu '
            '(II, ${TarockBonus.uhu.value}) den vorletzten, der Kakadu '
            '(III, ${TarockBonus.kakadu.value}) den drittletzten und der '
            'Quapil (IIII, ${TarockBonus.quapil.value}) den viertletzten. Geht '
            'es dort schief, bekommen die anderen die Punkte. Im Solorufer und '
            'Solodreier zählen Prämien doppelt. Wer alle Stiche macht '
            '(Valat), bekommt das Vierfache des Spiels dazu. Im Farbensolo '
            'gibt es nur den Valat, bei Trischaken, Piccolo und Bettler gar '
            'keine Prämien. Man bekommt sie auch, ohne sie anzusagen.',
        'Trull and four kings (${TarockBonus.trull.value} each) go to '
            'whoever has all of them in their tricks. King ultimo '
            '(${TarockBonus.kingUltimo.value}): the called king falls in the '
            'last trick and your own side wins it. Birds: the Pagat '
            '(${TarockBonus.pagat.value}) wins the last trick, the Uhu '
            '(II, ${TarockBonus.uhu.value}) the last but one, the Kakadu '
            '(III, ${TarockBonus.kakadu.value}) the third from last and the '
            'Quapil (IIII, ${TarockBonus.quapil.value}) the fourth from last. '
            'If it goes wrong there, the others get the points. In a '
            'Solorufer and Solodreier bonuses count double. Whoever takes all '
            'tricks (Valat) gets four times the game on top. In a Farbensolo '
            'only the Valat counts, and in Trischaken, Piccolo and Bettler '
            'there are no bonuses at all. You get them without announcing '
            'them, too.',
      ),
    ),
    (
      tr('Abrechnung', 'Scoring'),
      tr(
        'Zu zweit bekommt oder zahlt jeder Partner die Punkte einmal. Wer '
            'allein spielt, bekommt sie von jedem der drei Gegner oder zahlt '
            'sie jedem. Zuerst zählt das Spiel, mit Kontra mehrfach, dann '
            'kommen die Prämien dazu oder werden abgezogen.',
        'With a partner, each of the two gets or pays the points once. '
            'Whoever plays alone gets them from each of the three opponents '
            'or pays them to each. The game counts first, multiplied by any '
            'Kontra, then the bonuses are added or taken off.',
      ),
    ),
  ];

  static List<(String, String)> get _schnapsen => [
    (
      tr('Zu zweit: Ziel', 'Two players: goal'),
      tr(
        'Sammle in einer Runde als Erster 66 Augen und melde sie. Eine Partie '
            'geht bis 7 Punkte.',
        'Be the first to collect 66 card points in a round and claim them. '
            'A game goes up to 7 points.',
      ),
    ),
    (
      tr('Karten', 'Cards'),
      tr(
        'Gespielt wird mit 20 Karten. Von niedrig nach hoch mit ihren Augen: '
            'Bube 2, Dame 3, König 4, Zehner 10, Ass 11.',
        'The game is played with 20 cards. From low to high with their '
            'card points: jack 2, queen 3, king 4, ten 10, ace 11.',
      ),
    ),
    (
      tr('Austeilen', 'Dealing'),
      tr(
        'Jeder bekommt 5 Karten. Eine Karte wird aufgedeckt und bestimmt den '
            'Trumpf. Sie liegt unter dem Talon aus den übrigen Karten. Wer '
            'nicht gibt, spielt an. Gegeben wird abwechselnd.',
        'Everyone gets 5 cards. One card is turned up and decides trumps. '
            'It lies under the talon, which is made up of the remaining cards. '
            'Whoever does not deal leads. The deal alternates.',
      ),
    ),
    (
      tr('Ein Stich', 'A trick'),
      tr(
        'Solange der Talon offen ist, darfst du jede Karte legen. Der höhere '
            'Trumpf gewinnt, sonst die höhere Karte der angespielten Farbe. Wer '
            'den Stich macht, zieht zuerst nach und spielt den nächsten an.',
        'As long as the talon is open, you may play any card. The higher '
            'trump wins, otherwise the higher card of the suit led. Whoever '
            'wins the trick draws first and leads to the next one.',
      ),
    ),
    (
      tr('Farb- und Stichzwang', 'Following suit and beating'),
      tr(
        'Ist der Talon leer oder zugedreht, musst du die angespielte Farbe '
            'bedienen und dabei stechen, wenn du kannst. Hast du die Farbe '
            'nicht, musst du trumpfen. Geht auch das nicht, wirfst du eine '
            'beliebige Karte ab.',
        'Once the talon is empty or closed, you have to follow the suit '
            'led and beat the card if you can. If you do not have the suit, '
            'you have to trump. If that is not possible either, you discard '
            'any card.',
      ),
    ),
    (
      tr('66 melden', 'Claiming 66'),
      tr(
        'Zähl selbst mit, das Spiel zeigt die Augen erst nach der Runde. Glaubst '
            'du, 66 zu haben, tippe beim Anspielen auf „66“. Erreichst du sie '
            'mit einem Zwanziger oder Vierziger, melde sie gleich beim Ansagen, '
            'dann ist die Runde aus, ohne dass der Gegner noch stechen kann. '
            'Hast du dich verzählt, bekommt der Gegner '
            '2 Punkte, ohne Stich 3. Meldet sich niemand, läuft die Runde bis '
            'zum letzten Stich.',
        'Keep count yourself, the game only shows the card points after '
            'the round. If you think you have 66, tap “66” when it is your '
            'turn to lead. If you reach them with a twenty or a forty, claim '
            'them right when you declare it, then the round ends before the '
            'opponent can beat the card. If you have miscounted, the opponent '
            'gets 2 points, or 3 if they have no trick. If nobody claims, the '
            'round goes on until the last trick.',
      ),
    ),
    (
      tr('Stiche ansehen', 'Viewing tricks'),
      tr(
        'Tippe rechts unten auf „Stiche“, um alle deine Stiche noch einmal '
            'anzusehen. Vom Gegner ist nur der erste einsehbar, alle weiteren '
            'liegen verdeckt.',
        'Tap “Tricks” at the bottom right to look at all your tricks '
            "again. Of the opponent's tricks you can only see the first one, "
            'all others are face down.',
      ),
    ),
    (
      tr('20 und 40', '20 and 40'),
      tr(
        'Hast du beim Anspielen König und Dame einer Farbe, sagst du sie an, '
            'indem du eine der beiden ausspielst: 20 Augen, in Trumpf 40. Alle '
            'am Tisch sehen dabei das Paar, die zweite Karte bleibt auf deiner '
            'Hand. Die Augen zählen, sobald du einen Stich hast.',
        'If you hold the king and queen of a suit when leading, you '
            'declare them by playing one of the two: 20 card points, or 40 in '
            'trumps. Everyone at the table sees the pair, the second card '
            'stays in your hand. The card points count as soon as you have a '
            'trick.',
      ),
    ),
    (
      tr('Trumpfbube tauschen', 'Swapping the jack of trumps'),
      tr(
        'Mit dem Trumpfbuben kannst du dir vor dem Anspielen die offene '
            'Trumpfkarte holen, solange der Talon offen ist.',
        'With the jack of trumps you can take the face-up trump card '
            'before you lead, as long as the talon is open.',
      ),
    ),
    (
      tr('Zudrehen', 'Closing'),
      tr(
        'Glaubst du, 66 Augen ohne Nachziehen zu schaffen, drehst du vor dem '
            'Anspielen den Talon zu. Die offene Trumpfkarte kommt verdeckt '
            'darauf. Dann zieht niemand mehr, und es gilt Farb- und '
            'Stichzwang, als wäre der Talon leer. Schaffst du es nicht, bekommt der Gegner 2 Punkte, '
            'oder 3, wenn er beim Zudrehen noch keinen Stich hatte. Liegt nur '
            'noch eine verdeckte Karte im Talon, geht Zudrehen nicht mehr.',
        'If you think you can reach 66 card points without drawing, you '
            'close the talon before you lead. The face-up trump card is put on '
            'it face down. After that nobody draws any more, and you have to '
            'follow suit and beat as if the talon were empty. If you do not '
            'make it, the opponent gets 2 points, or 3 if they had no trick '
            'when you closed. If only one hidden card is left in the talon, '
            'you can no longer close it.',
      ),
    ),
    (
      tr('Punkte', 'Points'),
      tr(
        'Wer zu Recht 66 meldet, bekommt 1 Punkt. Hat der Gegner weniger als 33 '
            'Augen, sind es 2, ohne Stich 3. Nach dem Zudrehen zählt, was der '
            'Gegner in diesem Moment hatte. Meldet sich niemand, gewinnt der '
            'letzte Stich: 1 Punkt, oder mit 66 Augen so viel wie gemeldet.',
        'Whoever rightly claims 66 gets 1 point. If the opponent has fewer '
            'than 33 card points it is 2, without a trick 3. After closing, '
            'what the opponent had at that moment counts. If nobody claims, '
            'the last trick wins: 1 point, or with 66 card points as many as '
            'for a claim.',
      ),
    ),
    (
      'Bummerl',
      tr(
        'Wer die Partie verliert, bekommt ein Bummerl, ohne einen einzigen '
            'Punkt gleich zwei.',
        'Whoever loses the game gets a bummerl, or two at once if they did '
            'not score a single point.',
      ),
    ),
    (
      tr('Zu dritt: Ablauf', 'Three players: how it works'),
      tr(
        'Einer spielt allein gegen die beiden anderen. Links vom Geber sitzt '
            'der Rufer. Er bestimmt aus seinen ersten drei Karten den Trumpf '
            'oder schlägt auf: Dann entscheidet seine vierte Karte und liegt '
            'offen, bis ausgespielt wird. Danach hat jeder sechs Karten, und '
            'zwei liegen im Talon.',
        'One player plays alone against the other two. The caller sits to '
            'the left of the dealer. They name trumps from their first three '
            'cards or turn up: then their fourth card decides and stays face '
            'up until the first card is led. After that everyone has six '
            'cards, and two lie in the talon.',
      ),
    ),
    (
      tr('Zu dritt: Ansagen', 'Three players: bidding'),
      tr(
        'Reihum sagt jeder ein Spiel an oder „weiter“. Jede Ansage muss mehr '
            'wert sein als die letzte. Wer weiter oder das normale Spiel gesagt '
            'hat, darf in dieser Runde nichts mehr ansagen. Sagen alle anderen '
            'weiter, gilt die letzte Ansage. Sagt niemand etwas an, spielt der Rufer allein ein normales Spiel.',
        'In turn, everyone bids a game or passes. Each bid has to be worth '
            'more than the last one. Whoever has passed or bid the normal game '
            'may not bid again in this round. If all others pass, the last bid '
            'stands. If nobody bids, the caller plays a normal game alone.',
      ),
    ),
    (
      tr('Zu dritt: Ohne Talon', 'Three players: without talon'),
      tr(
        'Jedes Spiel lässt sich auch von der Hand ansagen. Dann bleibt der Talon '
            'liegen, und das Spiel ist einen Punkt mehr wert. Es überbietet '
            'damit auch dasselbe Spiel mit Talon. Das normale Spiel sagt so nur '
            'der Rufer an.',
        'Every game can also be bid from the hand. Then the talon stays '
            'untouched, and the game is worth one point more. That way it also '
            'outbids the same game with the talon. Only the caller can bid the '
            'normal game like this.',
      ),
    ),
    (
      tr('Zu dritt: Talon', 'Three players: talon'),
      tr(
        'Sonst nimmt der Alleinspieler die zwei Karten aus dem Talon und legt '
            'zwei beliebige ab. Abgelegte Karten zählen für niemanden.',
        'Otherwise the declarer takes the two cards from the talon and '
            'discards any two. Discarded cards count for nobody.',
      ),
    ),
    (
      tr('Zu dritt: Erhöhen', 'Three players: raising'),
      tr(
        'Wer ein Spiel angesagt und den Talon genommen hat, darf vor dem '
            'Ablegen noch auf ein höheres gehen, zum Beispiel vom Bettler auf '
            'den Gang. Vom normalen Spiel aus geht das nicht. Überbieten kann '
            'das niemand mehr, spritzen schon.',
        'Whoever has bid a game and taken the talon may still raise to a '
            'higher one before discarding, for example from Bettler to Gang. '
            'This is not possible from the normal game. Nobody can outbid it '
            'any more, but they can double it.',
      ),
    ),
    (
      tr('Zu dritt: Spritzen', 'Three players: doubling'),
      tr(
        'Vor dem ersten Ausspielen dürfen die Gegner spritzen (Kontra): Das Spiel '
            'zählt dann doppelt. Der Alleinspieler darf darauf zurückspritzen '
            '(Re), dann zählt es vierfach.',
        'Before the first card is played, the opponents may double '
            '(Kontra): the game then counts twice. The declarer may then '
            'redouble (Re), and it counts four times.',
      ),
    ),
    (
      tr('Zu dritt: Ausspielen', 'Three players: playing'),
      tr(
        'Farb- und Stichzwang gelten vom ersten Stich an. Du musst auch '
            'übertrumpfen, wenn du kannst. In Spielen mit Trumpf spielt der '
            'Rufer an, ohne Trumpf der Alleinspieler.',
        'You have to follow suit and beat from the first trick on. You '
            'also have to overtrump if you can. In games with trumps the '
            'caller leads, without trumps the declarer.',
      ),
    ),
    (tr('Zu dritt: 66 melden', 'Three players: claiming 66'), _claiming),
    (tr('Zu dritt: Aufgelegt', 'Three players: laying down'), _layingDown),
    (
      tr('Zu dritt: Die Spiele', 'Three players: the games'),
      _contracts(
        ContractSeats.three,
        tr('Nur für den Rufer.', 'Only for the caller.'),
      ),
    ),
    (
      tr('Zu dritt: Punkte', 'Three players: points'),
      tr(
        'Schafft der Alleinspieler sein Spiel, bekommt er die Punkte. Schafft '
            'er es nicht, bekommt sie jeder seiner beiden Gegner. Die Partie '
            'geht bis 24 Punkte.',
        'If the declarer makes their game, they get the points. If not, '
            'each of the two opponents gets them. The game goes up to 24 '
            'points.',
      ),
    ),
    (
      tr('Zu viert: Ablauf', 'Four players: how it works'),
      tr(
        'Zwei Paare spielen gegeneinander, Partner sitzen sich gegenüber. Jeder '
            'hat fünf Karten, einen Talon gibt es nicht. Links vom Geber sitzt '
            'der Rufer und bestimmt wie zu dritt den Trumpf. Danach wird reihum '
            'angesagt; wer weiter sagt, darf in dieser Runde nichts mehr '
            'ansagen. Ohne Ansage spielen Rufer und Partner ein normales Spiel.',
        'Two pairs play against each other, partners sit opposite each '
            'other. Everyone has five cards, there is no talon. The caller '
            'sits to the left of the dealer and names trumps as with three '
            'players. After that, everyone bids in turn; whoever passes may '
            'not bid again in this round. Without a bid, the caller and their '
            'partner play a normal game.',
      ),
    ),
    (
      tr('Zu viert: Der Partner', 'Four players: the partner'),
      tr(
        'Im normalen Spiel zählen die Stiche beider Partner zusammen. Eine '
            'Ansage muss man allein schaffen: Auch ein Stich des Partners '
            'verdirbt Schnapser, Gang und die anderen Spiele. Beim Bettler '
            'setzt der Partner aus.',
        'In the normal game the tricks of both partners are counted '
            'together. A bid has to be made alone: even a trick by the partner '
            'ruins Schnapser, Gang and the other games. In a Bettler the '
            'partner sits out.',
      ),
    ),
    (
      tr('Zu viert: Spritzen', 'Four players: doubling'),
      tr(
        'Vor dem ersten Ausspielen dürfen die Gegner spritzen (Kontra): Das Spiel '
            'zählt dann doppelt. Der Spieler oder sein Partner darf darauf '
            'zurückspritzen (Re), dann zählt es vierfach. Beim Bettler darf das '
            'nur der Spieler selbst.',
        'Before the first card is played, the opponents may double '
            '(Kontra): the game then counts twice. The declarer or their '
            'partner may then redouble (Re), and it counts four times. In a '
            'Bettler only the declarer may do so.',
      ),
    ),
    (tr('Zu viert: 66 melden', 'Four players: claiming 66'), _claiming),
    (
      tr('Zu viert: Aufgelegt', 'Four players: laying down'),
      tr(
        '$_layingDown Dein Partner hilft dir dabei, so gut er kann.',
        '$_layingDown Your partner helps you as well as they can.',
      ),
    ),
    (
      tr('Zu viert: Die Spiele', 'Four players: the games'),
      _contracts(
        ContractSeats.four,
        tr(
          'Nur für den Rufer und seinen Partner.',
          'Only for the caller and their partner.',
        ),
      ),
    ),
    (
      tr('Zu viert: Punkte', 'Four players: points'),
      tr(
        'Die Punkte bekommt das ganze Paar, nach einem verlorenen Spiel das '
            'andere. Ein Ringerl ist mit der Ansage gewonnen und wird nicht '
            'ausgespielt. Die Partie geht bis 24 Punkte.',
        'The whole pair gets the points, after a lost game the other pair. '
            'A Ringerl is won with the bid itself and is not played out. The '
            'game goes up to 24 points.',
      ),
    ),
  ];

  static String get _claiming => tr(
    'Die Augen bleiben wie zu zweit verdeckt. Einsehbar sind alle Stiche der '
        'eigenen Seite, von der anderen nur der erste. Im normalen Spiel und beim Schnapser meldest du 66 Augen '
        'beim Anspielen selbst, mit einem Zwanziger oder Vierziger gleich beim '
        'Ansagen. Hast du dich im normalen Spiel verzählt, bekommt '
        'die andere Seite 2 Punkte, ohne Stich 3. Ein Schnapser ist dann '
        'verloren. Dort zählt ein Vierziger oder Zwanziger nur, solange du nicht '
        'mehr Stiche hast, als damit erlaubt sind, und lässt sich später nicht '
        'mehr ansagen. Danach brauchst du die 66 '
        'Augen aus den Stichen allein. Bei der letzten Gelegenheit zählt ein '
        'Schnapser auch ohne Melden.',
    'The card points stay hidden as with two players. You can view all '
        'tricks of your own side, of the other side only the first one. In '
        'the normal game and in a Schnapser you claim 66 card points '
        'yourself when leading, or with a twenty or a forty right when you '
        'declare it. If you have miscounted in the normal game, the other '
        'side gets 2 points, or 3 if it has no trick. A Schnapser is then '
        'lost. There, a forty or a twenty only counts as long as you do '
        'not have more tricks than it allows, and it cannot be declared '
        'later. After that you need the 66 card points from tricks alone. '
        'At the last opportunity a Schnapser counts even without a claim.',
  );

  static String get _layingDown => tr(
    'Glaubst du, dass du dein angesagtes Spiel nicht mehr verlieren kannst, '
        'tippe auf „Aufgelegt“, sobald du dran bist. Das geht bei allen Spielen, '
        'die mehr wert sind als ein Bettler. Deine Karten liegen dann offen auf '
        'dem Tisch, und die Runde ist vorbei. Können die anderen dich mit ihren '
        'Karten nicht schlagen, bekommst du die Punkte, sonst bekommen sie die '
        'anderen.',
    'If you think you can no longer lose the game you have bid, tap '
        '“Lay down” when it is your turn. This works in all games worth '
        'more than a Bettler. Your cards then lie face up on the table, '
        'and the round is over. If the others cannot beat you with their '
        'cards, you get the points, otherwise they do.',
  );

  static String _contracts(ContractSeats seats, String callerOnly) => [
    for (final c in Contract.values)
      [
        '${c.label} (${c == Contract.normal ? tr('1 bis 3', '1 to 3') : c.points}):',
        contractHint(c, seats),
        if (c != Contract.normal && c.bidder == ContractBidder.caller)
          callerOnly,
      ].join(' '),
  ].join('\n\n');

  static List<(String, String)> _praesident(AppSettings settings) {
    final scum = settings.titleLabel(core.Title.scum);
    final viceScum = settings.titleLabel(core.Title.viceScum);
    return [
      (
        tr('Ziel', 'Goal'),
        tr(
          'Werde deine Karten als Erster los. Wer als Erster fertig ist, wird '
              'Präsident, der Letzte wird $scum.',
          'Be the first to get rid of your cards. Whoever finishes first '
              'becomes President, the last one becomes $scum.',
        ),
      ),
      (
        tr('Kartenwerte', 'Card ranks'),
        tr(
          'Von niedrig nach hoch: 3, 4, 5, 6, 7, 8, 9, 10, Bube, Dame, König, '
              'Ass, 2, Joker. Die Farben zählen nicht.',
          'From low to high: 3, 4, 5, 6, 7, 8, 9, 10, jack, queen, king, '
              'ace, 2, joker. Suits do not matter.',
        ),
      ),
      (
        tr('Ein Stich', 'A trick'),
        tr(
          'Wer anspielt, legt eine oder mehrere Karten vom gleichen Rang. Reihum '
              'legt jeder genauso viele Karten mit höherem Rang oder passt. Wer '
              'gepasst hat, ist bis zum Ende des Stichs draußen. Wer zuletzt '
              'gelegt hat, gewinnt den Stich und spielt neu an. Kannst du nichts '
              'Höheres legen, passt das Spiel automatisch für dich.',
          'Whoever leads plays one or more cards of the same rank. In turn, '
              'everyone plays the same number of cards of a higher rank or '
              'passes. Whoever has passed is out until the end of the trick. '
              'Whoever played last wins the trick and leads again. If you cannot '
              'play anything higher, the game passes for you.',
        ),
      ),
      (
        tr('Joker', 'Jokers'),
        tr(
          'Joker sind nicht zu schlagen. Legt jemand einen oder mehrere Joker, '
              'endet der Stich sofort, und er spielt neu an. Ist „Joker als '
              'Platzhalter“ eingeschaltet, zählt ein Joker neben anderen Karten '
              'wie deren Rang, und der Stich läuft weiter.',
          'Jokers cannot be beaten. When someone plays one or more jokers, '
              'the trick ends at once, and they lead again. If “Jokers are wild” '
              'is switched on, a joker counts as the rank of the cards next to '
              'it, and the trick goes on.',
        ),
      ),
      (
        tr('Varianten', 'Variants'),
        tr(
          'Mit „Jeder nur einmal“ endet der Stich, sobald jeder einmal gelegt '
              'oder gepasst hat. Mit „Wiedereinsteigen“ darf man nach dem Passen '
              'im selben Stich wieder legen. Beides stellst du vor der Partie '
              'unter „Regeln der Partie“ ein.',
          'With “One turn each” the trick ends as soon as everyone has '
              'played or passed once. With “Re-enter” you may play again in the '
              'same trick after passing. You set both under “Game rules” before '
              'the game.',
        ),
      ),
      (
        tr('Kartentausch', 'Exchanging cards'),
        tr(
          'Ab der zweiten Runde gibt $scum seine 2 besten Karten an den '
              'Präsidenten und bekommt 2 beliebige zurück. $viceScum und '
              'Vizepräsident tauschen genauso eine Karte. Danach spielt der '
              'Präsident an. Zu dritt gibt es keine Vize-Ämter.',
          'From the second round on, $scum gives their 2 best cards to the '
              'President and gets any 2 back. $viceScum and Vice President '
              'exchange one card in the same way. After that the President '
              'leads. With three players there are no vice titles.',
        ),
      ),
      (
        tr('Punkte', 'Points'),
        tr(
          'Je Runde bekommt der Präsident 3 Punkte, der Vizepräsident 2 und '
              'jeder aus dem Volk 1. Die beiden Letzten gehen leer aus. Nach der '
              'letzten Runde gewinnt, wer die meisten Punkte hat.',
          'In each round the President gets 3 points, the Vice President 2 '
              'and every Citizen 1. The last two get nothing. After the last '
              'round, whoever has the most points wins.',
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final sections = switch (game) {
      GameKind.praesident => _praesident(SettingsScope.of(context)),
      GameKind.whist => switch (SettingsScope.of(context).whistSetup.variant) {
        WhistVariant.classic => _whist,
        WhistVariant.duel => _whistDuel,
        WhistVariant.knockout => _whistKnockout,
        WhistVariant.solo => _whistSolo,
      },
      GameKind.schnapsen => _schnapsen,
      GameKind.tarock => _tarock,
      GameKind.krone => _krone,
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Spielregeln: ${game.label}', 'Rules: ${game.label}')),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              children: [
                for (final (title, text) in sections) ...[
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: displayFont,
                      fontWeight: FontWeight.w600,
                      fontSize: 22,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 2, bottom: 18),
                    child: Text(
                      text,
                      style: const TextStyle(fontSize: 16, height: 1.45),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
