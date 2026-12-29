import 'package:card_core/card_core.dart';

import 'rules.dart';

/// Art einer Fähigkeit.
enum KroneKind {
  attack('Angriff'),
  counter('Konter'),
  support('Unterstützung'),
  demand('Forderkarte'),
  negative('Negativ'),
  all('Alles'),
  place('Ort'),
  event('Ereignis'),
  statue('Zwergenstatue');

  const KroneKind(this.label);
  final String label;
}

/// Wann eine Fähigkeit wirkt.
enum KroneUse {
  /// Ändert, als was die gelegten Karten zählen.
  counts,

  /// Bewirkt etwas, wenn die Karte gelegt wird.
  acts,

  /// Nur in der Zwischenrunde.
  interlude,

  /// Solange man die Karte hat, oder zu Beginn der Runde.
  held,

  /// Nur zu einem bestimmten Zeitpunkt, siehe Text.
  event,
}

/// Die Fähigkeiten der Karten, eine Karte je Name. Name und Text
/// sind frei austauschbar, die Regeln stehen in `KroneRound`.
enum KroneAbility {
  // --- Pack 1 --------------------------------------------------------------
  goblin(
    'Kobold',
    [KroneKind.support],
    KroneUse.counts,
    'Ein Kobold zählt als zwei Buben, wenn du willst. Einer sticht also auch '
        'ein Paar.',
  ),
  juggler(
    'Gauklerin',
    [KroneKind.support],
    KroneUse.counts,
    'Du kannst die Gauklerin zu jeder anderen Höhe dazulegen. Dann zählt sie '
        'als eine Karte davon.',
  ),
  huntress(
    'Jägerin',
    [KroneKind.attack],
    KroneUse.acts,
    'Überspringe beliebig viele Spieler direkt nach dir. Sie sind in diesem '
        'Stich nicht mehr dran und in der Runde darauf gesperrt. Solange du im '
        'Stich noch nichts gelegt und nicht gepasst hast, darfst du sie auch '
        'legen, wenn jemand anderes dran ist, außer der Stich hat noch gar '
        'nicht begonnen. Dann überspringst du statt dessen alle, die vor dir '
        'dran gewesen wären.',
    doubles: true,
  ),
  guard(
    'Wächterin',
    [KroneKind.counter],
    KroneUse.acts,
    'Die Wächterin und alle Karten, die du mit ihr legst, können nicht '
        'gestochen werden, auch nicht vom Drachen.',
  ),
  thief(
    'Diebin',
    [KroneKind.support],
    KroneUse.acts,
    'Am Ende des Stichs darfst du eine Karte daraus auf die Hand nehmen, egal '
        'von wem. Die Diebin selbst nur, wenn sie gestochen wurde.',
    doubles: true,
  ),
  judge(
    'Richter',
    [KroneKind.counter],
    KroneUse.acts,
    'Bestimme eine Karte und wirf den Achter-Würfel. So viele Runden lang darf '
        'sie niemand ausspielen. Bei Zahlen, Ass und 2 gilt das für alle Packs.',
    doubles: true,
  ),
  collector(
    'Zöllner',
    [KroneKind.demand],
    KroneUse.interlude,
    'Nach einem Stich, wenn du als Erster dran bist: Gib den Zöllner einem '
        'Mitspieler. Du bekommst dafür seine höchste Karte, und ihre Fähigkeit '
        'ist erneuert.',
    doubles: true,
  ),
  revenant(
    'Wiedergänger',
    [KroneKind.support],
    KroneUse.acts,
    'Am Ende des Stichs darfst du ihn zurücknehmen, auch wenn er gestochen '
        'wurde. Hat ihn niemand gestochen, darfst du auch die Könige nehmen, die '
        'du mit ihm gelegt hast, und eine Karte der anderen.',
    doubles: true,
  ),
  giant(
    'Riese',
    [KroneKind.counter],
    KroneUse.counts,
    'Allein gelegt sticht der Riese beliebig viele Karten. Höher sein muss er '
        'trotzdem. Danach gilt weiter die Anzahl vom Anfang.',
  ),
  shifter(
    'Gestaltwandler',
    [KroneKind.all],
    KroneUse.counts,
    'Du kannst ihn als eine Karte legen, die in dieser Runde schon gespielt '
        'wurde, nur nicht als Joker. Hat sie eine Fähigkeit, bekommt er sie und '
        'darf dabei ein Joker bleiben.',
  ),
  jailer(
    'Kerkermeister',
    [KroneKind.attack],
    KroneUse.acts,
    'Bestimme einen Mitspieler und wirf den Sechser-Würfel. So viele Runden '
        'ist er gesperrt. Hast du keine Karten mehr, ist er sofort frei.',
    doubles: true,
  ),
  dragon(
    'Drache',
    [KroneKind.counter],
    KroneUse.acts,
    'Der Drache und die Joker, die du mit ihm legst, stechen auch Joker. Was '
        'die anderen in diesem Stich mit Fähigkeiten bewirkt haben, endet '
        'sofort, nur ihre Orte bleiben. Auch Karten, die in diesem Stich '
        'verboten wurden, darfst du mit ihm legen, sogar ihn selbst. Gegen eine Sperre hilft er nur im '
        'selben Stich wie die sperrende Karte.',
  ),

  // --- Pack 2 --------------------------------------------------------------
  sailor(
    'Matrose',
    [KroneKind.support],
    KroneUse.counts,
    'Jeder Matrose erhöht alle Buben, die du mit ihm legst, um eins. Einer '
        'allein zählt also schon als Dame.',
  ),
  smuggler(
    'Schmugglerin',
    [KroneKind.counter],
    KroneUse.held,
    'Solange du die Schmugglerin auf der Hand hast: Fordert jemand eine Karte '
        'von dir, gibst du ihm eine beliebige andere, nur keine negative.',
  ),
  fishmonger(
    'Fischhändlerin',
    [KroneKind.demand],
    KroneUse.acts,
    'Gib einem Mitspieler eine deiner Karten. Er muss dir dafür eine höhere '
        'geben. Hat er keine, gibt er eine seiner höchsten. Die Fähigkeit der '
        'Karte ist erneuert.',
    doubles: true,
  ),
  figurehead(
    'Galionsfigur',
    [KroneKind.counter],
    KroneUse.acts,
    'Sie bleibt vor dir liegen. Trifft dich ein Angriff, eine Forderkarte oder '
        'etwas Negatives, kannst du es mit ihr abwehren. Danach schützt sie '
        'dich so viele Runden, wie der Vierer-Würfel zeigt, vor den Fähigkeiten '
        'der anderen. Eine 1 zählt als 5.',
    once: true,
  ),
  pilot(
    'Lotsin',
    [KroneKind.support],
    KroneUse.held,
    'Wer sie hat, legt sie zu Beginn der Runde ab und spielt an. Das kann '
        'niemand verhindern.',
    once: true,
  ),
  breakwater(
    'Wellenbrecher',
    [KroneKind.counter],
    KroneUse.acts,
    'Bestimme bis zu zwei Karten mit Fähigkeit, egal wo sie sind, nur keine '
        'Orte. Sie verlieren sie für den Rest der Runde. Was sie gerade '
        'bewirken, endet sofort.',
    doubles: true,
  ),
  loadmaster(
    'Lademeister',
    [KroneKind.support],
    KroneUse.acts,
    'Lege bis zu zwei Handkarten ab oder beliebig viele einer Höhe. Das geht, '
        'wenn du ihn ausspielst, oder nach einem Stich, dann legst du ihn dazu. '
        'Negative Karten kannst du so nicht ablegen.',
    once: true,
  ),
  messageBottle(
    'Flaschenpost',
    [KroneKind.attack],
    KroneUse.acts,
    'Verschenke bis zu drei Handkarten an deine Mitspieler, alle an einen oder '
        'verteilt. Negative Karten kannst du nicht verschenken.',
    doubles: true,
  ),
  klabauter(
    'Klabautermann',
    [KroneKind.negative],
    KroneUse.held,
    'Er liegt offen vor dir. Solange er da ist, sind alle deine Karten um eins '
        'niedriger. Ausspielen kannst du ihn nur mit höchstens drei Karten auf '
        'der Hand oder wenn du nur noch Könige hast. Oder du setzt eine Runde '
        'aus und gibst ihn danach weiter, aber nicht an den zurück, von dem du '
        'ihn hast.',
    once: true,
  ),
  kraken(
    'Krake',
    [KroneKind.demand],
    KroneUse.acts,
    'Ziehe von jedem Mitspieler zwei Karten ab Bube. Behalte beide von einem '
        'Spieler oder höchstens eine von jedem.',
    doubles: true,
  ),
  maelstrom(
    'Mahlstrom',
    [KroneKind.attack],
    KroneUse.acts,
    'Jeder Mitspieler legt drei Karten ab Bube vor sich, du drei beliebige. Du '
        'siehst sie an und verteilst sie neu. Danach darfst du die Reihenfolge '
        'der Spieler ändern. Sie gilt bis zum Ende der Runde.',
    doubles: true,
  ),
  siren(
    'Sirene',
    [KroneKind.attack],
    KroneUse.acts,
    'Bestimme einen Mitspieler. Bis zum nächsten Stich siehst du seine Karten '
        'und spielst für ihn, höchstens zwei Karten. Nach dem Stich darfst du '
        'auch eine seiner Fähigkeiten nutzen. Hast du keine Karten mehr, endet '
        'das sofort.',
    doubles: true,
  ),

