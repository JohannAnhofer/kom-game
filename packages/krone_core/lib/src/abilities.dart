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

/// Die Fähigkeiten der Karten, bisher die aus den Packs 1 bis 3. Name und Text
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
  frostwolf(
    'Frostwolf',
    [KroneKind.support],
    KroneUse.counts,
    'Jeder Frostwolf erhöht alle Buben, die du mit ihm legst, um eins. Einer '
        'allein zählt also schon als Dame.',
  ),
  forger(
    'Fälscherin',
    [KroneKind.counter],
    KroneUse.held,
    'Solange du die Fälscherin auf der Hand hast: Fordert jemand eine Karte '
        'von dir, gibst du ihm eine beliebige andere, nur keine negative.',
  ),
  merchant(
    'Händlerin',
    [KroneKind.demand],
    KroneUse.acts,
    'Gib einem Mitspieler eine deiner Karten. Er muss dir dafür eine höhere '
        'geben. Hat er keine, gibt er eine seiner höchsten. Die Fähigkeit der '
        'Karte ist erneuert.',
    doubles: true,
  ),
  shieldmaiden(
    'Schildmaid',
    [KroneKind.counter],
    KroneUse.acts,
    'Sie bleibt vor dir liegen. Trifft dich ein Angriff, eine Forderkarte oder '
        'etwas Negatives, kannst du es mit ihr abwehren. Danach schützt sie '
        'dich so viele Runden, wie der Vierer-Würfel zeigt, vor den Fähigkeiten '
        'der anderen. Eine 1 zählt als 5.',
    once: true,
  ),
  herald(
    'Heroldin',
    [KroneKind.support],
    KroneUse.held,
    'Wer sie hat, legt sie zu Beginn der Runde ab und spielt an. Das kann '
        'niemand verhindern.',
    once: true,
  ),
  breaker(
    'Bannmeister',
    [KroneKind.counter],
    KroneUse.acts,
    'Bestimme bis zu zwei Karten mit Fähigkeit, egal wo sie sind. Sie '
        'verlieren sie für den Rest der Runde. Was sie gerade bewirken, endet '
        'sofort.',
    doubles: true,
  ),
  gravedigger(
    'Totengräber',
    [KroneKind.support],
    KroneUse.acts,
    'Lege bis zu zwei Handkarten ab oder beliebig viele einer Höhe. Das geht, '
        'wenn du ihn ausspielst, oder nach einem Stich, dann legst du ihn dazu. '
        'Negative Karten kannst du so nicht ablegen.',
    once: true,
  ),
  patron(
    'Gönner',
    [KroneKind.attack],
    KroneUse.acts,
    'Verschenke bis zu drei Handkarten an deine Mitspieler, alle an einen oder '
        'verteilt. Negative Karten kannst du nicht verschenken.',
    doubles: true,
  ),
  plague(
    'Plagegeist',
    [KroneKind.negative],
    KroneUse.held,
    'Er liegt offen vor dir. Solange er da ist, sind alle deine Karten um eins '
        'niedriger. Ausspielen kannst du ihn nur mit höchstens drei Karten auf '
        'der Hand oder wenn du nur noch Könige hast. Oder du setzt eine Runde '
        'aus und gibst ihn danach weiter, aber nicht an den zurück, von dem du '
        'ihn hast.',
    once: true,
  ),
  robber(
    'Räuberhauptmann',
    [KroneKind.demand],
    KroneUse.acts,
    'Ziehe von jedem Mitspieler zwei Karten ab Bube. Behalte beide von einem '
        'Spieler oder höchstens eine von jedem.',
    doubles: true,
  ),
  whirlwind(
    'Wirbelsturm',
    [KroneKind.attack],
    KroneUse.acts,
    'Jeder Mitspieler legt drei Karten ab Bube vor sich, du drei beliebige. Du '
        'siehst sie an und verteilst sie neu. Danach darfst du die Reihenfolge '
        'der Spieler ändern. Sie gilt bis zum Ende der Runde.',
    doubles: true,
  ),
  puppeteer(
    'Puppenspieler',
    [KroneKind.attack],
    KroneUse.acts,
    'Bestimme einen Mitspieler. Bis zum nächsten Stich siehst du seine Karten '
        'und spielst für ihn, höchstens zwei Karten. Nach dem Stich darfst du '
        'auch eine seiner Fähigkeiten nutzen. Hast du keine Karten mehr, endet '
        'das sofort.',
    doubles: true,
  ),

  // --- Pack 3 --------------------------------------------------------------
  imp(
    'Bergwicht',
    [KroneKind.support],
    KroneUse.counts,
    'Je zwei Bergwichte erhöhen alle Buben, die du mit ihnen legst, um eins. '
        'Statt zu erhöhen kann einer von ihnen als zwei Buben zählen.',
  ),
  sleeper(
    'Schlafmütze',
    [KroneKind.negative],
    KroneUse.acts,
    'Spielst du sie aus, wirfst du den Vierer-Würfel. So viele Runden bist du '
        'selbst gesperrt.',
    once: true,
  ),
  alchemist(
    'Alchemistin',
    [KroneKind.support],
    KroneUse.acts,
    'Nach dem Stich bleibt sie vor dir liegen. Die nächste Fähigkeit, die du '
        'nutzt, wirkt doppelt so lange oder doppelt so stark. Bringt das bei '
        'ihr nichts, wartet die Alchemistin auf die nächste.',
  ),
  hermit(
    'Einsiedlerin',
    [KroneKind.support],
    KroneUse.interlude,
    'Zeige sie nach einem Stich her und setze die nächsten zwei Stiche aus. '
        'Danach ist sie ein Joker, solange die Runde dauert. Du darfst sie auch '
        'mit Damen legen, dann zählen alle als Joker.',
  ),
  poisoner(
    'Giftmischerin',
    [KroneKind.attack],
    KroneUse.acts,
    'Bestimme einen Mitspieler und wirf zwei Vierer-Würfel. Der eine sagt, um '
        'wie viel seine Karten niedriger sind, der andere, wie viele Runden. '
        'Welcher was sagt, bestimmst du. Eine 1 gilt für die Dauer als 5.',
    doubles: true,
  ),
  smith(
    'Waffenschmied',
    [KroneKind.support],
    KroneUse.acts,
    'Wirf zwei Vierer-Würfel. Der eine sagt, um wie viel deine Karten ab der '
        'nächsten Runde höher sind, der andere, wie viele Runden. Welcher was '
        'sagt, bestimmst du. Eine 1 gilt für die Dauer als 5.',
    doubles: true,
  ),
  frostKing(
    'Frostkönig',
    [KroneKind.attack, KroneKind.negative],
    KroneUse.acts,
    'Bestimme einen Mitspieler. Er ist zwei Runden gesperrt, danach der links '
        'von ihm und so weiter, bis jeder einmal dran war. Dich selbst trifft '
        'es nur eine Runde.',
    doubles: true,
  ),
  mimic(
    'Nachahmerin',
    [KroneKind.all],
    KroneUse.counts,
    'Sie hat immer die Fähigkeit, die zuletzt jemand genutzt hat. Waren es '
        'mehrere zugleich, suchst du dir eine aus. Sie verbraucht sich nicht.',
  ),
  knight(
    'Raubritter',
    [KroneKind.demand, KroneKind.support],
    KroneUse.counts,
    'Du kannst ihn zweimal nutzen. Nach einem Stich, wenn du als Erster dran '
        'bist: Fordere von einem Mitspieler eine bestimmte Karte. Hat er sie, '
        'tauscht er sie gegen den Raubritter. Oder beim Ausspielen: Er und die '
        'Könige, die du mit ihm legst, zählen als 2. Fordern kann nur, wer ihn '
        'von Anfang an hat.',
    doubles: true,
  ),
  mermaid(
    'Nixe',
    [KroneKind.counter, KroneKind.attack, KroneKind.negative],
    KroneUse.acts,
    'Die Nixe und die Joker, die du mit ihr legst, stechen alles außer der '
        'Wächterin. Danach bestimmst du, welche Höhe sie haben, von 3 bis Ass. '
        'Wer in diesem Stich noch stechen kann, muss es auch tun.',
  ),
  ember(
    'Glutgeist',
    [KroneKind.counter, KroneKind.attack],
    KroneUse.acts,
    'Wirf den Vierer-Würfel und wähle vorher, was so viele Runden lang gilt: '
        'Deine Mitspieler können keine Fähigkeiten nutzen, oder negative '
        'Fähigkeiten treffen dich nicht.',
    doubles: true,
  ),
  glutton(
    'Vielfraß',
    [KroneKind.attack],
    KroneUse.acts,
    'Jeder Mitspieler zeigt dir seine zwei höchsten Karten. Du bestimmst, '
        'welche von beiden er ablegen muss.',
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

  /// Kann durch die Alchemistin doppelt wirken.
  final bool doubles;

  /// „Angriff, Negativ“.
  String get kindLabel => kinds.map((k) => k.label).join(', ');

  /// Ausschließlich negativ: lässt sich weder verschenken noch verbieten und
  /// wirkt immer.
  bool get isPurelyNegative => kinds.length == 1 && isNegative;

  bool get isNegative => kinds.contains(KroneKind.negative);

  /// Die Schildmaid kann sie abwehren.
  bool get isHostile =>
      isNegative ||
      kinds.contains(KroneKind.attack) ||
      kinds.contains(KroneKind.demand);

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
  [KroneAbility.forger, KroneAbility.breaker],
  [KroneAbility.merchant, KroneAbility.gravedigger],
  [KroneAbility.shieldmaiden, KroneAbility.patron],
  [KroneAbility.herald, KroneAbility.plague],
];
const _pack3 = [
  [KroneAbility.sleeper, KroneAbility.smith],
  [KroneAbility.alchemist, KroneAbility.frostKing],
  [KroneAbility.hermit, KroneAbility.mimic],
  [KroneAbility.poisoner, KroneAbility.knight],
];

