import 'package:kom_games/kom_games.dart';
import 'package:krone_core/krone_core.dart'
    show KroneAbility, kroneAbilityOf, kroneDeck, kronePackOf;
import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;
import 'package:schnapsen_core/schnapsen_core.dart'
    show Contract, ContractBidder, ContractSeats;
import 'package:whist_core/whist_core.dart' show SoloCall;

import '../app_settings.dart';
import '../theme.dart';
import '../widgets/contract_table.dart' show contractHint;
import '../widgets/playing_card.dart' show cardName;
import '../widgets/solo_table.dart' show soloHint, soloName;

/// Kurzfassung der Regeln von [game].
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key, required this.game});

  final GameKind game;

  static const _whist = [
    (
      'Ziel',
      'Vier Spieler bilden zwei Paare, Partner sitzen einander gegenüber. '
          'Gemeinsam wollt ihr mehr Stiche machen als die Gegner.',
    ),
    (
      'Austeilen und Trumpf',
      'Jeder bekommt 13 von 52 Karten, Joker gibt es nicht. Die letzte Karte '
          'wird offen gezeigt und gehört dem Geber. Ihre Farbe ist Trumpf. '
          'Nach jeder Runde gibt der linke Nachbar.',
    ),
    (
      'Kartenwerte',
      'Von niedrig nach hoch: 2, 3, 4, 5, 6, 7, 8, 9, 10, Bube, Dame, König, '
          'Ass.',
    ),
    (
      'Ein Stich',
      'Links vom Geber wird angespielt. Reihum legt jeder eine Karte und muss '
          'die angespielte Farbe bedienen. Wer sie nicht hat, darf trumpfen '
          'oder eine beliebige Karte abwerfen. Der höchste Trumpf gewinnt, '
          'sonst die höchste Karte der angespielten Farbe. Wer den Stich '
          'macht, spielt den nächsten an.',
    ),
    (
      'Punkte',
      'Die Stiche der Partner zählen zusammen. Für jeden Stich über sechs '
          'bekommt das Paar einen Punkt. Wer zuerst die eingestellten Punkte '
          'erreicht (5, 7 oder 10), gewinnt die Partie.',
    ),
    (
      'Honneurs',
      'Auf Wunsch zählen auch die Honneurs: Ass, König, Dame und Bube in '
          'Trumpf. Hat ein Paar alle vier bekommen, sind das 4 Punkte, bei '
          'drei sind es 2. Es ist egal, wer sie gespielt oder gestochen hat. '
          'Zuerst zählen die Stiche: Ist die Partie damit gewonnen, bekommen '
          'die Gegner nichts mehr für Honneurs. Fehlt einem Paar vor der Runde '
          'nur noch ein Punkt, muss es ihn mit Stichen holen.',
    ),
    (
      'Robber',
      'Auf Wunsch spielt ihr mehrere Partien hintereinander. Jede beginnt '
          'wieder bei null Punkten. Wer zuerst zwei Partien gewonnen hat, '
          'gewinnt den Robber. Nach zwei Siegen in Folge entfällt die dritte '
          'Partie.',
    ),
  ];

  /// „Kreuz Dame, Pack 1“; manche Figuren gibt es in jeder Farbe.
  static String _cardOf(KroneAbility ability) {
    final cards = kroneDeck.where((c) => kroneAbilityOf(c) == ability).toList();
    final name = cards.length > 1 ? 'alle Buben' : cardName(cards.single);
    return '$name, Pack ${kronePackOf(cards.first)}';
  }

  static final _krone = [
    (
      'Ziel',
      'Wer als Erster alle Karten los ist, wird König. Der Letzte mit Karten '
          'auf der Hand wird Verstoßener. Gespielt wird zu viert bis zu acht.',
    ),
    (
      'Packs',
      'Es gibt zehn Packs mit je 52 Karten und 3 Jokern. Ihr sucht aus, '
          'welche mitspielen. Alle Karten werden reihum verteilt, übrige '
          'bekommen die Ersten links vom Geber. In Pack 2 steckt die '
          'Startkarte.',
    ),
    (
      'Kartenwerte',
      'Von niedrig nach hoch: 3, 4, 5, 6, 7, 8, 9, 10, Bube, Dame, König, '
          'Ass, 2, Joker.',
    ),
    (
      'Wer beginnt?',
      'Die Startkarte ist die Pik-Dame aus Pack 2. Wer sie hat, legt sie ab '
          'und spielt an. Ist Pack 2 nicht dabei, würfeln alle mit einem '
          'zwanzigseitigen Würfel. Der höchste Wurf beginnt, bei Gleichstand '
          'würfeln die Besten noch einmal.',
    ),
    (
      'Ein Stich',
      'Lege eine oder mehrere Karten gleicher Höhe. Danach ist reihum jeder '
          'genau einmal dran: Er legt gleich viele Karten einer höheren Höhe '
          'oder passt. Wer zuletzt gestochen hat, gewinnt den Stich und spielt '
          'neu an. Ist er schon fertig, spielt sein linker Nachbar an.',
    ),
    (
      'Ränge und Punkte',
      'Der Erste wird König und bekommt 4 Punkte, der Zweite wird Prinz und '
          'bekommt 2. Der Vorletzte ist Hofnarr, der Letzte Verstoßener, beide '
          'gehen leer aus. Alle dazwischen sind Bürger mit 1 Punkt. Nach 3 bis '
          '5 Runden gewinnt, wer die meisten Punkte hat.',
    ),
    (
      'Tribut',
      'Ab der zweiten Runde gibt der Verstoßene dem König seine 2 höchsten '
          'Karten, der Hofnarr dem Prinzen seine höchste. Sind mehrere gleich '
          'hoch, sucht sich aus, wer sie abgibt, welche er hergibt.',
    ),
    (
      'Almosen',
      'Dafür schenkt der König dem Verstoßenen alle seine Karten einer Höhe, '
          'die er selbst aussucht. Der Prinz macht dasselbe mit dem Hofnarren. '
          'Erst danach steht fest, wer beginnt.',
    ),
    (
      'Fähigkeiten',
      'Bube, Dame, König und Joker zeigen in jedem Pack eine Figur. '
          'Ihre Fähigkeit darfst du nutzen, wenn du die Karte legst, du musst '
          'aber nicht. Negative wirken immer. Jede wirkt nur einmal, danach '
          'ist ihr Bild grau, ebenso, solange du sie nicht nutzen kannst. '
          'Halte eine Karte auf der Hand gedrückt, um ihre Regel zu lesen.',
    ),
    (
      'Jägerin',
      'Sie darfst du als Einzige legen, wenn jemand anderes dran ist, allein '
          'oder mit anderen Karten. Das geht, solange du im Stich noch nichts '
          'gelegt und nicht gepasst hast und nicht gesperrt bist. Stechen '
          'musst du trotzdem. Alle, die vor dir dran gewesen wären, sind '
          'übersprungen, weitere nicht. Die Computerspieler lassen dir dafür '
          'etwas mehr Zeit.',
    ),
    (
      'Sperren',
      'Wer gesperrt ist, setzt aus, im Stich und in der Zwischenrunde. War '
          'er im laufenden Stich noch nicht dran, zählt dieser schon mit. '
          'Mehrere Sperren zählen nicht zusammen, es gilt die längste.',
    ),
    (
      'Höher und niedriger',
      'Manche Fähigkeiten machen alle Karten eines Spielers höher oder '
          'niedriger. Über dem Joker und unter der 3 geht es nicht weiter. '
          'Links unten am Tisch steht, was gerade auf dich wirkt.',
    ),
    (
      'Zwischenrunde',
      'Nach jedem Stich folgt eine Zwischenrunde für besondere Fähigkeiten, '
          'beginnend beim Gewinner. Die App fragt nur, wer etwas tun kann. '
          'Fordern darf nur, wer als Erster dran ist.',
    ),
    (
      'Karten vor dir',
      'Manche Karten bleiben nach dem Ausspielen vor dir liegen und helfen dir '
          'später. Links unten steht, wie oft noch. Zauberspiegel und '
          'Kraftgürtel wählst du beim Legen, nach den anderen fragt die App. '
          'Hast du keine Karten mehr auf der Hand, nützen sie nichts mehr.',
    ),
    (
      'Orte',
      'Orte aus Pack 6, 8 und 10 bleiben nach dem Stich vor dir liegen. Der erste ist '
          'aktiv, jeder weitere liegt verdeckt daneben. In der Zwischenrunde '
          'darfst du einmal wechseln. Sind beide gleich hoch, wird der alte '
          'verdeckt, sonst kommt er weg. Dein Ort wirkt auch, wenn du gesperrt '
          'bist. Entfernen kann ihn nur der Baumeister.',
    ),
    (
      'Piratenschatz und Piraten',
      'Der Schatz aus Pack 7 liegt immer offen vor dem, der ihn hat. Ausguck, '
          'Bootsmann, Kanonier und Ankerwache können ihn stehlen, sogar aus '
          'dem Stapel. Der Pirat bleibt dann vor dir liegen und macht den '
          'Schatz stärker, solange du ihn hast. Auch die Kapitänin stiehlt ihn '
          'und holt sich dazu einen Piraten, der vor jemand anderem liegt.',
    ),
    (
      'Ereignisse',
      'Manche Karten aus Pack 8 wirken nicht, wenn du sie ausspielst, sondern '
          'wenn etwas geschieht, zum Beispiel wenn du einen Stich gewinnst. '
          'Hast du dann die passende Karte auf der Hand, fragt die App, ob du '
          'sie ablegen willst.',
    ),
    (
      'Zwergenstatuen',
      'Die vier Zwerge aus Pack 8 können beim Ausspielen entweder ihre eigene '
          'Fähigkeit nutzen oder beenden, was ein anderer Zwerg bewirkt. Hast '
          'du eine Statue auf der Hand, während jemand eine andere nutzt, '
          'kannst du sie ablegen und verhinderst das damit.',
    ),
    (
      'Zeit',
      'Viele Fähigkeiten wirken einige Runden lang. Eine Runde vergeht mit '
          'jedem Stich und der Zwischenrunde danach. Mitternacht aus Pack 9 '
          'hält die Zeit für alle an: Was gerade läuft, dauert länger, auch '
          'Sperren.',
    ),
    (
      'Der Namenlose',
      'Ist er dabei, zieht jeder vor dem ersten Stich heimlich die Fähigkeit '
          'eines anderen Jokers und darf einmal neu ziehen. Wer den Namenlosen '
          'hat, nutzt ihn mit seiner Fähigkeit. Danach würfeln alle um ihn, '
          'die ihn noch nicht hatten. So kann er mehrmals im Spiel sein, und '
          'jedes Mal kann er etwas anderes.',
    ),
    (
      'Eingreifen',
      'Hat jemand den Runenschild, sagt die App jede Fähigkeit an, bevor sie '
          'wirkt. Wer ihn hat, kann sie drei Sekunden lang verhindern, mit der '
          'Taste oder einem Tipp auf die leuchtende Karte. Ein Ort bleibt '
          'dabei liegen und wirkt nur dieses eine Mal nicht. Wer ihn hat, '
          'verrät die App den anderen nicht.',
    ),
    (
      'Karten zurücknehmen',
      'Wer keine Karten mehr auf der Hand hat, ist fertig und kann keine mehr '
          'bekommen, auch nicht durch eine Fähigkeit.',
    ),
    for (final ability in KroneAbility.values)
      (
        '${ability.label} (${_cardOf(ability)})',
        '${ability.kindLabel}. ${ability.text}',
      ),
  ];

  static const _whistDuel = [
    (
      'Ziel',
      'Zu zweit hat jede Runde zwei Hälften. Zuerst kämpft ihr mit 13 Stichen '
          'um gute Karten vom Stapel. Erst die 13 Stiche danach zählen.',
    ),
    (
      'Austeilen und Trumpf',
      'Jeder bekommt 13 von 52 Karten, Joker gibt es nicht. Die übrigen 26 '
          'bilden den Stapel. Seine oberste Karte wird aufgedeckt, ihre Farbe '
          'ist die ganze Runde Trumpf. Wer nicht gibt, spielt an. Gegeben '
          'wird abwechselnd.',
    ),
    (
      'Kartenwerte',
      'Von niedrig nach hoch: 2, 3, 4, 5, 6, 7, 8, 9, 10, Bube, Dame, König, '
          'Ass.',
    ),
    (
      'Ein Stich',
      'Die angespielte Farbe muss bedient werden. Wer sie nicht hat, darf '
          'trumpfen oder eine beliebige Karte abwerfen. Der höhere Trumpf '
          'gewinnt, sonst die höhere Karte der angespielten Farbe. Wer den '
          'Stich macht, spielt den nächsten an.',
    ),
    (
      'Mit Stapel',
      'Wer den Stich macht, bekommt die offene Karte. Der andere zieht die '
          'verdeckte darunter und zeigt sie nicht her. Dann wird die nächste '
          'aufgedeckt. Liegt eine schlechte Karte offen, darf man den Stich '
          'ruhig verlieren: Die verdeckte ist vielleicht besser.',
    ),
    (
      'Ohne Stapel',
      'Ist der Stapel leer, hat jeder wieder 13 Karten, und ab jetzt zählen '
          'die Stiche. Wer sich gemerkt hat, was schon gespielt ist, kennt '
          'die Hand des anderen genau.',
    ),
    (
      'Punkte',
      'Für jeden der letzten 13 Stiche über sechs gibt es einen Punkt. Wer '
          'zuerst die eingestellten Punkte erreicht (5, 7 oder 10), gewinnt '
          'die Partie.',
    ),
  ];

  static const _whistKnockout = [
    (
      'Ziel',
      'Jeder spielt für sich. Wer in einer Runde keinen Stich macht, fliegt '
          'raus. Wer als Letzter übrig bleibt, gewinnt.',
    ),
    (
      'Runden',
      'In der ersten Runde bekommt jeder 7 von 52 Karten, in jeder weiteren '
          'eine weniger. In der letzten hat jeder nur noch eine Karte, und '
          'dieser eine Stich entscheidet die Partie.',
    ),
    (
      'Trumpf',
      'In der ersten Runde bestimmt eine aufgedeckte Karte den Trumpf. Danach '
          'wählt ihn, wer zuletzt die meisten Stiche hatte, und sieht dafür '
          'zuerst seine Karten an. Bei Gleichstand entscheidet das Los.',
    ),
    (
      'Kartenwerte',
      'Von niedrig nach hoch: 2, 3, 4, 5, 6, 7, 8, 9, 10, Bube, Dame, König, '
          'Ass.',
    ),
    (
      'Ein Stich',
      'Links vom Geber wird angespielt. Die angespielte Farbe muss bedient '
          'werden. Wer sie nicht hat, darf trumpfen oder eine beliebige Karte '
          'abwerfen. Der höchste Trumpf gewinnt, sonst die höchste Karte der '
          'angespielten Farbe. Wer den Stich macht, spielt den nächsten an.',
    ),
    (
      'Gnadenkarte',
      'Wer als Erster in der Partie ohne Stich bleibt, bekommt noch eine '
          'Chance: in der nächsten Runde eine einzige Karte. Trifft es dabei '
          'mehrere, bekommt jeder eine. Die Gnadenkarte darf man in jedem '
          'Stich legen oder aufheben, spätestens im letzten muss sie auf den '
          'Tisch. Macht sie einen Stich, ist man wieder voll dabei. Danach '
          'gibt es in der Partie keine Gnadenkarten mehr.',
    ),
  ];

  static final _whistSolo = [
    (
      'Ziel',
      'Vor jeder Runde wird angesagt, wer welches Spiel schafft. Wer am Ende '
          'die meisten Punkte hat, gewinnt. Du stellst ein, ob die Partie 4, 8 '
          'oder 12 Runden dauert.',
    ),
    (
      'Austeilen und Trumpf',
      'Jeder bekommt 13 von 52 Karten. Die letzte Karte wird aufgedeckt und '
          'gehört dem Geber. Ihre Farbe ist Trumpf, wenn das Spiel nichts '
          'anderes verlangt.',
    ),
    (
      'Ansagen',
      'Links vom Geber geht es los. Reihum sagt jeder ein höheres Spiel an '
          'oder passt. Wer gepasst hat, ist raus. Nur links vom Geber darf '
          'man danach noch bei einem Vorschlag mitgehen. Passen alle oder '
          'findet ein Vorschlag keinen Partner, wird neu gegeben, und die '
          'Runde zählt nicht mit.',
    ),
    for (final call in SoloCall.values)
      if (call != SoloCall.pass && call != SoloCall.cop)
        (
          '${soloName(call)}: ${call.units == 1 ? '1 Punkt' : '${call.units} Punkte'}',
          soloHint(call),
        ),
    (
      'Kartenwerte',
      'Von niedrig nach hoch: 2, 3, 4, 5, 6, 7, 8, 9, 10, Bube, Dame, König, '
          'Ass.',
    ),
    (
      'Ein Stich',
      'Links vom Geber wird angespielt, nur beim Schlemm vom Spieler selbst. '
          'Die angespielte Farbe muss bedient werden. Wer sie nicht hat, darf '
          'trumpfen oder eine beliebige Karte abwerfen. Wer den Stich macht, '
          'spielt den nächsten an. Steht das Ergebnis fest, ist die Runde '
          'vorbei.',
    ),
    (
      'Punkte',
      'Wer allein spielt und gewinnt, bekommt die Punkte des Spiels von jedem '
          'der drei Gegner. Verliert er, zahlt er sie jedem. Beim Vorschlag '
          'bekommen oder zahlen beide Partner je einen Punkt. Stiche über das '
          'Ziel hinaus zählen nicht extra.',
    ),
  ];

  static final _schnapsen = [
    (
      'Zu zweit: Ziel',
      'Sammle in einer Runde als Erster 66 Augen und melde sie. Eine Partie '
          'geht bis 7 Punkte.',
    ),
    (
      'Karten',
      'Gespielt wird mit 20 Karten. Von niedrig nach hoch mit ihren Augen: '
          'Bube 2, Dame 3, König 4, Zehner 10, Ass 11.',
    ),
    (
      'Austeilen',
      'Jeder bekommt 5 Karten. Eine Karte wird aufgedeckt und bestimmt den '
          'Trumpf. Sie liegt unter dem Talon aus den übrigen Karten. Wer '
          'nicht gibt, spielt an. Gegeben wird abwechselnd.',
    ),
    (
      'Ein Stich',
      'Solange der Talon offen ist, darfst du jede Karte legen. Der höhere '
          'Trumpf gewinnt, sonst die höhere Karte der angespielten Farbe. Wer '
          'den Stich macht, zieht zuerst nach und spielt den nächsten an.',
    ),
    (
      'Farb- und Stichzwang',
      'Ist der Talon leer oder zugedreht, musst du die angespielte Farbe '
          'bedienen und dabei stechen, wenn du kannst. Hast du die Farbe '
          'nicht, musst du trumpfen. Geht auch das nicht, wirfst du eine '
          'beliebige Karte ab.',
    ),
    (
      '66 melden',
      'Zähl selbst mit, das Spiel zeigt die Augen erst nach der Runde. Glaubst '
          'du, 66 zu haben, tippe beim Anspielen auf „66“. Erreichst du sie '
          'mit einem Zwanziger oder Vierziger, melde sie gleich beim Ansagen, '
          'dann ist die Runde aus, ohne dass der Gegner noch stechen kann. '
          'Hast du dich verzählt, bekommt der Gegner '
          '2 Punkte, ohne Stich 3. Meldet sich niemand, läuft die Runde bis '
          'zum letzten Stich.',
    ),
    (
      'Stiche ansehen',
      'Tippe rechts unten auf „Stiche“, um alle deine Stiche noch einmal '
          'anzusehen. Vom Gegner ist nur der erste einsehbar, alle weiteren '
          'liegen verdeckt.',
    ),
    (
      '20 und 40',
      'Hast du beim Anspielen König und Dame einer Farbe, sagst du sie an, '
          'indem du eine der beiden ausspielst: 20 Augen, in Trumpf 40. Alle '
          'am Tisch sehen dabei das Paar, die zweite Karte bleibt auf deiner '
          'Hand. Die Augen zählen, sobald du einen Stich hast.',
    ),
    (
      'Trumpfbube tauschen',
      'Mit dem Trumpfbuben kannst du dir vor dem Anspielen die offene '
          'Trumpfkarte holen, solange der Talon offen ist.',
    ),
    (
      'Zudrehen',
      'Glaubst du, 66 Augen ohne Nachziehen zu schaffen, drehst du vor dem '
          'Anspielen den Talon zu. Die offene Trumpfkarte kommt verdeckt '
          'darauf. Dann zieht niemand mehr, und es gilt Farb- und '
          'Stichzwang, als wäre der Talon leer. Schaffst du es nicht, bekommt der Gegner 2 Punkte, '
          'oder 3, wenn er beim Zudrehen noch keinen Stich hatte. Liegt nur '
          'noch eine verdeckte Karte im Talon, geht Zudrehen nicht mehr.',
    ),
    (
      'Punkte',
      'Wer zu Recht 66 meldet, bekommt 1 Punkt. Hat der Gegner weniger als 33 '
          'Augen, sind es 2, ohne Stich 3. Nach dem Zudrehen zählt, was der '
          'Gegner in diesem Moment hatte. Meldet sich niemand, gewinnt der '
          'letzte Stich: 1 Punkt, oder mit 66 Augen so viel wie gemeldet.',
    ),
    (
      'Bummerl',
      'Wer die Partie verliert, bekommt ein Bummerl, ohne einen einzigen '
          'Punkt gleich zwei.',
    ),
    (
      'Zu dritt: Ablauf',
      'Einer spielt allein gegen die beiden anderen. Links vom Geber sitzt '
          'der Rufer. Er bestimmt aus seinen ersten drei Karten den Trumpf '
          'oder schlägt auf: Dann entscheidet seine vierte Karte. Danach hat '
          'jeder sechs Karten, und zwei liegen im Talon.',
    ),
    (
      'Zu dritt: Ansagen',
      'Reihum sagt jeder ein Spiel an oder „weiter“. Jede Ansage muss mehr '
          'wert sein als die letzte. Wer weiter oder das normale Spiel gesagt '
          'hat, darf in dieser Runde nichts mehr ansagen. Sagen alle anderen '
          'weiter, gilt die letzte Ansage. Sagt niemand etwas an, spielt der Rufer allein ein normales Spiel.',
    ),
    (
      'Zu dritt: Ohne Talon',
      'Jedes Spiel lässt sich auch von der Hand ansagen. Dann bleibt der Talon '
          'liegen, und das Spiel ist einen Punkt mehr wert. Es überbietet '
          'damit auch dasselbe Spiel mit Talon. Das normale Spiel sagt so nur '
          'der Rufer an.',
    ),
    (
      'Zu dritt: Talon',
      'Sonst nimmt der Alleinspieler die zwei Karten aus dem Talon und legt '
          'zwei beliebige ab. Abgelegte Karten zählen für niemanden.',
    ),
    (
      'Zu dritt: Erhöhen',
      'Wer ein Spiel angesagt und den Talon genommen hat, darf vor dem '
          'Ablegen noch auf ein höheres gehen, zum Beispiel vom Bettler auf '
          'den Gang. Vom normalen Spiel aus geht das nicht. Überbieten kann '
          'das niemand mehr, spritzen schon.',
    ),
    (
      'Zu dritt: Spritzen',
      'Vor dem ersten Ausspielen dürfen die Gegner spritzen (Kontra): Das Spiel '
          'zählt dann doppelt. Der Alleinspieler darf darauf zurückspritzen '
          '(Re), dann zählt es vierfach.',
    ),
    (
      'Zu dritt: Ausspielen',
      'Farb- und Stichzwang gelten vom ersten Stich an. Du musst auch '
          'übertrumpfen, wenn du kannst. In Spielen mit Trumpf spielt der '
          'Rufer an, ohne Trumpf der Alleinspieler.',
    ),
    ('Zu dritt: 66 melden', _claiming),
    ('Zu dritt: Aufgelegt', _layingDown),
    (
      'Zu dritt: Die Spiele',
      _contracts(ContractSeats.three, 'Nur für den Rufer.'),
    ),
    (
      'Zu dritt: Punkte',
      'Schafft der Alleinspieler sein Spiel, bekommt er die Punkte. Schafft '
          'er es nicht, bekommt sie jeder seiner beiden Gegner. Die Partie '
          'geht bis 24 Punkte.',
    ),
    (
      'Zu viert: Ablauf',
      'Zwei Paare spielen gegeneinander, Partner sitzen sich gegenüber. Jeder '
          'hat fünf Karten, einen Talon gibt es nicht. Links vom Geber sitzt '
          'der Rufer und bestimmt wie zu dritt den Trumpf. Danach wird reihum '
          'angesagt; wer weiter sagt, darf in dieser Runde nichts mehr '
          'ansagen. Ohne Ansage spielen Rufer und Partner ein normales Spiel.',
    ),
    (
      'Zu viert: Der Partner',
      'Im normalen Spiel zählen die Stiche beider Partner zusammen. Eine '
          'Ansage muss man allein schaffen: Auch ein Stich des Partners '
          'verdirbt Schnapser, Gang und die anderen Spiele. Beim Bettler '
          'setzt der Partner aus.',
    ),
    (
      'Zu viert: Spritzen',
      'Vor dem ersten Ausspielen dürfen die Gegner spritzen (Kontra): Das Spiel '
          'zählt dann doppelt. Der Spieler oder sein Partner darf darauf '
          'zurückspritzen (Re), dann zählt es vierfach. Beim Bettler darf das '
          'nur der Spieler selbst.',
    ),
    ('Zu viert: 66 melden', _claiming),
    (
      'Zu viert: Aufgelegt',
      '$_layingDown Dein Partner hilft dir dabei, so gut er kann.',
    ),
    (
      'Zu viert: Die Spiele',
      _contracts(ContractSeats.four, 'Nur für den Rufer und seinen Partner.'),
    ),
    (
      'Zu viert: Punkte',
      'Die Punkte bekommt das ganze Paar, nach einem verlorenen Spiel das '
          'andere. Ein Ringerl ist mit der Ansage gewonnen und wird nicht '
          'ausgespielt. Die Partie geht bis 24 Punkte.',
    ),
  ];

  static const _claiming =
      'Die Augen bleiben wie zu zweit verdeckt. Einsehbar sind alle Stiche der '
      'eigenen Seite, von der anderen nur der erste. Im normalen Spiel und beim Schnapser meldest du 66 Augen '
      'beim Anspielen selbst, mit einem Zwanziger oder Vierziger gleich beim '
      'Ansagen. Hast du dich im normalen Spiel verzählt, bekommt '
      'die andere Seite 2 Punkte, ohne Stich 3. Ein Schnapser ist dann '
      'verloren. Dort zählt ein Vierziger oder Zwanziger nur, solange du nicht '
      'mehr Stiche hast, als damit erlaubt sind, und lässt sich später nicht '
      'mehr ansagen. Danach brauchst du die 66 '
      'Augen aus den Stichen allein. Bei der letzten Gelegenheit zählt ein '
      'Schnapser auch ohne Melden.';

  static const _layingDown =
      'Glaubst du, dass du dein angesagtes Spiel nicht mehr verlieren kannst, '
      'tippe auf „Aufgelegt“, sobald du dran bist. Das geht bei allen Spielen, '
      'die mehr wert sind als ein Bettler. Deine Karten liegen dann offen auf '
      'dem Tisch, und die Runde ist vorbei. Können die anderen dich mit ihren '
      'Karten nicht schlagen, bekommst du die Punkte, sonst bekommen sie die '
      'anderen.';

  static String _contracts(ContractSeats seats, String callerOnly) => [
    for (final c in Contract.values)
      [
        '${c.label} (${c == Contract.normal ? '1 bis 3' : c.points}):',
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
        'Ziel',
        'Werde deine Karten als Erster los. Wer als Erster fertig ist, wird '
            'Präsident, der Letzte wird $scum.',
      ),
      (
        'Kartenwerte',
        'Von niedrig nach hoch: 3, 4, 5, 6, 7, 8, 9, 10, Bube, Dame, König, '
            'Ass, 2, Joker. Die Farben zählen nicht.',
      ),
      (
        'Ein Stich',
        'Wer anspielt, legt eine oder mehrere Karten vom gleichen Rang. Reihum '
            'legt jeder genauso viele Karten mit höherem Rang oder passt. Wer '
            'gepasst hat, ist bis zum Ende des Stichs draußen. Wer zuletzt '
            'gelegt hat, gewinnt den Stich und spielt neu an. Kannst du nichts '
            'Höheres legen, passt das Spiel automatisch für dich.',
      ),
      (
        'Joker',
        'Joker sind nicht zu schlagen. Legt jemand einen oder mehrere Joker, '
            'endet der Stich sofort, und er spielt neu an. Ist „Joker als '
            'Platzhalter“ eingeschaltet, zählt ein Joker neben anderen Karten '
            'wie deren Rang, und der Stich läuft weiter.',
      ),
      (
        'Varianten',
        'Mit „Jeder nur einmal“ endet der Stich, sobald jeder einmal gelegt '
            'oder gepasst hat. Mit „Wiedereinsteigen“ darf man nach dem Passen '
            'im selben Stich wieder legen. Beides stellst du vor der Partie '
            'unter „Regeln der Partie“ ein.',
      ),
      (
        'Kartentausch',
        'Ab der zweiten Runde gibt $scum seine 2 besten Karten an den '
            'Präsidenten und bekommt 2 beliebige zurück. $viceScum und '
            'Vizepräsident tauschen genauso eine Karte. Danach spielt der '
            'Präsident an. Zu dritt gibt es keine Vize-Ämter.',
      ),
      (
        'Punkte',
        'Je Runde bekommt der Präsident 3 Punkte, der Vizepräsident 2 und '
            'jeder aus dem Volk 1. Die beiden Letzten gehen leer aus. Nach der '
            'letzten Runde gewinnt, wer die meisten Punkte hat.',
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
      GameKind.krone => _krone,
    };
    return Scaffold(
      appBar: AppBar(title: Text('Spielregeln: ${game.label}')),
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