  // --- Pack 3 --------------------------------------------------------------
  skeleton(
    'Skelett',
    [KroneKind.support],
    KroneUse.counts,
    'Je zwei Skelette erhöhen alle Buben, die du mit ihnen legst, um eins. '
        'Statt zu erhöhen kann eines von ihnen als zwei Buben zählen.',
  ),
  apprentice(
    'Zauberlehrling',
    [KroneKind.negative],
    KroneUse.acts,
    'Spielst du ihn aus, wirfst du den Vierer-Würfel. So viele Runden bist du '
        'selbst gesperrt.',
    once: true,
  ),
  darkMage(
    'Schwarzmagierin',
    [KroneKind.support],
    KroneUse.acts,
    'Nach dem Stich bleibt sie vor dir liegen. Die nächste Fähigkeit, die du '
        'nutzt, wirkt doppelt so lange oder doppelt so stark. Bringt das bei '
        'ihr nichts, wartet die Schwarzmagierin auf die nächste.',
  ),
  vampire(
    'Vampirin',
    [KroneKind.support],
    KroneUse.interlude,
    'Zeige sie nach einem Stich her und setze die nächsten zwei Stiche aus. '
        'Danach ist sie ein Joker, solange die Runde dauert. Du darfst sie auch '
        'mit Damen legen, dann zählen alle als Joker.',
  ),
  curseWeaver(
    'Fluchweberin',
    [KroneKind.attack],
    KroneUse.acts,
    'Bestimme einen Mitspieler und wirf zwei Vierer-Würfel. Der eine sagt, um '
        'wie viel seine Karten niedriger sind, der andere, wie viele Runden. '
        'Welcher was sagt, bestimmst du. Eine 1 gilt für die Dauer als 5.',
    doubles: true,
  ),
  warlock(
    'Hexenmeister',
    [KroneKind.support],
    KroneUse.acts,
    'Wirf zwei Vierer-Würfel. Der eine sagt, um wie viel deine Karten ab der '
        'nächsten Runde höher sind, der andere, wie viele Runden. Welcher was '
        'sagt, bestimmst du. Eine 1 gilt für die Dauer als 5.',
    doubles: true,
  ),
  poltergeist(
    'Poltergeist',
    [KroneKind.attack, KroneKind.negative],
    KroneUse.acts,
    'Bestimme, wen es zuerst trifft, auch dich selbst. Er ist zwei Runden '
        'gesperrt, danach der links von ihm und so weiter, bis jeder einmal '
        'dran war. Dich selbst trifft es nur eine Runde.',
    doubles: true,
  ),
  doppelganger(
    'Doppelgänger',
    [KroneKind.all],
    KroneUse.counts,
    'Er hat immer die Fähigkeit, die zuletzt jemand genutzt hat. Waren es '
        'mehrere zugleich, suchst du dir eine aus. Er verbraucht sich nicht.',
  ),
  necromancer(
    'Totenbeschwörer',
    [KroneKind.demand, KroneKind.support],
    KroneUse.counts,
    'Du kannst ihn zweimal nutzen. Nach einem Stich, wenn du als Erster dran '
        'bist: Fordere von einem Mitspieler eine bestimmte Karte. Hat er sie, '
        'tauscht er sie gegen den Totenbeschwörer. Oder beim Ausspielen: Er '
        'und die Könige, die du mit ihm legst, zählen als 2. Fordern kann nur, '
        'wer ihn von Anfang an hat.',
    doubles: true,
  ),
  willOWisp(
    'Irrlicht',
    [KroneKind.counter, KroneKind.attack, KroneKind.negative],
    KroneUse.acts,
    'Das Irrlicht und die Joker, die du mit ihm legst, stechen alles außer der '
        'Wächterin. Danach bestimmst du, welche Höhe sie haben, von 3 bis Ass. '
        'Wer in diesem Stich noch stechen kann, muss es auch tun.',
  ),
  ward(
    'Bannkreis',
    [KroneKind.counter, KroneKind.attack],
    KroneUse.acts,
    'Wirf den Vierer-Würfel und wähle vorher, was so viele Runden lang gilt: '
        'Deine Mitspieler können keine Fähigkeiten nutzen, oder negative '
        'Fähigkeiten treffen dich nicht.',
    doubles: true,
  ),
  reaper(
    'Sensenmann',
    [KroneKind.attack],
    KroneUse.acts,
    'Jeder Mitspieler zeigt dir seine zwei höchsten Karten. Du bestimmst, '
        'welche von beiden er ablegen muss.',
    doubles: true,
  ),

