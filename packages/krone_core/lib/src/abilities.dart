import 'package:card_core/card_core.dart';

import 'rules.dart';

/// Art einer Fähigkeit.
enum KroneKind {
  attack('Angriff'),
  counter('Konter'),
  support('Unterstützung'),
  demand('Forderkarte'),
  negative('Negativ'),
  all('Alles');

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
}

/// Die Fähigkeiten der Karten, bisher die aus den Packs 1 bis 5. Name und Text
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
        'Stich nicht mehr dran und in der Runde darauf gesperrt.',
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
        'sofort. Du darfst ihn auch legen, wenn du gesperrt bist.',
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
    'Bestimme bis zu zwei Karten mit Fähigkeit, egal wo sie sind. Sie '
        'verlieren sie für den Rest der Runde. Was sie gerade bewirken, endet '
        'sofort.',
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
    'Bestimme einen Mitspieler. Er ist zwei Runden gesperrt, danach der links '
        'von ihm und so weiter, bis jeder einmal dran war. Dich selbst trifft '
        'es nur eine Runde.',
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
        'beim Legen zählt, kann er nicht verhindern.',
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
        stringPuller => 1,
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
];

/// Aus so vielen Packs haben die Karten schon Fähigkeiten.
const int kronePacksWithAbilities = 5;

final List<KroneAbility?> _abilities = [
  for (final card in kroneDeck) _abilityOf(card),
];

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

/// Klabautermann und Unglücksring liegen offen vor ihrem Besitzer, zählen aber
/// zu seiner Hand.
bool kroneLiesOpen(Card card) => const {
      KroneAbility.klabauter,
      KroneAbility.cursedRing,
    }.contains(kroneAbilityOf(card));

/// Ob ein Verbot von [banned] auch [card] trifft. Zahlen, Ass und 2 sind in
/// allen Packs gleich, Bildkarten und Joker gibt es nur einmal.
bool kroneSameCard(Card banned, Card card) =>
    banned == card ||
    (_isPlainRank(card.rank) &&
        banned.rank == card.rank &&
        banned.suit == card.suit);

bool _isPlainRank(Rank rank) =>
    rank < Rank.jack || rank == Rank.ace || rank == Rank.two;