/// Je Pack die Buben, dann je Farbe (Herz, Karo, Kreuz, Pik) Dame und König,
/// dann die Joker.
const _packs = [
  (
    KroneAbility.goblin,
    _pack1,
    [KroneAbility.shifter, KroneAbility.jailer, KroneAbility.dragon],
  ),
  (
    KroneAbility.frostwolf,
    _pack2,
    [KroneAbility.robber, KroneAbility.whirlwind, KroneAbility.puppeteer],
  ),
  (
    KroneAbility.imp,
    _pack3,
    [KroneAbility.mermaid, KroneAbility.ember, KroneAbility.glutton],
  ),
];

/// Aus so vielen Packs haben die Karten schon Fähigkeiten.
const int kronePacksWithAbilities = 3;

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
    Rank.jack => jacks,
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

/// Der Plagegeist liegt offen vor seinem Besitzer.
bool kroneLiesOpen(Card card) => kroneAbilityOf(card) == KroneAbility.plague;

/// Ob ein Verbot von [banned] auch [card] trifft. Zahlen, Ass und 2 sind in
/// allen Packs gleich, Bildkarten und Joker gibt es nur einmal.
bool kroneSameCard(Card banned, Card card) =>
    banned == card ||
    (_isPlainRank(card.rank) &&
        banned.rank == card.rank &&
        banned.suit == card.suit);

bool _isPlainRank(Rank rank) =>
    rank < Rank.jack || rank == Rank.ace || rank == Rank.two;