  // --- Pack 4 --------------------------------------------------------------
  rogue(
    'Halunke',
    [KroneKind.support],
    KroneUse.counts,
    'Je zwei Halunken erhöhen alle Buben, die du mit ihnen legst, um eins, '
        'ebenso ein Halunke mit einem Skelett. Statt zu erhöhen kann einer von '
        'ihnen als zwei Buben zählen.',
  ),
  spy(
    'Spionin',
    [KroneKind.attack],
    KroneUse.acts,
    'Du siehst dir die Karten aller Mitspieler an.',
  ),
  gangBoss(
    'Bandenchefin',
    [KroneKind.support],
    KroneUse.counts,
    'Je zwei Damen, die du mit ihr legst, sie selbst mitgezählt, erhöhen alle '
        'diese Karten um eins. Zwei Damen zählen also als zwei Könige.',
  ),
  gambler(
    'Glücksspielerin',
    [KroneKind.attack, KroneKind.negative],
    KroneUse.acts,
    'Wirf den Sechser-Würfel. Bei 1 oder 2 bist du selbst gesperrt, bei 3 oder '
        '4 ein Mitspieler deiner Wahl, bei 5 oder 6 alle Mitspieler. Ungerade '
        'Zahlen sperren für eine Runde, gerade für zwei.',
    doubles: true,
  ),
  trapper(
    'Fallenstellerin',
    [KroneKind.attack],
    KroneUse.acts,
    'Der Nächste, der Karten von dir sticht, ist zwei Runden gesperrt.',
    doubles: true,
  ),
  shellGamer(
    'Hütchenspieler',
    [KroneKind.support],
    KroneUse.acts,
    'Bestimme zwei gleich hohe Karten mit Fähigkeit, die du oder deine '
        'Mitspieler auf der Hand haben. Sie tauschen ihre Fähigkeiten. Rein '
        'negative Karten kannst du nicht wählen.',
  ),
  impostor(
    'Hochstapler',
    [KroneKind.support],
    KroneUse.counts,
    'Er zählt als eine, zwei, drei oder vier Karten, wie du willst. Außerdem '
        'sticht er auch Karten, die genauso hoch sind wie er.',
  ),
  coiner(
    'Falschmünzer',
    [KroneKind.counter],
    KroneUse.acts,
    'Bestimme eine Farbe und wirf den Vierer-Würfel. So viele Runden zählen '
        'Karten dieser Farbe bei deinen Mitspielern nicht zur Anzahl, und ihre '
        'Fähigkeiten können sie nicht nutzen.',
    doubles: true,
  ),
  fence(
    'Hehler',
    [KroneKind.attack],
    KroneUse.acts,
    'Am Ende des Stichs darfst du die Karten daraus an deine Mitspieler '
        'verteilen, so viele du willst. Ihre Fähigkeiten sind erneuert.',
  ),
  traitor(
    'Verräter',
    [KroneKind.negative],
    KroneUse.held,
    'Solange du ihn auf der Hand hast, kannst du nur Fähigkeiten nutzen, die '
        'negativ sind.',
    once: true,
  ),
  graveRobber(
    'Grabräuber',
    [KroneKind.support],
    KroneUse.acts,
    'Nimm eine Karte aus den bisherigen Stichen auf die Hand. Ihre Fähigkeit '
        'ist erneuert.',
    doubles: true,
  ),
  stringPuller(
    'Drahtzieher',
    [KroneKind.attack],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Spielt ein Mitspieler eine Karte mit Fähigkeit '
        'aus, bei der es etwas zu bestimmen gibt, bestimmst du statt ihm. Das '
        'geht bei jedem einmal, bei der ersten oder erst bei der zweiten. Hast '
        'du keine Karten mehr, ist es vorbei.',
  ),

  // --- Pack 5 --------------------------------------------------------------
  wingedShoes(
    'Flügelschuhe',
    [KroneKind.support],
    KroneUse.acts,
    'Sie bleiben vor dir liegen. Hast du in einem Stich Karten gelegt und '
        'jemand hat sie gestochen, kannst du die Schuhe am Ende ablegen und '
        'gewinnst den Stich trotzdem.',
  ),
  magicMirror(
    'Zauberspiegel',
    [KroneKind.support],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Zweimal kannst du damit Karten legen, als wäre '
        'es eine mehr, auch beide Male zugleich.',
  ),
  strengthBelt(
    'Kraftgürtel',
    [KroneKind.support],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Zweimal kannst du damit deine Karten beim Legen '
        'um eins erhöhen, auch beide Male zugleich.',
  ),
  snakeDagger(
    'Schlangendolch',
    [KroneKind.attack],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Zweimal, wenn du jemandes Karten stichst, '
        'kannst du ihn für eine Runde sperren, auch beide Male zugleich.',
  ),
  cornucopia(
    'Füllhorn',
    [KroneKind.attack],
    KroneUse.acts,
    'Jeder Mitspieler wirft den Vierer-Würfel und schenkt dir so viele Karten '
        'ab Bube, keine negativen. Du entscheidest, welche du annimmst.',
    doubles: true,
  ),
  worldKey(
    'Weltenschlüssel',
    [KroneKind.support],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Zu Beginn einer Runde kannst du ihn ablegen. '
        'Nach dem Stich spielst du dann einen zusätzlichen an, in dem nur du '
        'Fähigkeiten nutzen kannst. In der nächsten Runde beginnt, wer den '
        'eigentlichen Stich gewonnen hat.',
  ),
  cursedRing(
    'Unglücksring',
    [KroneKind.negative],
    KroneUse.held,
    'Er liegt offen vor dir. Der Vierer-Würfel zeigt, wie viele Runden du Zeit '
        'hast, ihn auszuspielen. Hast du ihn dann noch, bist du genauso lange '
        'gesperrt. Danach beginnt es von vorn. Die anderen können ihn von dir '
        'fordern.',
    once: true,
  ),
  shackle(
    'Zauberfessel',
    [KroneKind.attack],
    KroneUse.acts,
    'Bestimme eine Karte mit Fähigkeit bei einem Mitspieler und wirf den '
        'Vierer-Würfel. So viele Runden hat sie keine Fähigkeit, und er darf '
        'nur sie und Karten mit ihr legen. Danach muss er sie so bald wie '
        'möglich ausspielen.',
    doubles: true,
  ),
  goldenScepter(
    'Goldzepter',
    [KroneKind.support],
    KroneUse.acts,
    'Bestimme eine Karte, deine oder die eines anderen, und wirf den '
        'Vierer-Würfel, eine 1 zählt als 5. Um so viel ist sie bis zum '
        'nächsten Austeilen höher. Mit Karten ihrer alten Höhe gelegt, macht '
        'sie auch die so viel höher.',
  ),
  lodestone(
    'Magnetstein',
    [KroneKind.demand],
    KroneUse.acts,
    'Jeder Mitspieler zeigt dir eine Karte mit Fähigkeit, keinen Buben und '
        'keine negative. Bei jedem kannst du einmal eine andere verlangen. '
        'Zwei davon darfst du nehmen, ihre Fähigkeiten sind dann erneuert.',
    doubles: true,
  ),
  runeShield(
    'Runenschild',
    [KroneKind.counter],
    KroneUse.held,
    'Nutzt jemand eine Fähigkeit, kannst du den Runenschild aus der Hand '
        'ablegen und sie verhindern. Verbraucht ist sie trotzdem. Was schon '
        'beim Legen zählt, kann er nicht verhindern. Ein Ort bleibt liegen, '
        'er wirkt nur dieses eine Mal nicht.',
  ),
  banSeal(
    'Bannsiegel',
    [KroneKind.counter],
    KroneUse.acts,
    'Bestimme eine Höhe und wirf den Vierer-Würfel, eine 1 zählt als 5. So '
        'viele Runden dürfen deine Mitspieler Karten dieser Höhe nicht '
        'ausspielen.',
    doubles: true,
  ),
  warBanner(
    'Kriegsbanner',
    [KroneKind.support],
    KroneUse.acts,
    'Wirf den Vierer-Würfel. So viele Runden zählen deine Karten beim Legen '
        'als bis zu zwei mehr, wie du willst. Danach zählen sie halb so lange '
        'als eine weniger, mindestens aber als eine.',
    doubles: true,
  ),
  berserkerAxe(
    'Berserkeraxt',
    [KroneKind.support],
    KroneUse.acts,
    'Wirf den Vierer-Würfel. So viele Runden sind deine Karten um vier höher. '
        'Danach sind sie halb so lange um zwei niedriger.',
    doubles: true,
  ),
  twinBlade(
    'Doppelklinge',
    [KroneKind.counter],
    KroneUse.acts,
    'Bestimme bis zu drei Karten, die du nicht hast. Wer sie hat, legt sie ab. '
        'Danach nennt reihum jeder Mitspieler eine Karte, bis du eine davon '
        'hast und ablegst. Sonst legst du deine höchste ab.',
    doubles: true,
  ),

  // --- Pack 6 --------------------------------------------------------------
  tiltyard(
    'Turnierplatz',
    [KroneKind.place, KroneKind.support],
    KroneUse.acts,
    'Solange er dein aktiver Ort ist, stichst du auch mit Karten, die nur '
        'gleich hoch sind. Bei Jokern geht das nicht.',
  ),
  fairyGrove(
    'Feenhain',
    [KroneKind.place, KroneKind.support],
    KroneUse.acts,
    'Solange er dein aktiver Ort ist, stichst du auch mit einer Karte weniger '
        'als nötig. Für die anderen gilt danach wieder die alte Anzahl.',
  ),
  cityWall(
    'Stadtmauer',
    [KroneKind.place, KroneKind.support],
    KroneUse.acts,
    'Solange sie dein aktiver Ort ist, müssen die anderen um zwei höher sein, '
        'um deine Karten zu stechen. Joker stechen weiter alles unter ihnen.',
  ),
  barracks(
    'Kaserne',
    [KroneKind.place, KroneKind.support],
    KroneUse.acts,
    'Solange sie dein aktiver Ort ist, darfst du mit bis zu zwei Karten mehr '
        'stechen als nötig. Die neue Anzahl gilt dann auch für die anderen.',
  ),
  courier(
    'Eilbotin',
    [KroneKind.counter],
    KroneUse.interlude,
    'Lege sie nach einem Stich ab: Alles, was gerade für eine Zeit wirkt, '
        'dauert nur noch halb so lange, abgerundet, auch deines. Wurde die '
        'Poststation schon ausgespielt, geht noch eine Runde mehr weg.',
  ),
  cook(
    'Köchin',
    [KroneKind.attack, KroneKind.negative],
    KroneUse.acts,
    'Schenke jedem Mitspieler eine Karte ab Bube, keine negative. Wurde das '
        'Wirtshaus schon ausgespielt, darf es jede Karte sein, und du musst '
        'niemandem etwas geben.',
    doubles: true,
  ),
  treasury(
    'Schatzkammer',
    [KroneKind.place, KroneKind.counter],
    KroneUse.acts,
    'Solange sie dein aktiver Ort ist, kannst du nach jedem Stich Karten '
        'hineinlegen, höchstens zwei zusammen. Dort trifft sie keine '
        'Fähigkeit, und niemand sieht oder fordert sie. Ausspielen kannst du '
        'sie jederzeit.',
  ),
  monastery(
    'Kloster',
    [KroneKind.place, KroneKind.counter],
    KroneUse.acts,
    'Solange es dein aktiver Ort ist, bestimmst du vor jeder zweiten Runde '
        'eine Karte. Sie hat in dieser Runde keine Fähigkeit.',
  ),
  postStation(
    'Poststation',
    [KroneKind.place, KroneKind.support],
    KroneUse.acts,
    'Solange sie dein aktiver Ort ist, darfst du am Ende jedes Stichs eine '
        'Karte bis 10 daraus nehmen, zum ersten Mal im nächsten. Wurde die Eilbotin schon genutzt, auch '
        'einen Buben.',
  ),
  tavern(
    'Wirtshaus',
    [KroneKind.place, KroneKind.support],
    KroneUse.acts,
    'Solange es dein aktiver Ort ist, wirfst du zu Beginn jeder zweiten Runde '
        'den Vierer-Würfel. Bei 1 sind deine Karten in dieser Runde um eins '
        'höher, bei 2 zählen sie als eine mehr, bei 3 suchst du dir eins davon '
        'aus, bei 4 gilt beides. Wurde die Köchin schon ausgespielt, darfst du '
        'einmal neu würfeln.',
  ),
  schemer(
    'Intrigant',
    [KroneKind.attack],
    KroneUse.acts,
    'Bestimme eine Karte und wirf den Vierer-Würfel, eine 1 zählt als 5. Um so '
        'viel ist sie bis zum nächsten Austeilen niedriger. Mit Karten ihrer '
        'alten Höhe gelegt, macht sie auch die so viel niedriger.',
    doubles: true,
  ),
  scholar(
    'Gelehrter',
    [KroneKind.all],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Spielst du eine Karte mit Fähigkeit aus, kannst '
        'du sie ihm beibringen: einmal, nachdem du sie genutzt hast, sonst '
        'statt sie zu nutzen. Nach zweien kommt er auf deine Hand zurück und '
        'hat beide zugleich.',
    doubles: true,
  ),
  dungeon(
    'Verlies',
    [KroneKind.place, KroneKind.attack],
    KroneUse.acts,
    'Solange es dein aktiver Ort ist, würfelst du zu Beginn jeder zweiten '
        'Runde. Wer so viele Plätze nach dir kommt, ist im nächsten Stich '
        'gesperrt. Triffst du dich selbst oder den, der anspielt, würfelst du '
        'noch einmal.',
  ),
  masterBuilder(
    'Baumeister',
    [KroneKind.support, KroneKind.attack],
    KroneUse.acts,
    'Reiße einen aktiven Ort ab. Oder lege ihn am Ende des Stichs neben deinen '
        'eigenen: Solange der aktiv ist, wirkt er stärker oder in jeder Runde.',
    doubles: true,
  ),
  basilisk(
    'Basilisk',
    [KroneKind.attack],
    KroneUse.acts,
    'Niemand sticht ihn mehr, und alle Mitspieler sind die nächsten zwei '
        'Runden gesperrt. Bis dahin kannst du selbst keine Fähigkeiten nutzen. Keine andere Fähigkeit kann ihm '
        'etwas anhaben, und zeigen musst du ihn auch nicht.',
    once: true,
  ),

  // --- Pack 7 --------------------------------------------------------------
  lookout(
    'Ausguck',
    [KroneKind.attack, KroneKind.counter],
    KroneUse.acts,
    'Nimm dir den Piratenschatz, egal wo er ist. Hast du ihn gestohlen, bleibt '
        'der Ausguck bis zum nächsten Austeilen vor dir liegen: Dann kann dir '
        'niemand mehr den Schatz stehlen.',
  ),
  boatswain(
    'Bootsmann',
    [KroneKind.attack, KroneKind.support],
    KroneUse.acts,
    'Nimm dir den Piratenschatz, egal wo er ist. Hast du ihn gestohlen, bleibt '
        'der Bootsmann bis zum nächsten Austeilen vor dir liegen: Mit dem '
        'Schatz zählen deine Karten als eine mehr als sonst.',
  ),
  gunner(
    'Kanonier',
    [KroneKind.attack, KroneKind.support],
    KroneUse.acts,
    'Nimm dir den Piratenschatz, egal wo er ist. Hast du ihn gestohlen, bleibt '
        'der Kanonier bis zum nächsten Austeilen vor dir liegen: Mit dem '
        'Schatz sind deine Karten um zwei höher statt um eins.',
  ),
  anchorWatch(
    'Ankerwache',
    [KroneKind.attack, KroneKind.support],
    KroneUse.acts,
    'Nimm dir den Piratenschatz, egal wo er ist. Hast du ihn gestohlen, bleibt '
        'die Ankerwache bis zum nächsten Austeilen vor dir liegen: Der Schatz '
        'bleibt eine Runde länger bei dir.',
  ),
  shipRat(
    'Schiffsratte',
    [KroneKind.negative],
    KroneUse.acts,
    'Du kannst sie nur allein legen. Beim ersten Mal kommt sie am Ende des '
        'Stichs auf deine Hand zurück, auch als letzte Karte.',
    once: true,
  ),
  dinghy(
    'Schaluppe',
    [KroneKind.support],
    KroneUse.acts,
    'Sie bleibt vor dir liegen. Solange sie da ist, darfst du zwei aktive Orte '
        'haben.',
  ),
  navigator(
    'Navigatorin',
    [KroneKind.support, KroneKind.attack, KroneKind.counter],
    KroneUse.interlude,
    'Lege sie nach einem Stich ab und bestimme eine Karte, die gerade für eine '
        'Zeit wirkt: Sie wirkt zwei Runden länger oder zwei Runden kürzer.',
    doubles: true,
  ),
  captain(
    'Kapitänin',
    [KroneKind.attack],
    KroneUse.acts,
    'Nimm dir den Piratenschatz, egal wo er ist. Hast du ihn gestohlen, '
        'bekommst du dazu einen Piraten, der vor einem Mitspieler liegt: '
        'Ausguck, Bootsmann, Kanonier oder Ankerwache.',
  ),
  letterOfMarque(
    'Kaperbrief',
    [KroneKind.support],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Die nächste Fähigkeit, die du nutzt, kann '
        'niemand verhindern oder abwehren.',
  ),
  mutineer(
    'Meuterer',
    [KroneKind.attack],
    KroneUse.acts,
    'Bestimme eine Karte und lass ihn vor dir liegen. Spielt ein Mitspieler '
        'sie aus, bestimmst du statt ihm, was sie tut. Richter, Falschmünzer '
        'und Bannsiegel treffen dich dann nicht. Hast du keine Karten mehr, '
        'ist es vorbei.',
  ),
  seaDog(
    'Seebär',
    [KroneKind.counter],
    KroneUse.acts,
    'Nach dem Stich bleibt er vor dir liegen. Zu Beginn deines Zuges kannst '
        'du ihn ablegen: Dann stört dich diese Runde lang nichts, was die anderen '
        'gerade bewirken, auch keine Sperre. Ihre Schutzkarten gelten weiter, '
        'und gegen den Basilisken hilft er nicht.',
  ),
  ricochet(
    'Querschläger',
    [KroneKind.attack, KroneKind.counter],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Nutzt ein Mitspieler eine Fähigkeit, die '
        'anderen schadet, kannst du sie gegen ihn selbst wenden. Das geht nur '
        'einmal, und jeden fragst du nur beim nächsten Mal.',
  ),
  giantPirate(
    'Riesenpirat',
    [KroneKind.counter],
    KroneUse.counts,
    'Allein gelegt sticht er beliebig viele Karten. Höher sein muss er '
        'trotzdem. Sobald jemand den Riesen so nutzt, verliert der Riesenpirat '
        'seine Fähigkeit.',
  ),
  pirateTreasure(
    'Piratenschatz',
    [KroneKind.support, KroneKind.negative],
    KroneUse.held,
    'Er liegt offen vor dir. Solange du ihn hast, sind deine Karten um eins '
        'höher und zählen als eine mehr, wenn du willst. Nach zwei Runden geht '
        'er an den Spieler nach dir. Wer ihn ausspielt oder ablegt, ist '
        'verflucht: So viele Runden, wie der Vierer-Würfel zeigt, sind seine '
        'Karten um zwei niedriger.',
  ),
  blackSpot(
    'Schwarzer Fleck',
    [KroneKind.attack],
    KroneUse.acts,
    'Lege ihn vor einen Mitspieler. Gewinnt der das nächste Mal einen Stich, '
        'ist er im Stich danach gesperrt, und du spielst an seiner Stelle an.',
  ),

  // --- Pack 8 --------------------------------------------------------------
  goldVein(
    'Goldader',
    [KroneKind.support, KroneKind.event],
    KroneUse.event,
    'Lege sie ab, wenn du einen Stich gewonnen hast: Drei Runden lang sind '
        'deine Karten um so viel höher, wie in diesem Stich vor dir Spieler '
        'gelegt haben. Ausgespielt bewirkt sie nichts.',
    doubles: true,
  ),
  caveIn(
    'Stolleneinsturz',
    [KroneKind.attack, KroneKind.event],
    KroneUse.event,
    'Lege ihn ab, wenn ein Mitspieler durch eine Fähigkeit Karten ablegt: Dann '
        'muss jeder Mitspieler seine höchste Karte ablegen. Ausgespielt '
        'bewirkt er nichts.',
    doubles: true,
  ),
  mineLift(
    'Förderkorb',
    [KroneKind.support, KroneKind.event],
    KroneUse.event,
    'Lege ihn am Ende der Runde ab: Alle Karten, die du in dieser Runde gelegt '
        'hast, kommen zurück auf deine Hand. Was sie bewirkt haben, ist '
        'rückgängig, und ihre Fähigkeiten sind erneuert. Ausgespielt bewirkt '
        'er nichts.',
  ),
  mineRescue(
    'Grubenrettung',
    [KroneKind.support, KroneKind.event],
    KroneUse.event,
    'Lege sie ab, wenn du nach einer Sperre wieder frei bist: Nimm eine Karte, '
        'die gespielt wurde, während du gesperrt warst. Ihre Fähigkeit ist '
        'erneuert. Ausgespielt bewirkt sie nichts.',
    doubles: true,
  ),
  ladderShaft(
    'Leiterschacht',
    [KroneKind.place, KroneKind.support],
    KroneUse.acts,
    'Solange er dein aktiver Ort ist, darfst du in jedem Stich eine Karte '
        'dazulegen, die um eins höher oder niedriger ist. Sie zählt wie die '
        'anderen.',
  ),
  stubborn(
    'Dickschädel',
    [KroneKind.negative],
    KroneUse.held,
    'Du kannst ihn nur mit deinen ersten oder mit deinen letzten Karten '
        'legen, allein oder zusammen mit anderen.',
    once: true,
  ),
  hotSpring(
    'Heilquelle',
    [KroneKind.place, KroneKind.support],
    KroneUse.acts,
    'Solange sie dein aktiver Ort ist, dauert alles, was dir schadet, eine '
        'Runde kürzer, mindestens aber eine Runde.',
  ),
  echo(
    'Bergecho',
    [KroneKind.attack],
    KroneUse.acts,
    'Bestimme einen Mitspieler und wirf den Vierer-Würfel, eine 1 zählt als 5. '
        'So viele Runden treffen seine Fähigkeiten, die anderen schaden, ihn '
        'selbst.',
    doubles: true,
  ),
  goldDwarf(
    'Goldzwerg',
    [KroneKind.statue, KroneKind.support, KroneKind.counter],
    KroneUse.acts,
    'Wähle: Er bleibt vor dir liegen, und du kannst einmal eine Fähigkeit '
        'gleich zweimal nutzen, auch gegen zwei verschiedene Spieler. Oder er '
        'beendet, was ein anderer Zwerg bewirkt. Aus der Hand kannst du ihn '
        'ablegen, um einen anderen Zwerg zu verhindern.',
  ),
  leadDwarf(
    'Bleizwerg',
    [KroneKind.statue, KroneKind.attack, KroneKind.counter],
    KroneUse.acts,
    'Wähle: Bis zum nächsten Austeilen sind alle Karten eines Mitspielers um '
        'eins niedriger, nur seine Joker nicht. Bist du fertig, ist es '
        'vorbei. Oder er beendet, was ein '
        'anderer Zwerg bewirkt. Aus der Hand kannst du ihn ablegen, um einen '
        'anderen Zwerg zu verhindern.',
    doubles: true,
  ),
  silverDwarf(
    'Silberzwerg',
    [KroneKind.statue, KroneKind.demand, KroneKind.counter],
    KroneUse.acts,
    'Wähle: Nenne jedem Mitspieler eine andere Höhe. Er zeigt dir zwei Karten '
        'davon, und eine darfst du nehmen. Das kann nur ein anderer Zwerg '
        'verhindern. Oder er beendet, was ein anderer Zwerg bewirkt. Aus der '
        'Hand kannst du ihn ablegen, um einen anderen Zwerg zu verhindern.',
    doubles: true,
  ),
  ironDwarf(
    'Eisenzwerg',
    [KroneKind.statue, KroneKind.attack, KroneKind.counter],
    KroneUse.acts,
    'Wähle: Wirf den Vierer-Würfel, eine 1 zählt als 5, und verteile so viele '
        'Runden Sperre auf deine Mitspieler. Das kann nur ein anderer Zwerg '
        'verhindern. Oder er beendet, was ein anderer Zwerg bewirkt. Aus der '
        'Hand kannst du ihn ablegen, um einen anderen Zwerg zu verhindern.',
    doubles: true,
  ),
  pitLord(
    'Grubenherr',
    [KroneKind.attack],
    KroneUse.acts,
    'Wirf den Vierer-Würfel, eine 1 zählt als 5. So viele Runden gehört dir, '
        'was die anderen vor sich liegen haben und was ihnen gerade nützt, nur '
        'ihre Orte nicht. Was dir von anderen schadet, ruht so lange. Was '
        'übrig bleibt, bekommen sie zurück.',
    doubles: true,
  ),
  rockfall(
    'Steinschlag',
    [KroneKind.attack],
    KroneUse.acts,
    'Wirf den Vierer-Würfel. So viele Runden gilt: Stichst du, sind alle, die '
        'in diesem Stich vor dir gelegt haben, in der nächsten Runde gesperrt.',
    doubles: true,
  ),
  aftershock(
    'Nachbeben',
    [KroneKind.support],
    KroneUse.event,
    'Hast du es am Ende des Stichs noch auf der Hand, darfst du mit ihm und '
        'deinen anderen Jokern noch einmal stechen, auch deine eigenen Karten.',
  ),

  // --- Pack 9 --------------------------------------------------------------
  masked(
    'Maskierter',
    [KroneKind.support],
    KroneUse.counts,
    'Je zwei Maskierte machen deine Buben um eins höher, auch gemischt mit '
        'Skeletten und Halunken. Stattdessen darf einer als zwei Buben '
        'zählen.',
  ),
  blackCat(
    'Schwarze Katze',
    [KroneKind.attack],
    KroneUse.acts,
    'Bestimme einen Mitspieler und wirf den Vierer-Würfel, eine 1 zählt als 5. '
        'So viele Runden zählen seine Karten als zwei weniger.',
    doubles: true,
  ),
  midnight(
    'Mitternacht',
    [KroneKind.counter],
    KroneUse.interlude,
    'Lege sie nach einem Stich ab: Zwei Runden lang vergeht keine Zeit. Was '
        'gerade läuft, dauert so viel länger, auch jede Sperre. Eilbotin, '
        'Navigatorin und Mondtempel helfen so lange nicht.',
    doubles: true,
  ),
  mindReader(
    'Gedankenleserin',
    [KroneKind.demand],
    KroneUse.acts,
    'Sie bleibt vor dir liegen. Hast du die Karten eines Mitspielers '
        'gestochen, kannst du sie ablegen: Er zeigt dir seine zwei höchsten '
        'Karten, und eine darfst du nehmen.',
  ),
  secretSociety(
    'Geheimbund',
    [KroneKind.support],
    KroneUse.acts,
    'Bestimme eine deiner Karten und wirf den Vierer-Würfel, eine 1 zählt als '
        '5. Wer diese Karte ausspielt, darf bis zu so viele Karten mehr '
        'zählen. Mit jedem Mal wird es eine weniger.',
    doubles: true,
  ),
  sphinx(
    'Sphinx',
    [KroneKind.negative],
    KroneUse.held,
    'Sie liegt offen vor dir. Solange du sie hast, wirfst du zu Beginn jeder '
        'Runde den Vierer-Würfel. In dieser Runde sind bei 1 deine Karten um '
        'einen zweiten Wurf niedriger, bei 2 zählen sie als zwei weniger, bei '
        '3 hast du keine Fähigkeiten, bei 4 suchst du es dir aus. Zweimal '
        'hintereinander kommt nie dasselbe.',
    once: true,
  ),
  secretPassage(
    'Geheimgang',
    [KroneKind.support],
    KroneUse.acts,
    'Wirf den Vierer-Würfel, eine 1 zählt als 5. So viele Runden gehören dir '
        'die Orte aller Mitspieler, und du nutzt von jedem einen. Sie selbst '
        'können so lange keine Orte nutzen.',
    doubles: true,
  ),
  privyCouncil(
    'Geheimrat',
    [KroneKind.attack],
    KroneUse.acts,
    'Wirf den Vierer-Würfel. So viele Runden bestimmst du, in welcher '
        'Reihenfolge alle dran sind. Nur wer anspielt, steht fest. Oder du '
        'beendest es früher und lässt dafür einen Mitspieler zurücknehmen, was '
        'er gerade legt.',
    doubles: true,
  ),
  abyss(
    'Abgrund',
    [KroneKind.attack],
    KroneUse.acts,
    'Jeder Mitspieler muss für jedes Pack im Spiel eine Karte ab Bube ablegen, '
        'die er sich aussucht. Negative Karten zählen nicht.',
    doubles: true,
  ),
  phantom(
    'Phantom',
    [KroneKind.support],
    KroneUse.counts,
    'Es zählt als bis zu drei Karten. Danach geht es an den Spieler vor dir, spätestens nach so vielen '
        'Runden, wie der Sechser-Würfel zeigt. Wer es bekommt, darf es gleich '
        'weitergeben. Will es niemand, ist es fort.',
  ),
  seventhSense(
    'Siebter Sinn',
    [KroneKind.support, KroneKind.attack],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Zweimal, aber nur einmal je Stich, sind deine '
        'Karten beim Legen um sieben höher, höchstens so hoch wie eine 2. Beim '
        'zweiten Mal sind die letzten zwei, die du gestochen hast, eine Runde '
        'gesperrt.',
  ),
  nameless(
    'Namenloser',
    [KroneKind.all],
    KroneUse.held,
    'Vor dem ersten Stich zieht jeder heimlich, was der Namenlose bei ihm kann: '
        'die Fähigkeit eines anderen Jokers. Einmal darfst du neu ziehen. Auf '
        'der Hand kann ihm keine Fähigkeit etwas anhaben. Wurde er gespielt, '
        'würfeln alle um ihn, die ihn noch nicht gespielt haben.',
  ),

  // --- Pack 10 -------------------------------------------------------------
  bannerman(
    'Fahnenträger',
    [KroneKind.support],
    KroneUse.counts,
    'Je zwei Buben seiner Farbe, ihn mitgezählt, machen alle Buben, die du mit '
        'ihm legst, um eins höher. Außerdem dürfen sie als einer mehr zählen.',
  ),
  tallier(
    'Sammlerin',
    [KroneKind.support],
    KroneUse.acts,
    'Solange du sie auf der Hand hast, zählt sie deine gewonnenen Stiche. '
        'Spielst du sie aus, wähle: So viele Runden sind deine Karten um zwei '
        'höher, zählen als zwei mehr oder beides um eins.',
    doubles: true,
  ),
  rebel(
    'Rebellin',
    [KroneKind.counter],
    KroneUse.acts,
    'Alles, was dir gerade schadet, ist für dich vorbei. Niemand kann sie '
        'verbieten oder ihr die Fähigkeit nehmen. Gegen eine Sperre hilft sie '
        'nicht, denn gesperrt kannst du sie nicht legen.',
  ),
  seer(
    'Seherin',
    [KroneKind.support],
    KroneUse.acts,
    'Bestimme eine Karte, die ein Mitspieler noch auf der Hand hat. Wird sie '
        'ausgespielt oder abgelegt, bekommst du sie, und ihre Fähigkeit ist '
        'erneuert. Vorher darf sie der andere noch nutzen.',
    doubles: true,
  ),
  moonTemple(
    'Mondtempel',
    [KroneKind.place, KroneKind.support],
    KroneUse.acts,
    'Solange er dein aktiver Ort ist, darfst du zu Beginn einer Runde eine '
        'Karte ab Bube ablegen: Eine Zeit, die dir nützt, dauert eine Runde '
        'länger, jede nur einmal. Wurde auch der Sonnentempel ausgespielt, '
        'kannst du stattdessen kürzen, was dir schadet. Sind beide deine '
        'aktiven Orte, geht das mit jeder Zeit.',
  ),
  conqueror(
    'Eroberer',
    [KroneKind.attack],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Stichst du Karten, deren Fähigkeit gerade '
        'gewirkt hat, kannst du ihn ablegen: Dann nutzt du sie statt des '
        'anderen.',
  ),
  tyrant(
    'Tyrann',
    [KroneKind.attack, KroneKind.demand],
    KroneUse.acts,
    'Viermal darfst du einen Mitspieler auffordern, dir eine Karte mit '
        'Fähigkeit zu zeigen. Du bestimmst, ob er sie ablegt oder wer sie '
        'bekommt, vielleicht er selbst.',
    doubles: true,
  ),
  duelist(
    'Duellant',
    [KroneKind.support],
    KroneUse.acts,
    'Hast du im Stich schon gelegt, kannst du ihn am Ende des Stichs aus der '
        'Hand ablegen: Du bist gleich noch einmal an der Reihe und darfst auch '
        'deine eigenen Karten stechen. Spielst du ihn aus, bleibt er dafür vor '
        'dir liegen.',
  ),
  sunTemple(
    'Sonnentempel',
    [KroneKind.place, KroneKind.demand],
    KroneUse.acts,
    'Solange er dein aktiver Ort ist, darfst du nach jedem Stich von einem '
        'Mitspieler eine Karte bis 10 fordern, du nennst die Höhe. Wurde auch '
        'der Mondtempel ausgespielt, geht das bei jedem. Sind beide aktiv, '
        'auch bei jedem, den du stichst. Sind beide deine, einmal im Stich '
        'auch eine Karte ab Bube, die er aussucht.',
  ),
  archmage(
    'Erzmagier',
    [KroneKind.all],
    KroneUse.acts,
    'Er bleibt so viele Runden vor dir liegen, wie der Vierer-Würfel zeigt. Zu '
        'Beginn jeder davon wählst du eine Fähigkeit, die schon ausgespielt '
        'wurde: Er nutzt sie, jede nur einmal. Bliebe sie sonst liegen und '
        'ist dann verbraucht, ist auch er fort.',
  ),
  minotaur(
    'Minotaurus',
    [KroneKind.attack],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Vor jedem Stich darfst du Mitspieler für diese '
        'Runde sperren, nur nicht den, der anspielt, und jeden höchstens '
        'zweimal. Sperrst du mehrere, muss außer dir noch einer übrig '
        'bleiben.',
  ),
  hydra(
    'Hydra',
    [KroneKind.counter, KroneKind.attack],
    KroneUse.acts,
    'Sie bleibt liegen. Kein Mitspieler kann Fähigkeiten nutzen, bis er zwei '
        'Karten ausgespielt hat, deren Fähigkeit wegen ihr nicht wirkt.',
  );

  const KroneAbility(
    this.label,
    this.kinds,
    this.use,
    this.text, {
    this.once = false,
    this.doubles = false,
  });

  /// Name der Karte.
  final String label;
  final List<KroneKind> kinds;
  final KroneUse use;
  final String text;

  /// Lässt sich in einer Runde nicht erneuern.
  final bool once;

  /// Kann durch die Schwarzmagierin doppelt wirken.
  final bool doubles;

  /// „Angriff, Negativ“.
  String get kindLabel => kinds.map((k) => k.label).join(', ');

  /// Ausschließlich negativ: lässt sich weder verschenken noch verbieten und
  /// wirkt immer.
  bool get isPurelyNegative => kinds.length == 1 && isNegative;

  bool get isNegative => kinds.contains(KroneKind.negative);

  /// Bleibt vor dem liegen, der ihn ausspielt, und wirkt dort, solange er der
  /// aktive ist.
  bool get isPlace => kinds.contains(KroneKind.place);

  /// Eine der vier Zwergenstatuen, die einander verhindern können.
  bool get isStatue => kinds.contains(KroneKind.statue);

  /// Einer der vier Piraten, die den Piratenschatz stehlen.
  bool get isPirate =>
      const {lookout, boatswain, gunner, anchorWatch}.contains(this);

  /// Die Galionsfigur kann sie abwehren.
  bool get isHostile =>
      isNegative ||
      kinds.contains(KroneKind.attack) ||
      kinds.contains(KroneKind.demand);

  /// Bleibt vor dem liegen, der sie ausspielt, und lässt sich später nutzen.
  /// Die Zahl sagt, wie oft; 0 bei allen anderen.
  int get uses => switch (this) {
        figurehead || wingedShoes || worldKey => 1,
        magicMirror || strengthBelt || snakeDagger => 2,
        stringPuller ||
        letterOfMarque ||
        mutineer ||
        seaDog ||
        ricochet ||
        goldDwarf ||
        mindReader ||
        conqueror ||
        duelist ||
        archmage ||
        minotaur ||
        hydra =>
          1,
        seventhSense => 2,
        _ => 0,
      };

  /// Wer sie ausspielt, muss sie auch nutzen.
  bool get isForced => isNegative;
}

const _pack1 = [
  [KroneAbility.juggler, KroneAbility.judge],
  [KroneAbility.huntress, KroneAbility.collector],
  [KroneAbility.guard, KroneAbility.revenant],
  [KroneAbility.thief, KroneAbility.giant],
];
const _pack2 = [
  [KroneAbility.smuggler, KroneAbility.breakwater],
  [KroneAbility.fishmonger, KroneAbility.loadmaster],
  [KroneAbility.figurehead, KroneAbility.messageBottle],
  [KroneAbility.pilot, KroneAbility.klabauter],
];
const _pack3 = [
  [KroneAbility.apprentice, KroneAbility.warlock],
  [KroneAbility.darkMage, KroneAbility.poltergeist],
  [KroneAbility.vampire, KroneAbility.doppelganger],
  [KroneAbility.curseWeaver, KroneAbility.necromancer],
];

const _pack4 = [
  [KroneAbility.spy, KroneAbility.shellGamer],
  [KroneAbility.gangBoss, KroneAbility.impostor],
  [KroneAbility.gambler, KroneAbility.coiner],
  [KroneAbility.trapper, KroneAbility.fence],
];
const _pack5 = [
  [KroneAbility.cornucopia, KroneAbility.goldenScepter],
  [KroneAbility.worldKey, KroneAbility.lodestone],
  [KroneAbility.cursedRing, KroneAbility.runeShield],
  [KroneAbility.shackle, KroneAbility.banSeal],
];
const _pack6 = [
  [KroneAbility.courier, KroneAbility.postStation],
  [KroneAbility.cook, KroneAbility.tavern],
  [KroneAbility.treasury, KroneAbility.schemer],
  [KroneAbility.monastery, KroneAbility.scholar],
];
const _pack7 = [
  [KroneAbility.shipRat, KroneAbility.letterOfMarque],
  [KroneAbility.dinghy, KroneAbility.mutineer],
  [KroneAbility.navigator, KroneAbility.seaDog],
  [KroneAbility.captain, KroneAbility.ricochet],
];
const _pack8 = [
  [KroneAbility.ladderShaft, KroneAbility.goldDwarf],
  [KroneAbility.stubborn, KroneAbility.leadDwarf],
  [KroneAbility.hotSpring, KroneAbility.silverDwarf],
  [KroneAbility.echo, KroneAbility.ironDwarf],
];
const _pack9 = [
  [KroneAbility.blackCat, KroneAbility.sphinx],
  [KroneAbility.midnight, KroneAbility.secretPassage],
  [KroneAbility.mindReader, KroneAbility.privyCouncil],
  [KroneAbility.secretSociety, KroneAbility.abyss],
];
const _pack10 = [
  [KroneAbility.tallier, KroneAbility.conqueror],
  [KroneAbility.rebel, KroneAbility.tyrant],
  [KroneAbility.seer, KroneAbility.duelist],
  [KroneAbility.moonTemple, KroneAbility.sunTemple],
];

/// Je Pack die Buben, einer für alle oder je Farbe (Herz, Karo, Kreuz, Pik),
/// dann je Farbe Dame und König, dann die Joker.
const _packs = [
  (
    [KroneAbility.goblin],
    _pack1,
    [KroneAbility.shifter, KroneAbility.jailer, KroneAbility.dragon],
  ),
  (
    [KroneAbility.sailor],
    _pack2,
    [KroneAbility.kraken, KroneAbility.maelstrom, KroneAbility.siren],
  ),
  (
    [KroneAbility.skeleton],
    _pack3,
    [KroneAbility.willOWisp, KroneAbility.ward, KroneAbility.reaper],
  ),
  (
    [KroneAbility.rogue],
    _pack4,
    [
      KroneAbility.traitor,
      KroneAbility.graveRobber,
      KroneAbility.stringPuller,
    ],
  ),
  (
    [
      KroneAbility.wingedShoes,
      KroneAbility.magicMirror,
      KroneAbility.strengthBelt,
      KroneAbility.snakeDagger,
    ],
    _pack5,
    [
      KroneAbility.warBanner,
      KroneAbility.berserkerAxe,
      KroneAbility.twinBlade,
    ],
  ),
  (
    [
      KroneAbility.tiltyard,
      KroneAbility.fairyGrove,
      KroneAbility.cityWall,
      KroneAbility.barracks,
    ],
    _pack6,
    [
      KroneAbility.dungeon,
      KroneAbility.masterBuilder,
      KroneAbility.basilisk,
    ],
  ),
  (
    [
      KroneAbility.lookout,
      KroneAbility.boatswain,
      KroneAbility.gunner,
      KroneAbility.anchorWatch,
    ],
    _pack7,
    [
      KroneAbility.giantPirate,
      KroneAbility.pirateTreasure,
      KroneAbility.blackSpot,
    ],
  ),
  (
    [
      KroneAbility.goldVein,
      KroneAbility.caveIn,
      KroneAbility.mineLift,
      KroneAbility.mineRescue,
    ],
    _pack8,
    [
      KroneAbility.pitLord,
      KroneAbility.rockfall,
      KroneAbility.aftershock,
    ],
  ),
  (
    [KroneAbility.masked],
    _pack9,
    [
      KroneAbility.phantom,
      KroneAbility.seventhSense,
      KroneAbility.nameless,
    ],
  ),
  (
    [KroneAbility.bannerman],
    _pack10,
    [
      KroneAbility.archmage,
      KroneAbility.minotaur,
      KroneAbility.hydra,
    ],
  ),
];

/// Aus so vielen Packs haben die Karten schon Fähigkeiten.
const int kronePacksWithAbilities = 10;

/// Was sich hinter dem Namenlosen verbergen kann: jede andere Fähigkeit eines
/// Jokers.
final List<KroneAbility> kroneMasks = List.unmodifiable([
  for (final (_, _, jokers) in _packs)
    for (final ability in jokers)
      if (ability != KroneAbility.nameless) ability,
]);

final List<KroneAbility?> _abilities = [
  for (final card in kroneDeck) _abilityOf(card),
];

/// Nur für Tests: Die Karten aus [pack] haben keine Fähigkeiten mehr.
void kroneBlankPack(int pack) {
  for (final card in kroneDeck) {
    if (kronePackOf(card) == pack) _abilities[card.id] = null;
  }
}

KroneAbility? _abilityOf(Card card) {
  final pack = kronePackOf(card);
  if (pack > _packs.length) return null;
  final (jacks, court, jokers) = _packs[pack - 1];
  int row() => switch (card.suit) {
        Suit.hearts => 0,
        Suit.diamonds => 1,
        Suit.clubs => 2,
        _ => 3,
      };
  return switch (card.rank) {
    Rank.jack => jacks[row() % jacks.length],
    Rank.queen => court[row()][0],
    Rank.king => court[row()][1],
    Rank.joker => jokers[card.id % cardsPerPack - 52],
    _ => null,
  };
}

/// Die Fähigkeit, die [card] von Haus aus hat; `null` bei Karten ohne
/// Fähigkeit.
KroneAbility? kroneAbilityOf(Card card) => _abilities[card.id];

/// Karten, die man weder verschenkt noch freiwillig ablegt.
bool kronePurelyNegative(Card card) =>
    kroneAbilityOf(card)?.isPurelyNegative ?? false;

/// Klabautermann, Unglücksring, Piratenschatz und Sphinx liegen offen vor ihrem
/// Besitzer, zählen aber zu seiner Hand.
bool kroneLiesOpen(Card card) => const {
      KroneAbility.klabauter,
      KroneAbility.cursedRing,
      KroneAbility.pirateTreasure,
      KroneAbility.sphinx,
    }.contains(kroneAbilityOf(card));

/// Dem Basilisken kann keine Fähigkeit etwas anhaben.
bool kroneUntouchable(Card card) =>
    kroneAbilityOf(card) == KroneAbility.basilisk;

/// Ob ein Verbot von [banned] auch [card] trifft. Zahlen, Ass und 2 sind in
/// allen Packs gleich, Bildkarten und Joker gibt es nur einmal.
bool kroneSameCard(Card banned, Card card) =>
    banned == card ||
    (_isPlainRank(card.rank) &&
        banned.rank == card.rank &&
        banned.suit == card.suit);

bool _isPlainRank(Rank rank) =>
    rank < Rank.jack || rank == Rank.ace || rank == Rank.two;
