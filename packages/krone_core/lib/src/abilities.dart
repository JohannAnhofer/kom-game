import 'package:card_core/card_core.dart';

import 'rules.dart';

/// Art einer Fähigkeit.
enum KroneKind {
  attack('Angriff', 'Attack'),
  counter('Konter', 'Counter'),
  support('Unterstützung', 'Support'),
  demand('Forderkarte', 'Demand'),
  negative('Negativ', 'Negative'),
  all('Alles', 'Wild'),
  place('Ort', 'Place'),
  event('Ereignis', 'Event'),
  statue('Zwergenstatue', 'Dwarf statue');

  const KroneKind(this._german, this._english);
  final String _german;
  final String _english;
  String get label => tr(_german, _english);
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
    'Goblin',
    [KroneKind.support],
    KroneUse.counts,
    'Ein Kobold zählt als zwei Buben, wenn du willst. Einer sticht also auch '
        'ein Paar.',
    'A goblin counts as two jacks if you like. So one of them can beat '
        'a pair, too.',
  ),
  juggler(
    'Gauklerin',
    'Juggler',
    [KroneKind.support],
    KroneUse.counts,
    'Du kannst die Gauklerin zu jeder anderen Höhe dazulegen. Dann zählt sie '
        'als eine Karte davon.',
    'You can add the juggler to any other rank. She then counts as one '
        'more card of it.',
  ),
  huntress(
    'Jägerin',
    'Huntress',
    [KroneKind.attack],
    KroneUse.acts,
    'Überspringe beliebig viele Spieler direkt nach dir. Sie sind in diesem '
        'Stich nicht mehr dran und in der Runde darauf gesperrt. Solange du im '
        'Stich noch nichts gelegt und nicht gepasst hast, darfst du sie auch '
        'legen, wenn jemand anderes dran ist, außer der Stich hat noch gar '
        'nicht begonnen. Dann überspringst du statt dessen alle, die vor dir '
        'dran gewesen wären.',
    'Skip as many players directly after you as you like. They get no '
        'more turn in this trick and are locked in the round after it. As '
        'long as you have neither played nor passed in the trick, you may '
        "also play her when it is someone else's turn, unless the trick "
        'has not started yet. In that case you skip everyone who would '
        'have had a turn before you instead.',
    doubles: true,
  ),
  guard(
    'Wächterin',
    'Guardian',
    [KroneKind.counter],
    KroneUse.acts,
    'Die Wächterin und alle Karten, die du mit ihr legst, können nicht '
        'gestochen werden, auch nicht vom Drachen.',
    'The guardian and all cards you play with her cannot be beaten, '
        'not even by the dragon.',
  ),
  thief(
    'Diebin',
    'Thief',
    [KroneKind.support],
    KroneUse.acts,
    'Am Ende des Stichs darfst du eine Karte daraus auf die Hand nehmen, egal '
        'von wem. Die Diebin selbst nur, wenn sie gestochen wurde.',
    'At the end of the trick you may take one card from it into your '
        'hand, no matter whose. The thief herself only if she was beaten.',
    doubles: true,
  ),
  judge(
    'Richter',
    'Judge',
    [KroneKind.counter],
    KroneUse.acts,
    'Bestimme eine Karte und wirf den Achter-Würfel. So viele Runden lang darf '
        'sie niemand ausspielen. Bei Zahlen, Ass und 2 gilt das für alle Packs.',
    'Choose a card and roll the eight-sided die. Nobody may play that '
        'card for that many rounds. For numbers, aces and 2s this applies '
        'to all packs.',
    doubles: true,
  ),
  collector(
    'Zöllner',
    'Toll Collector',
    [KroneKind.demand],
    KroneUse.interlude,
    'Nach einem Stich, wenn du als Erster dran bist: Gib den Zöllner einem '
        'Mitspieler. Du bekommst dafür seine höchste Karte, und ihre Fähigkeit '
        'ist erneuert.',
    'After a trick, if it is your turn first: give the toll collector '
        'to another player. In return you get their highest card, and its '
        'ability is renewed.',
    doubles: true,
  ),
  revenant(
    'Wiedergänger',
    'Revenant',
    [KroneKind.support],
    KroneUse.acts,
    'Am Ende des Stichs darfst du ihn zurücknehmen, auch wenn er gestochen '
        'wurde. Hat ihn niemand gestochen, darfst du auch die Könige nehmen, die '
        'du mit ihm gelegt hast, und eine Karte der anderen.',
    'At the end of the trick you may take him back, even if he was '
        'beaten. If nobody beat him, you may also take the kings you '
        'played with him and one card from the others.',
    doubles: true,
  ),
  giant(
    'Riese',
    'Giant',
    [KroneKind.counter],
    KroneUse.counts,
    'Allein gelegt sticht der Riese beliebig viele Karten. Höher sein muss er '
        'trotzdem. Danach gilt weiter die Anzahl vom Anfang.',
    'Played alone, the giant beats any number of cards. He still has '
        'to be higher. After that, the original number of cards applies '
        'again.',
  ),
  shifter(
    'Gestaltwandler',
    'Shapeshifter',
    [KroneKind.all],
    KroneUse.counts,
    'Du kannst ihn als eine Karte legen, die in dieser Runde schon gespielt '
        'wurde, nur nicht als Joker. Hat sie eine Fähigkeit, bekommt er sie und '
        'darf dabei ein Joker bleiben.',
    'You can play him as a card that has already been played this '
        'round, just not as a joker. If it has an ability, he gains it and '
        'may stay a joker while using it.',
  ),
  jailer(
    'Kerkermeister',
    'Jailer',
    [KroneKind.attack],
    KroneUse.acts,
    'Bestimme einen Mitspieler und wirf den Sechser-Würfel. So viele Runden '
        'ist er gesperrt. Hast du keine Karten mehr, ist er sofort frei.',
    'Choose another player and roll the six-sided die. They are locked '
        'for that many rounds. If you run out of cards, they are free at '
        'once.',
    doubles: true,
  ),
  dragon(
    'Drache',
    'Dragon',
    [KroneKind.counter],
    KroneUse.acts,
    'Der Drache und die Joker, die du mit ihm legst, stechen auch Joker. Was '
        'die anderen in diesem Stich mit Fähigkeiten bewirkt haben, endet '
        'sofort, nur ihre Orte bleiben. Auch Karten, die in diesem Stich '
        'verboten wurden, darfst du mit ihm legen, sogar ihn selbst. Gegen eine Sperre hilft er nur im '
        'selben Stich wie die sperrende Karte.',
    'The dragon and the jokers you play with him beat jokers, too. '
        'Whatever the others have caused with abilities in this trick ends '
        'at once, only their places stay. You may also play cards with him '
        'that were banned in this trick, even the dragon himself. Against '
        'a lock he only helps in the same trick as the locking card.',
  ),

  // --- Pack 2 --------------------------------------------------------------
  sailor(
    'Matrose',
    'Sailor',
    [KroneKind.support],
    KroneUse.counts,
    'Jeder Matrose erhöht alle Buben, die du mit ihm legst, um eins. Einer '
        'allein zählt also schon als Dame.',
    'Each sailor raises all jacks you play with him by one. So a '
        'single one already counts as a queen.',
  ),
  smuggler(
    'Schmugglerin',
    'Smuggler',
    [KroneKind.counter],
    KroneUse.held,
    'Solange du die Schmugglerin auf der Hand hast: Fordert jemand eine Karte '
        'von dir, gibst du ihm eine beliebige andere, nur keine negative.',
    'As long as you hold the smuggler: if someone demands a card from '
        'you, you give them any other card, just not a negative one.',
  ),
  fishmonger(
    'Fischhändlerin',
    'Fishmonger',
    [KroneKind.demand],
    KroneUse.acts,
    'Gib einem Mitspieler eine deiner Karten. Er muss dir dafür eine höhere '
        'geben. Hat er keine, gibt er eine seiner höchsten. Die Fähigkeit der '
        'Karte ist erneuert.',
    'Give one of your cards to another player. They must give you a '
        'higher one in return. If they have none, they give one of their '
        "highest. The card's ability is renewed.",
    doubles: true,
  ),
  figurehead(
    'Galionsfigur',
    'Figurehead',
    [KroneKind.counter],
    KroneUse.acts,
    'Sie bleibt vor dir liegen. Trifft dich ein Angriff, eine Forderkarte oder '
        'etwas Negatives, kannst du es mit ihr abwehren. Danach schützt sie '
        'dich so viele Runden, wie der Vierer-Würfel zeigt, vor den Fähigkeiten '
        'der anderen. Eine 1 zählt als 5.',
    'She stays in front of you. If an attack, a demand or something '
        'negative hits you, you can fend it off with her. After that she '
        'protects you from the abilities of the others for as many rounds '
        'as the four-sided die shows. A 1 counts as 5.',
    once: true,
  ),
  pilot(
    'Lotsin',
    'Pilot',
    [KroneKind.support],
    KroneUse.held,
    'Wer sie hat, legt sie zu Beginn der Runde ab und spielt an. Das kann '
        'niemand verhindern.',
    'Whoever has her discards her at the start of the round and leads. '
        'Nobody can prevent that.',
    once: true,
  ),
  breakwater(
    'Wellenbrecher',
    'Breakwater',
    [KroneKind.counter],
    KroneUse.acts,
    'Bestimme bis zu zwei Karten mit Fähigkeit, egal wo sie sind, nur keine '
        'Orte. Sie verlieren sie für den Rest der Runde. Was sie gerade '
        'bewirken, endet sofort.',
    'Choose up to two cards with an ability, no matter where they are, '
        'just no places. They lose it for the rest of the round. Whatever '
        'they are causing right now ends at once.',
    doubles: true,
  ),
  loadmaster(
    'Lademeister',
    'Stevedore',
    [KroneKind.support],
    KroneUse.acts,
    'Lege bis zu zwei Handkarten ab oder beliebig viele einer Höhe. Das geht, '
        'wenn du ihn ausspielst, oder nach einem Stich, dann legst du ihn dazu. '
        'Negative Karten kannst du so nicht ablegen.',
    'Discard up to two cards from your hand, or any number of one '
        'rank. You can do this when you play him, or after a trick, in '
        'which case you discard him as well. You cannot get rid of '
        'negative cards this way.',
    once: true,
  ),
  messageBottle(
    'Flaschenpost',
    'Message Bottle',
    [KroneKind.attack],
    KroneUse.acts,
    'Verschenke bis zu drei Handkarten an deine Mitspieler, alle an einen oder '
        'verteilt. Negative Karten kannst du nicht verschenken.',
    'Give away up to three cards from your hand to the other players, '
        'all to one or spread out. You cannot give away negative cards.',
    doubles: true,
  ),
  klabauter(
    'Klabautermann',
    'Klabautermann',
    [KroneKind.negative],
    KroneUse.held,
    'Er liegt offen vor dir. Solange er da ist, sind alle deine Karten um eins '
        'niedriger. Ausspielen kannst du ihn nur mit höchstens drei Karten auf '
        'der Hand oder wenn du nur noch Könige hast. Oder du setzt eine Runde '
        'aus und gibst ihn danach weiter, aber nicht an den zurück, von dem du '
        'ihn hast.',
    'He lies face up in front of you. As long as he is there, all your '
        'cards are one lower. You can only play him with three cards or '
        'fewer in your hand, or when you only have kings left. Or you sit '
        'out a round and pass him on afterwards, but not back to the '
        'player you got him from.',
    once: true,
  ),
  kraken(
    'Krake',
    'Kraken',
    [KroneKind.demand],
    KroneUse.acts,
    'Ziehe von jedem Mitspieler zwei Karten ab Bube. Behalte beide von einem '
        'Spieler oder höchstens eine von jedem.',
    'Draw two cards from jack upwards from each other player. Keep '
        'both from one player, or at most one from each.',
    doubles: true,
  ),
  maelstrom(
    'Mahlstrom',
    'Maelstrom',
    [KroneKind.attack],
    KroneUse.acts,
    'Jeder Mitspieler legt drei Karten ab Bube vor sich, du drei beliebige. Du '
        'siehst sie an und verteilst sie neu. Danach darfst du die Reihenfolge '
        'der Spieler ändern. Sie gilt bis zum Ende der Runde.',
    'Each other player puts down three cards from jack upwards, you '
        'put down any three. You look at them and deal them out again. '
        'After that you may change the order of the players. It lasts '
        'until the end of the round.',
    doubles: true,
  ),
  siren(
    'Sirene',
    'Siren',
    [KroneKind.attack],
    KroneUse.acts,
    'Bestimme einen Mitspieler. Bis zum nächsten Stich siehst du seine Karten '
        'und spielst für ihn, höchstens zwei Karten. Nach dem Stich darfst du '
        'auch eine seiner Fähigkeiten nutzen. Hast du keine Karten mehr, endet '
        'das sofort.',
    'Choose another player. Until the next trick you see their cards '
        'and play for them, two cards at most. After the trick you may '
        'also use one of their abilities. If you run out of cards, this '
        'ends at once.',
    doubles: true,
  ),

  // --- Pack 3 --------------------------------------------------------------
  skeleton(
    'Skelett',
    'Skeleton',
    [KroneKind.support],
    KroneUse.counts,
    'Je zwei Skelette erhöhen alle Buben, die du mit ihnen legst, um eins. '
        'Statt zu erhöhen kann eines von ihnen als zwei Buben zählen.',
    'Every two skeletons raise all jacks you play with them by one. '
        'Instead of raising, one of them can count as two jacks.',
  ),
  apprentice(
    'Zauberlehrling',
    'Apprentice',
    [KroneKind.negative],
    KroneUse.acts,
    'Spielst du ihn aus, wirfst du den Vierer-Würfel. So viele Runden bist du '
        'selbst gesperrt.',
    'When you play him, you roll the four-sided die. You are locked '
        'yourself for that many rounds.',
    once: true,
  ),
  darkMage(
    'Schwarzmagierin',
    'Dark Sorceress',
    [KroneKind.support],
    KroneUse.acts,
    'Nach dem Stich bleibt sie vor dir liegen. Die nächste Fähigkeit, die du '
        'nutzt, wirkt doppelt so lange oder doppelt so stark. Bringt das bei '
        'ihr nichts, wartet die Schwarzmagierin auf die nächste.',
    'After the trick she stays in front of you. The next ability you '
        'use works twice as long or twice as strongly. If that makes no '
        'difference to it, the dark sorceress waits for the next one.',
  ),
  vampire(
    'Vampirin',
    'Vampire',
    [KroneKind.support],
    KroneUse.interlude,
    'Zeige sie nach einem Stich her und setze die nächsten zwei Stiche aus. '
        'Danach ist sie ein Joker, solange die Runde dauert. Du darfst sie auch '
        'mit Damen legen, dann zählen alle als Joker.',
    'Reveal her after a trick and sit out the next two tricks. After '
        'that she is a joker for as long as the round lasts. You may also '
        'play her with queens, then all of them count as jokers.',
  ),
  curseWeaver(
    'Fluchweberin',
    'Curse Weaver',
    [KroneKind.attack],
    KroneUse.acts,
    'Bestimme einen Mitspieler und wirf zwei Vierer-Würfel. Der eine sagt, um '
        'wie viel seine Karten niedriger sind, der andere, wie viele Runden. '
        'Welcher was sagt, bestimmst du. Eine 1 gilt für die Dauer als 5.',
    'Choose another player and roll two four-sided dice. One says how '
        'much lower their cards are, the other for how many rounds. You '
        'decide which is which. A 1 counts as 5 for the duration.',
    doubles: true,
  ),
  warlock(
    'Hexenmeister',
    'Warlock',
    [KroneKind.support],
    KroneUse.acts,
    'Wirf zwei Vierer-Würfel. Der eine sagt, um wie viel deine Karten ab der '
        'nächsten Runde höher sind, der andere, wie viele Runden. Welcher was '
        'sagt, bestimmst du. Eine 1 gilt für die Dauer als 5.',
    'Roll two four-sided dice. One says how much higher your cards are '
        'from the next round on, the other for how many rounds. You decide '
        'which is which. A 1 counts as 5 for the duration.',
    doubles: true,
  ),
  poltergeist(
    'Poltergeist',
    'Poltergeist',
    [KroneKind.attack, KroneKind.negative],
    KroneUse.acts,
    'Bestimme, wen es zuerst trifft, auch dich selbst. Er ist zwei Runden '
        'gesperrt, danach der links von ihm und so weiter, bis jeder einmal '
        'dran war. Dich selbst trifft es nur eine Runde.',
    'Choose who is hit first, yourself included. They are locked for '
        'two rounds, then the player to their left, and so on, until '
        'everyone has had their share. You yourself are only hit for one '
        'round.',
    doubles: true,
  ),
  doppelganger(
    'Doppelgänger',
    'Doppelganger',
    [KroneKind.all],
    KroneUse.counts,
    'Er hat immer die Fähigkeit, die zuletzt jemand genutzt hat. Waren es '
        'mehrere zugleich, suchst du dir eine aus. Er verbraucht sich nicht.',
    'He always has the ability that someone used last. If there were '
        'several at once, you pick one. He is never used up.',
  ),
  necromancer(
    'Totenbeschwörer',
    'Necromancer',
    [KroneKind.demand, KroneKind.support],
    KroneUse.counts,
    'Du kannst ihn zweimal nutzen. Nach einem Stich, wenn du als Erster dran '
        'bist: Fordere von einem Mitspieler eine bestimmte Karte. Hat er sie, '
        'tauscht er sie gegen den Totenbeschwörer. Oder beim Ausspielen: Er '
        'und die Könige, die du mit ihm legst, zählen als 2. Fordern kann nur, '
        'wer ihn von Anfang an hat.',
    'You can use him twice. After a trick, if it is your turn first: '
        'demand a certain card from another player. If they have it, they '
        'swap it for the necromancer. Or when you play him: he and the '
        'kings you play with him count as 2s. Only the player who had him '
        'from the start can make the demand.',
    doubles: true,
  ),
  willOWisp(
    'Irrlicht',
    "Will-o'-the-Wisp",
    [KroneKind.counter, KroneKind.attack, KroneKind.negative],
    KroneUse.acts,
    'Das Irrlicht und die Joker, die du mit ihm legst, stechen alles außer der '
        'Wächterin. Danach bestimmst du, welche Höhe sie haben, von 3 bis Ass. '
        'Wer in diesem Stich noch stechen kann, muss es auch tun.',
    "The will-o'-the-wisp and the jokers you play with it beat "
        'everything except the guardian. Then you decide which rank they '
        'have, from 3 to ace. Whoever can still beat them in this trick '
        'has to.',
  ),
  ward(
    'Bannkreis',
    'Magic Circle',
    [KroneKind.counter, KroneKind.attack],
    KroneUse.acts,
    'Wirf den Vierer-Würfel und wähle vorher, was so viele Runden lang gilt: '
        'Deine Mitspieler können keine Fähigkeiten nutzen, oder negative '
        'Fähigkeiten treffen dich nicht.',
    'Roll the four-sided die, but first choose what applies for that '
        'many rounds: the other players cannot use abilities, or negative '
        'abilities do not affect you.',
    doubles: true,
  ),
  reaper(
    'Sensenmann',
    'Grim Reaper',
    [KroneKind.attack],
    KroneUse.acts,
    'Jeder Mitspieler zeigt dir seine zwei höchsten Karten. Du bestimmst, '
        'welche von beiden er ablegen muss.',
    'Each other player shows you their two highest cards. You decide '
        'which of the two they have to discard.',
    doubles: true,
  ),

  // --- Pack 4 --------------------------------------------------------------
  rogue(
    'Halunke',
    'Scoundrel',
    [KroneKind.support],
    KroneUse.counts,
    'Je zwei Halunken erhöhen alle Buben, die du mit ihnen legst, um eins, '
        'ebenso ein Halunke mit einem Skelett. Statt zu erhöhen kann einer von '
        'ihnen als zwei Buben zählen.',
    'Every two scoundrels raise all jacks you play with them by one, '
        'and so does one scoundrel with a skeleton. Instead of raising, '
        'one of them can count as two jacks.',
  ),
  spy(
    'Spionin',
    'Spy',
    [KroneKind.attack],
    KroneUse.acts,
    'Du siehst dir die Karten aller Mitspieler an.',
    'You look at the cards of all other players.',
  ),
  gangBoss(
    'Bandenchefin',
    'Gang Boss',
    [KroneKind.support],
    KroneUse.counts,
    'Je zwei Damen, die du mit ihr legst, sie selbst mitgezählt, erhöhen alle '
        'diese Karten um eins. Zwei Damen zählen also als zwei Könige.',
    'Every two queens you play with her, herself included, raise all '
        'these cards by one. So two queens count as two kings.',
  ),
  gambler(
    'Glücksspielerin',
    'Gambler',
    [KroneKind.attack, KroneKind.negative],
    KroneUse.acts,
    'Wirf den Sechser-Würfel. Bei 1 oder 2 bist du selbst gesperrt, bei 3 oder '
        '4 ein Mitspieler deiner Wahl, bei 5 oder 6 alle Mitspieler. Ungerade '
        'Zahlen sperren für eine Runde, gerade für zwei.',
    'Roll the six-sided die. On 1 or 2 you are locked yourself, on 3 '
        'or 4 another player of your choice, on 5 or 6 all other players. '
        'Odd numbers lock for one round, even ones for two.',
    doubles: true,
  ),
  trapper(
    'Fallenstellerin',
    'Trapper',
    [KroneKind.attack],
    KroneUse.acts,
    'Der Nächste, der Karten von dir sticht, ist zwei Runden gesperrt.',
    'The next player to beat cards of yours is locked for two rounds.',
    doubles: true,
  ),
  shellGamer(
    'Hütchenspieler',
    'Shell Gamer',
    [KroneKind.support],
    KroneUse.acts,
    'Bestimme zwei gleich hohe Karten mit Fähigkeit, die du oder deine '
        'Mitspieler auf der Hand haben. Sie tauschen ihre Fähigkeiten. Rein '
        'negative Karten kannst du nicht wählen.',
    'Choose two cards of the same rank with an ability that you or the '
        'other players hold. They swap their abilities. You cannot choose '
        'purely negative cards.',
  ),
  impostor(
    'Hochstapler',
    'Impostor',
    [KroneKind.support],
    KroneUse.counts,
    'Er zählt als eine, zwei, drei oder vier Karten, wie du willst. Außerdem '
        'sticht er auch Karten, die genauso hoch sind wie er.',
    'He counts as one, two, three or four cards, as you like. He also '
        'beats cards of the same rank as himself.',
  ),
  coiner(
    'Falschmünzer',
    'Counterfeiter',
    [KroneKind.counter],
    KroneUse.acts,
    'Bestimme eine Farbe und wirf den Vierer-Würfel. So viele Runden zählen '
        'Karten dieser Farbe bei deinen Mitspielern nicht zur Anzahl, und ihre '
        'Fähigkeiten können sie nicht nutzen.',
    'Choose a suit and roll the four-sided die. For that many rounds, '
        "the other players' cards of that suit do not count towards the "
        'number, and they cannot use the abilities of those cards.',
    doubles: true,
  ),
  fence(
    'Hehler',
    'Fence',
    [KroneKind.attack],
    KroneUse.acts,
    'Am Ende des Stichs darfst du die Karten daraus an deine Mitspieler '
        'verteilen, so viele du willst. Ihre Fähigkeiten sind erneuert.',
    'At the end of the trick you may hand out its cards to the other '
        'players, as many as you like. Their abilities are renewed.',
  ),
  traitor(
    'Verräter',
    'Traitor',
    [KroneKind.negative],
    KroneUse.held,
    'Solange du ihn auf der Hand hast, kannst du nur Fähigkeiten nutzen, die '
        'negativ sind.',
    'As long as you hold him, you can only use abilities that are '
        'negative.',
    once: true,
  ),
  graveRobber(
    'Grabräuber',
    'Grave Robber',
    [KroneKind.support],
    KroneUse.acts,
    'Nimm eine Karte aus den bisherigen Stichen auf die Hand. Ihre Fähigkeit '
        'ist erneuert.',
    'Take a card from the tricks so far into your hand. Its ability is '
        'renewed.',
    doubles: true,
  ),
  stringPuller(
    'Drahtzieher',
    'Puppet Master',
    [KroneKind.attack],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Spielt ein Mitspieler eine Karte mit Fähigkeit '
        'aus, bei der es etwas zu bestimmen gibt, bestimmst du statt ihm. Das '
        'geht bei jedem einmal, bei der ersten oder erst bei der zweiten. Hast '
        'du keine Karten mehr, ist es vorbei.',
    'He stays in front of you. When another player plays a card with '
        'an ability that involves a choice, you make the choice instead of '
        'them. This works once with each player, the first time or only '
        'the second time. It ends when you run out of cards.',
  ),

  // --- Pack 5 --------------------------------------------------------------
  wingedShoes(
    'Flügelschuhe',
    'Winged Shoes',
    [KroneKind.support],
    KroneUse.acts,
    'Sie bleiben vor dir liegen. Hast du in einem Stich Karten gelegt und '
        'jemand hat sie gestochen, kannst du die Schuhe am Ende ablegen und '
        'gewinnst den Stich trotzdem.',
    'They stay in front of you. If you have played cards in a trick '
        'and someone has beaten them, you can discard the shoes at the end '
        'and win the trick anyway.',
  ),
  magicMirror(
    'Zauberspiegel',
    'Magic Mirror',
    [KroneKind.support],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Zweimal kannst du damit Karten legen, als wäre '
        'es eine mehr, auch beide Male zugleich.',
    'It stays in front of you. Twice you can use it to play cards as '
        'if there were one more of them, even both times at once.',
  ),
  strengthBelt(
    'Kraftgürtel',
    'Strength Belt',
    [KroneKind.support],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Zweimal kannst du damit deine Karten beim Legen '
        'um eins erhöhen, auch beide Male zugleich.',
    'It stays in front of you. Twice you can use it to raise your '
        'cards by one when you play them, even both times at once.',
  ),
  snakeDagger(
    'Schlangendolch',
    'Snake Dagger',
    [KroneKind.attack],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Zweimal, wenn du jemandes Karten stichst, '
        'kannst du ihn für eine Runde sperren, auch beide Male zugleich.',
    "It stays in front of you. Twice, when you beat someone's cards, "
        'you can lock them for one round, even both times at once.',
  ),
  cornucopia(
    'Füllhorn',
    'Cornucopia',
    [KroneKind.attack],
    KroneUse.acts,
    'Jeder Mitspieler wirft den Vierer-Würfel und schenkt dir so viele Karten '
        'ab Bube, keine negativen. Du entscheidest, welche du annimmst.',
    'Each other player rolls the four-sided die and gives you that '
        'many cards from jack upwards, no negative ones. You decide which '
        'ones you accept.',
    doubles: true,
  ),
  worldKey(
    'Weltenschlüssel',
    'World Key',
    [KroneKind.support],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Zu Beginn einer Runde kannst du ihn ablegen. '
        'Nach dem Stich spielst du dann einen zusätzlichen an, in dem nur du '
        'Fähigkeiten nutzen kannst. In der nächsten Runde beginnt, wer den '
        'eigentlichen Stich gewonnen hat.',
    'It stays in front of you. You can discard it at the start of a '
        'round. After the trick you then lead an extra one in which only '
        'you can use abilities. The next round is started by whoever won '
        'the actual trick.',
  ),
  cursedRing(
    'Unglücksring',
    'Cursed Ring',
    [KroneKind.negative],
    KroneUse.held,
    'Er liegt offen vor dir. Der Vierer-Würfel zeigt, wie viele Runden du Zeit '
        'hast, ihn auszuspielen. Hast du ihn dann noch, bist du genauso lange '
        'gesperrt. Danach beginnt es von vorn. Die anderen können ihn von dir '
        'fordern.',
    'It lies face up in front of you. The four-sided die shows how '
        'many rounds you have to play it. If you still have it then, you '
        'are locked for just as long. After that it starts all over again. '
        'The others can demand it from you.',
    once: true,
  ),
  shackle(
    'Zauberfessel',
    'Magic Shackle',
    [KroneKind.attack],
    KroneUse.acts,
    'Bestimme eine Karte mit Fähigkeit bei einem Mitspieler und wirf den '
        'Vierer-Würfel. So viele Runden hat sie keine Fähigkeit, und er darf '
        'nur sie und Karten mit ihr legen. Danach muss er sie so bald wie '
        'möglich ausspielen.',
    'Choose a card with an ability held by another player and roll the '
        'four-sided die. For that many rounds it has no ability, and they '
        'may only play that card and cards together with it. After that '
        'they must play it as soon as possible.',
    doubles: true,
  ),
  goldenScepter(
    'Goldzepter',
    'Golden Sceptre',
    [KroneKind.support],
    KroneUse.acts,
    'Bestimme eine Karte, deine oder die eines anderen, und wirf den '
        'Vierer-Würfel, eine 1 zählt als 5. Um so viel ist sie bis zum '
        'nächsten Austeilen höher. Mit Karten ihrer alten Höhe gelegt, macht '
        'sie auch die so viel höher.',
    "Choose a card, yours or someone else's, and roll the four-sided "
        'die, a 1 counts as 5. The card is that much higher until the next '
        'deal. Played with cards of its old rank, it raises them by the '
        'same amount.',
  ),
  lodestone(
    'Magnetstein',
    'Lodestone',
    [KroneKind.demand],
    KroneUse.acts,
    'Jeder Mitspieler zeigt dir eine Karte mit Fähigkeit, keinen Buben und '
        'keine negative. Bei jedem kannst du einmal eine andere verlangen. '
        'Zwei davon darfst du nehmen, ihre Fähigkeiten sind dann erneuert.',
    'Each other player shows you a card with an ability, no jack and '
        'no negative one. You can ask each of them for a different one '
        'once. You may take two of them, and their abilities are then '
        'renewed.',
    doubles: true,
  ),
  runeShield(
    'Runenschild',
    'Rune Shield',
    [KroneKind.counter],
    KroneUse.held,
    'Nutzt jemand eine Fähigkeit, kannst du den Runenschild aus der Hand '
        'ablegen und sie verhindern. Verbraucht ist sie trotzdem. Was schon '
        'beim Legen zählt, kann er nicht verhindern. Ein Ort bleibt liegen, '
        'er wirkt nur dieses eine Mal nicht.',
    'When someone uses an ability, you can discard the rune shield '
        'from your hand and prevent it. The ability is used up all the '
        'same. It cannot prevent what already counts when a card is '
        'played. A place stays on the table, it just has no effect this '
        'one time.',
  ),
  banSeal(
    'Bannsiegel',
    'Banning Seal',
    [KroneKind.counter],
    KroneUse.acts,
    'Bestimme eine Höhe und wirf den Vierer-Würfel, eine 1 zählt als 5. So '
        'viele Runden dürfen deine Mitspieler Karten dieser Höhe nicht '
        'ausspielen.',
    'Choose a rank and roll the four-sided die, a 1 counts as 5. For '
        'that many rounds the other players may not play cards of that '
        'rank.',
    doubles: true,
  ),
  warBanner(
    'Kriegsbanner',
    'War Banner',
    [KroneKind.support],
    KroneUse.acts,
    'Wirf den Vierer-Würfel. So viele Runden zählen deine Karten beim Legen '
        'als bis zu zwei mehr, wie du willst. Danach zählen sie halb so lange '
        'als eine weniger, mindestens aber als eine.',
    'Roll the four-sided die. For that many rounds your cards count as '
        'up to two more when you play them, as you like. After that they '
        'count as one fewer for half as long, but always as at least one.',
    doubles: true,
  ),
  berserkerAxe(
    'Berserkeraxt',
    'Berserker Axe',
    [KroneKind.support],
    KroneUse.acts,
    'Wirf den Vierer-Würfel. So viele Runden sind deine Karten um vier höher. '
        'Danach sind sie halb so lange um zwei niedriger.',
    'Roll the four-sided die. For that many rounds your cards are four '
        'higher. After that they are two lower for half as long.',
    doubles: true,
  ),
  twinBlade(
    'Doppelklinge',
    'Twin Blade',
    [KroneKind.counter],
    KroneUse.acts,
    'Bestimme bis zu drei Karten, die du nicht hast. Wer sie hat, legt sie ab. '
        'Danach nennt reihum jeder Mitspieler eine Karte, bis du eine davon '
        'hast und ablegst. Sonst legst du deine höchste ab.',
    'Choose up to three cards you do not have. Whoever has them '
        'discards them. Then the other players take turns naming a card '
        'until you have one of them and discard it. Otherwise you discard '
        'your highest.',
    doubles: true,
  ),

  // --- Pack 6 --------------------------------------------------------------
  tiltyard(
    'Turnierplatz',
    'Tiltyard',
    [KroneKind.place, KroneKind.support],
    KroneUse.acts,
    'Solange er dein aktiver Ort ist, stichst du auch mit Karten, die nur '
        'gleich hoch sind. Bei Jokern geht das nicht.',
    'As long as it is your active place, you also beat cards with '
        'cards of the same rank. This does not work with jokers.',
  ),
  fairyGrove(
    'Feenhain',
    'Fairy Grove',
    [KroneKind.place, KroneKind.support],
    KroneUse.acts,
    'Solange er dein aktiver Ort ist, stichst du auch mit einer Karte weniger '
        'als nötig. Für die anderen gilt danach wieder die alte Anzahl.',
    'As long as it is your active place, you can beat a trick with one '
        'card fewer than needed. For the others, the old number applies '
        'again afterwards.',
  ),
  cityWall(
    'Stadtmauer',
    'City Wall',
    [KroneKind.place, KroneKind.support],
    KroneUse.acts,
    'Solange sie dein aktiver Ort ist, müssen die anderen um zwei höher sein, '
        'um deine Karten zu stechen. Joker stechen weiter alles unter ihnen.',
    'As long as it is your active place, the others have to be two '
        'higher to beat your cards. Jokers still beat everything below '
        'them.',
  ),
  barracks(
    'Kaserne',
    'Barracks',
    [KroneKind.place, KroneKind.support],
    KroneUse.acts,
    'Solange sie dein aktiver Ort ist, darfst du mit bis zu zwei Karten mehr '
        'stechen als nötig. Die neue Anzahl gilt dann auch für die anderen.',
    'As long as it is your active place, you may beat a trick with up '
        'to two cards more than needed. The new number then applies to the '
        'others as well.',
  ),
  courier(
    'Eilbotin',
    'Courier',
    [KroneKind.counter],
    KroneUse.interlude,
    'Lege sie nach einem Stich ab: Alles, was gerade für eine Zeit wirkt, '
        'dauert nur noch halb so lange, abgerundet, auch deines. Wurde die '
        'Poststation schon ausgespielt, geht noch eine Runde mehr weg.',
    'Discard her after a trick: everything that currently lasts for a '
        'time lasts only half as long, rounded down, yours included. If '
        'the post station has already been played, one more round is taken '
        'off.',
  ),
  cook(
    'Köchin',
    'Cook',
    [KroneKind.attack, KroneKind.negative],
    KroneUse.acts,
    'Schenke jedem Mitspieler eine Karte ab Bube, keine negative. Wurde das '
        'Wirtshaus schon ausgespielt, darf es jede Karte sein, und du musst '
        'niemandem etwas geben.',
    'Give each other player a card from jack upwards, no negative one. '
        'If the tavern has already been played, it may be any card, and '
        'you do not have to give anyone anything.',
    doubles: true,
  ),
  treasury(
    'Schatzkammer',
    'Treasury',
    [KroneKind.place, KroneKind.counter],
    KroneUse.acts,
    'Solange sie dein aktiver Ort ist, kannst du nach jedem Stich Karten '
        'hineinlegen, höchstens zwei zusammen. Dort trifft sie keine '
        'Fähigkeit, und niemand sieht oder fordert sie. Ausspielen kannst du '
        'sie jederzeit.',
    'As long as it is your active place, you can put cards into it '
        'after every trick, two in total at most. No ability can reach '
        'them there, and nobody sees or demands them. You can play them at '
        'any time.',
  ),
  monastery(
    'Kloster',
    'Monastery',
    [KroneKind.place, KroneKind.counter],
    KroneUse.acts,
    'Solange es dein aktiver Ort ist, bestimmst du vor jeder zweiten Runde '
        'eine Karte. Sie hat in dieser Runde keine Fähigkeit.',
    'As long as it is your active place, you choose a card before '
        'every other round. It has no ability in that round.',
  ),
  postStation(
    'Poststation',
    'Post Station',
    [KroneKind.place, KroneKind.support],
    KroneUse.acts,
    'Solange sie dein aktiver Ort ist, darfst du am Ende jedes Stichs eine '
        'Karte bis 10 daraus nehmen, zum ersten Mal im nächsten. Wurde die Eilbotin schon genutzt, auch '
        'einen Buben.',
    'As long as it is your active place, you may take a card up to 10 '
        'from every trick when it ends, starting with the next one. If the '
        'courier has already been used, you may take a jack, too.',
  ),
  tavern(
    'Wirtshaus',
    'Tavern',
    [KroneKind.place, KroneKind.support],
    KroneUse.acts,
    'Solange es dein aktiver Ort ist, wirfst du zu Beginn jeder zweiten Runde '
        'den Vierer-Würfel. Bei 1 sind deine Karten in dieser Runde um eins '
        'höher, bei 2 zählen sie als eine mehr, bei 3 suchst du dir eins davon '
        'aus, bei 4 gilt beides. Wurde die Köchin schon ausgespielt, darfst du '
        'einmal neu würfeln.',
    'As long as it is your active place, you roll the four-sided die '
        'at the start of every other round. On 1 your cards are one higher '
        'in that round, on 2 they count as one more, on 3 you choose one '
        'of the two, on 4 you get both. If the cook has already been '
        'played, you may roll again once.',
  ),
  schemer(
    'Intrigant',
    'Schemer',
    [KroneKind.attack],
    KroneUse.acts,
    'Bestimme eine Karte und wirf den Vierer-Würfel, eine 1 zählt als 5. Um so '
        'viel ist sie bis zum nächsten Austeilen niedriger. Mit Karten ihrer '
        'alten Höhe gelegt, macht sie auch die so viel niedriger.',
    'Choose a card and roll the four-sided die, a 1 counts as 5. The '
        'card is that much lower until the next deal. Played with cards of '
        'its old rank, it lowers them by the same amount.',
    doubles: true,
  ),
  scholar(
    'Gelehrter',
    'Scholar',
    [KroneKind.all],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Spielst du eine Karte mit Fähigkeit aus, kannst '
        'du sie ihm beibringen: einmal, nachdem du sie genutzt hast, sonst '
        'statt sie zu nutzen. Nach zweien kommt er auf deine Hand zurück und '
        'hat beide zugleich.',
    'He stays in front of you. When you play a card with an ability, '
        'you can teach it to him: once after using it yourself, otherwise '
        'instead of using it. After two he returns to your hand and has '
        'both at once.',
    doubles: true,
  ),
  dungeon(
    'Verlies',
    'Dungeon',
    [KroneKind.place, KroneKind.attack],
    KroneUse.acts,
    'Solange es dein aktiver Ort ist, würfelst du zu Beginn jeder zweiten '
        'Runde. Wer so viele Plätze nach dir kommt, ist im nächsten Stich '
        'gesperrt. Triffst du dich selbst oder den, der anspielt, würfelst du '
        'noch einmal.',
    'As long as it is your active place, you roll a die at the start '
        'of every other round. The player that many seats after you is '
        'locked in the next trick. If you hit yourself or the player who '
        'leads, you roll again.',
  ),
  masterBuilder(
    'Baumeister',
    'Master Builder',
    [KroneKind.support, KroneKind.attack],
    KroneUse.acts,
    'Reiße einen aktiven Ort ab. Oder lege ihn am Ende des Stichs neben deinen '
        'eigenen: Solange der aktiv ist, wirkt er stärker oder in jeder Runde.',
    'Tear down an active place. Or put him next to your own at the end '
        'of the trick: as long as it is active, it works more strongly or '
        'in every round.',
    doubles: true,
  ),
  basilisk(
    'Basilisk',
    'Basilisk',
    [KroneKind.attack],
    KroneUse.acts,
    'Niemand sticht ihn mehr, und alle Mitspieler sind die nächsten zwei '
        'Runden gesperrt. Bis dahin kannst du selbst keine Fähigkeiten nutzen. Keine andere Fähigkeit kann ihm '
        'etwas anhaben, und zeigen musst du ihn auch nicht.',
    'Nobody can beat it any more, and all other players are locked for '
        'the next two rounds. Until then you cannot use any abilities '
        'yourself. No other ability can touch it, and you never have to '
        'show it.',
    once: true,
  ),

  // --- Pack 7 --------------------------------------------------------------
  lookout(
    'Ausguck',
    'Lookout',
    [KroneKind.attack, KroneKind.counter],
    KroneUse.acts,
    'Nimm dir den Piratenschatz, egal wo er ist. Hast du ihn gestohlen, bleibt '
        'der Ausguck bis zum nächsten Austeilen vor dir liegen: Dann kann dir '
        'niemand mehr den Schatz stehlen.',
    'Take the pirate treasure, wherever it is. If you stole it, the '
        'lookout stays in front of you until the next deal: nobody can '
        'steal the treasure from you any more.',
  ),
  boatswain(
    'Bootsmann',
    'Boatswain',
    [KroneKind.attack, KroneKind.support],
    KroneUse.acts,
    'Nimm dir den Piratenschatz, egal wo er ist. Hast du ihn gestohlen, bleibt '
        'der Bootsmann bis zum nächsten Austeilen vor dir liegen: Mit dem '
        'Schatz zählen deine Karten als eine mehr als sonst.',
    'Take the pirate treasure, wherever it is. If you stole it, the '
        'boatswain stays in front of you until the next deal: with the '
        'treasure, your cards count as one more than usual.',
  ),
  gunner(
    'Kanonier',
    'Gunner',
    [KroneKind.attack, KroneKind.support],
    KroneUse.acts,
    'Nimm dir den Piratenschatz, egal wo er ist. Hast du ihn gestohlen, bleibt '
        'der Kanonier bis zum nächsten Austeilen vor dir liegen: Mit dem '
        'Schatz sind deine Karten um zwei höher statt um eins.',
    'Take the pirate treasure, wherever it is. If you stole it, the '
        'gunner stays in front of you until the next deal: with the '
        'treasure, your cards are two higher instead of one.',
  ),
  anchorWatch(
    'Ankerwache',
    'Anchor Watch',
    [KroneKind.attack, KroneKind.support],
    KroneUse.acts,
    'Nimm dir den Piratenschatz, egal wo er ist. Hast du ihn gestohlen, bleibt '
        'die Ankerwache bis zum nächsten Austeilen vor dir liegen: Der Schatz '
        'bleibt eine Runde länger bei dir.',
    'Take the pirate treasure, wherever it is. If you stole it, the '
        'anchor watch stays in front of you until the next deal: the '
        'treasure stays with you for one round longer.',
  ),
  shipRat(
    'Schiffsratte',
    "Ship's Rat",
    [KroneKind.negative],
    KroneUse.acts,
    'Du kannst sie nur allein legen. Beim ersten Mal kommt sie am Ende des '
        'Stichs auf deine Hand zurück, auch als letzte Karte.',
    'You can only play it alone. The first time, it returns to your '
        'hand at the end of the trick, even as your last card.',
    once: true,
  ),
  dinghy(
    'Schaluppe',
    'Sloop',
    [KroneKind.support],
    KroneUse.acts,
    'Sie bleibt vor dir liegen. Solange sie da ist, darfst du zwei aktive Orte '
        'haben.',
    'It stays in front of you. As long as it is there, you may have '
        'two active places.',
  ),
  navigator(
    'Navigatorin',
    'Navigator',
    [KroneKind.support, KroneKind.attack, KroneKind.counter],
    KroneUse.interlude,
    'Lege sie nach einem Stich ab und bestimme eine Karte, die gerade für eine '
        'Zeit wirkt: Sie wirkt zwei Runden länger oder zwei Runden kürzer.',
    'Discard her after a trick and choose a card that currently has an '
        'effect for a time: it lasts two rounds longer or two rounds '
        'shorter.',
    doubles: true,
  ),
  captain(
    'Kapitänin',
    'Captain',
    [KroneKind.attack],
    KroneUse.acts,
    'Nimm dir den Piratenschatz, egal wo er ist. Hast du ihn gestohlen, '
        'bekommst du dazu einen Piraten, der vor einem Mitspieler liegt: '
        'Ausguck, Bootsmann, Kanonier oder Ankerwache.',
    'Take the pirate treasure, wherever it is. If you stole it, you '
        'also get a pirate that lies in front of another player: lookout, '
        'boatswain, gunner or anchor watch.',
  ),
  letterOfMarque(
    'Kaperbrief',
    'Letter of Marque',
    [KroneKind.support],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Die nächste Fähigkeit, die du nutzt, kann '
        'niemand verhindern oder abwehren.',
    'It stays in front of you. Nobody can prevent or fend off the next '
        'ability you use.',
  ),
  mutineer(
    'Meuterer',
    'Mutineer',
    [KroneKind.attack],
    KroneUse.acts,
    'Bestimme eine Karte und lass ihn vor dir liegen. Spielt ein Mitspieler '
        'sie aus, bestimmst du statt ihm, was sie tut. Richter, Falschmünzer '
        'und Bannsiegel treffen dich dann nicht. Hast du keine Karten mehr, '
        'ist es vorbei.',
    'Choose a card and leave him in front of you. When another player '
        'plays that card, you decide what it does instead of them. Judge, '
        'counterfeiter and banning seal do not affect you then. It ends '
        'when you run out of cards.',
  ),
  seaDog(
    'Seebär',
    'Sea Dog',
    [KroneKind.counter],
    KroneUse.acts,
    'Nach dem Stich bleibt er vor dir liegen. Zu Beginn deines Zuges kannst '
        'du ihn ablegen: Dann stört dich diese Runde lang nichts, was die anderen '
        'gerade bewirken, auch keine Sperre. Ihre Schutzkarten gelten weiter, '
        'und gegen den Basilisken hilft er nicht.',
    'After the trick he stays in front of you. You can discard him at '
        'the start of your turn: then nothing the others are currently '
        'causing bothers you for this round, not even a lock. Their '
        'protecting cards still apply, and he does not help against the '
        'basilisk.',
  ),
  ricochet(
    'Querschläger',
    'Ricochet',
    [KroneKind.attack, KroneKind.counter],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Nutzt ein Mitspieler eine Fähigkeit, die '
        'anderen schadet, kannst du sie gegen ihn selbst wenden. Das geht nur '
        'einmal, und jeden fragst du nur beim nächsten Mal.',
    'It stays in front of you. When another player uses an ability '
        'that harms others, you can turn it against that player. This '
        'works only once, and with each player only the next time they do '
        'so.',
  ),
  giantPirate(
    'Riesenpirat',
    'Giant Pirate',
    [KroneKind.counter],
    KroneUse.counts,
    'Allein gelegt sticht er beliebig viele Karten. Höher sein muss er '
        'trotzdem. Sobald jemand den Riesen so nutzt, verliert der Riesenpirat '
        'seine Fähigkeit.',
    'Played alone, he beats any number of cards. He still has to be '
        'higher. As soon as someone uses the giant this way, the giant '
        'pirate loses his ability.',
  ),
  pirateTreasure(
    'Piratenschatz',
    'Pirate Treasure',
    [KroneKind.support, KroneKind.negative],
    KroneUse.held,
    'Er liegt offen vor dir. Solange du ihn hast, sind deine Karten um eins '
        'höher und zählen als eine mehr, wenn du willst. Nach zwei Runden geht '
        'er an den Spieler nach dir. Wer ihn ausspielt oder ablegt, ist '
        'verflucht: So viele Runden, wie der Vierer-Würfel zeigt, sind seine '
        'Karten um zwei niedriger.',
    'It lies face up in front of you. As long as you have it, your '
        'cards are one higher and count as one more if you like. After two '
        'rounds it goes to the player after you. Whoever plays or discards '
        'it is cursed: for as many rounds as the four-sided die shows, '
        'their cards are two lower.',
  ),
  blackSpot(
    'Schwarzer Fleck',
    'Black Spot',
    [KroneKind.attack],
    KroneUse.acts,
    'Lege ihn vor einen Mitspieler. Gewinnt der das nächste Mal einen Stich, '
        'ist er im Stich danach gesperrt, und du spielst an seiner Stelle an.',
    'Put it in front of another player. The next time they win a '
        'trick, they are locked in the trick after it, and you lead in '
        'their place.',
  ),

  // --- Pack 8 --------------------------------------------------------------
  goldVein(
    'Goldader',
    'Gold Vein',
    [KroneKind.support, KroneKind.event],
    KroneUse.event,
    'Lege sie ab, wenn du einen Stich gewonnen hast: Drei Runden lang sind '
        'deine Karten um so viel höher, wie in diesem Stich vor dir Spieler '
        'gelegt haben. Ausgespielt bewirkt sie nichts.',
    'Discard it when you have won a trick: for three rounds your cards '
        'are higher by the number of players who played before you in that '
        'trick. When played, it does nothing.',
    doubles: true,
  ),
  caveIn(
    'Stolleneinsturz',
    'Cave-In',
    [KroneKind.attack, KroneKind.event],
    KroneUse.event,
    'Lege ihn ab, wenn ein Mitspieler durch eine Fähigkeit Karten ablegt: Dann '
        'muss jeder Mitspieler seine höchste Karte ablegen. Ausgespielt '
        'bewirkt er nichts.',
    'Discard it when another player discards cards because of an '
        'ability: then each other player has to discard their highest '
        'card. When played, it does nothing.',
    doubles: true,
  ),
  mineLift(
    'Förderkorb',
    'Mine Lift',
    [KroneKind.support, KroneKind.event],
    KroneUse.event,
    'Lege ihn am Ende der Runde ab: Alle Karten, die du in dieser Runde gelegt '
        'hast, kommen zurück auf deine Hand. Was sie bewirkt haben, ist '
        'rückgängig, und ihre Fähigkeiten sind erneuert. Ausgespielt bewirkt '
        'er nichts.',
    'Discard it at the end of the round: all cards you have played in '
        'this round return to your hand. Whatever they caused is undone, '
        'and their abilities are renewed. When played, it does nothing.',
  ),
  mineRescue(
    'Grubenrettung',
    'Mine Rescue',
    [KroneKind.support, KroneKind.event],
    KroneUse.event,
    'Lege sie ab, wenn du nach einer Sperre wieder frei bist: Nimm eine Karte, '
        'die gespielt wurde, während du gesperrt warst. Ihre Fähigkeit ist '
        'erneuert. Ausgespielt bewirkt sie nichts.',
    'Discard it when you are free again after a lock: take a card that '
        'was played while you were locked. Its ability is renewed. When '
        'played, it does nothing.',
    doubles: true,
  ),
  ladderShaft(
    'Leiterschacht',
    'Ladder Shaft',
    [KroneKind.place, KroneKind.support],
    KroneUse.acts,
    'Solange er dein aktiver Ort ist, darfst du in jedem Stich eine Karte '
        'dazulegen, die um eins höher oder niedriger ist. Sie zählt wie die '
        'anderen.',
    'As long as it is your active place, you may add one card in every '
        'trick that is one higher or lower. It counts like the others.',
  ),
  stubborn(
    'Dickschädel',
    'Stubborn Miner',
    [KroneKind.negative],
    KroneUse.held,
    'Du kannst ihn nur mit deinen ersten oder mit deinen letzten Karten '
        'legen, allein oder zusammen mit anderen.',
    'You can only play him with your first or your last cards, alone '
        'or together with others.',
    once: true,
  ),
  hotSpring(
    'Heilquelle',
    'Healing Spring',
    [KroneKind.place, KroneKind.support],
    KroneUse.acts,
    'Solange sie dein aktiver Ort ist, dauert alles, was dir schadet, eine '
        'Runde kürzer, mindestens aber eine Runde.',
    'As long as it is your active place, everything that harms you '
        'lasts one round less, but always at least one round.',
  ),
  echo(
    'Bergecho',
    'Mountain Echo',
    [KroneKind.attack],
    KroneUse.acts,
    'Bestimme einen Mitspieler und wirf den Vierer-Würfel, eine 1 zählt als 5. '
        'So viele Runden treffen seine Fähigkeiten, die anderen schaden, ihn '
        'selbst.',
    'Choose another player and roll the four-sided die, a 1 counts as '
        '5. For that many rounds, their abilities that harm others hit '
        'them instead.',
    doubles: true,
  ),
  goldDwarf(
    'Goldzwerg',
    'Gold Dwarf',
    [KroneKind.statue, KroneKind.support, KroneKind.counter],
    KroneUse.acts,
    'Wähle: Er bleibt vor dir liegen, und du kannst einmal eine Fähigkeit '
        'gleich zweimal nutzen, auch gegen zwei verschiedene Spieler. Oder er '
        'beendet, was ein anderer Zwerg bewirkt. Aus der Hand kannst du ihn '
        'ablegen, um einen anderen Zwerg zu verhindern.',
    'Choose: he stays in front of you, and you can use one ability '
        'twice in a row, even against two different players. Or he ends '
        'what another dwarf is causing. You can discard him from your hand '
        'to prevent another dwarf.',
  ),
  leadDwarf(
    'Bleizwerg',
    'Lead Dwarf',
    [KroneKind.statue, KroneKind.attack, KroneKind.counter],
    KroneUse.acts,
    'Wähle: Bis zum nächsten Austeilen sind alle Karten eines Mitspielers um '
        'eins niedriger, nur seine Joker nicht. Bist du fertig, ist es '
        'vorbei. Oder er beendet, was ein '
        'anderer Zwerg bewirkt. Aus der Hand kannst du ihn ablegen, um einen '
        'anderen Zwerg zu verhindern.',
    'Choose: until the next deal, all cards of another player are one '
        'lower, except their jokers. It ends when you are finished. Or he '
        'ends what another dwarf is causing. You can discard him from your '
        'hand to prevent another dwarf.',
    doubles: true,
  ),
  silverDwarf(
    'Silberzwerg',
    'Silver Dwarf',
    [KroneKind.statue, KroneKind.demand, KroneKind.counter],
    KroneUse.acts,
    'Wähle: Nenne jedem Mitspieler eine andere Höhe. Er zeigt dir zwei Karten '
        'davon, und eine darfst du nehmen. Das kann nur ein anderer Zwerg '
        'verhindern. Oder er beendet, was ein anderer Zwerg bewirkt. Aus der '
        'Hand kannst du ihn ablegen, um einen anderen Zwerg zu verhindern.',
    'Choose: name a different rank to each other player. They show you '
        'two cards of it, and you may take one. Only another dwarf can '
        'prevent that. Or he ends what another dwarf is causing. You can '
        'discard him from your hand to prevent another dwarf.',
    doubles: true,
  ),
  ironDwarf(
    'Eisenzwerg',
    'Iron Dwarf',
    [KroneKind.statue, KroneKind.attack, KroneKind.counter],
    KroneUse.acts,
    'Wähle: Wirf den Vierer-Würfel, eine 1 zählt als 5, und verteile so viele '
        'Runden Sperre auf deine Mitspieler. Das kann nur ein anderer Zwerg '
        'verhindern. Oder er beendet, was ein anderer Zwerg bewirkt. Aus der '
        'Hand kannst du ihn ablegen, um einen anderen Zwerg zu verhindern.',
    'Choose: roll the four-sided die, a 1 counts as 5, and hand out '
        'that many rounds of lock to the other players. Only another dwarf '
        'can prevent that. Or he ends what another dwarf is causing. You '
        'can discard him from your hand to prevent another dwarf.',
    doubles: true,
  ),
  pitLord(
    'Grubenherr',
    'Pit Lord',
    [KroneKind.attack],
    KroneUse.acts,
    'Wirf den Vierer-Würfel, eine 1 zählt als 5. So viele Runden gehört dir, '
        'was die anderen vor sich liegen haben und was ihnen gerade nützt, nur '
        'ihre Orte nicht. Was dir von anderen schadet, ruht so lange. Was '
        'übrig bleibt, bekommen sie zurück.',
    'Roll the four-sided die, a 1 counts as 5. For that many rounds, '
        'whatever the others have in front of them and whatever currently '
        'benefits them belongs to you, except their places. Whatever harms '
        'you because of others is suspended for that time. They get back '
        'what is left.',
    doubles: true,
  ),
  rockfall(
    'Steinschlag',
    'Rockfall',
    [KroneKind.attack],
    KroneUse.acts,
    'Wirf den Vierer-Würfel. So viele Runden gilt: Stichst du, sind alle, die '
        'in diesem Stich vor dir gelegt haben, in der nächsten Runde gesperrt.',
    'Roll the four-sided die. For that many rounds: when you beat a '
        'trick, everyone who played before you in it is locked in the next '
        'round.',
    doubles: true,
  ),
  aftershock(
    'Nachbeben',
    'Aftershock',
    [KroneKind.support],
    KroneUse.event,
    'Hast du es am Ende des Stichs noch auf der Hand, darfst du mit ihm und '
        'deinen anderen Jokern noch einmal stechen, auch deine eigenen Karten.',
    'If you still hold it at the end of the trick, you may beat the '
        'trick once more with it and your other jokers, even your own '
        'cards.',
  ),

  // --- Pack 9 --------------------------------------------------------------
  masked(
    'Maskierter',
    'Masked One',
    [KroneKind.support],
    KroneUse.counts,
    'Je zwei Maskierte machen deine Buben um eins höher, auch gemischt mit '
        'Skeletten und Halunken. Stattdessen darf einer als zwei Buben '
        'zählen.',
    'Every two masked ones raise your jacks by one, also mixed with '
        'skeletons and scoundrels. Instead, one of them may count as two '
        'jacks.',
  ),
  blackCat(
    'Schwarze Katze',
    'Black Cat',
    [KroneKind.attack],
    KroneUse.acts,
    'Bestimme einen Mitspieler und wirf den Vierer-Würfel, eine 1 zählt als 5. '
        'So viele Runden zählen seine Karten als zwei weniger.',
    'Choose another player and roll the four-sided die, a 1 counts as '
        '5. For that many rounds their cards count as two fewer.',
    doubles: true,
  ),
  midnight(
    'Mitternacht',
    'Midnight',
    [KroneKind.counter],
    KroneUse.interlude,
    'Lege sie nach einem Stich ab: Zwei Runden lang vergeht keine Zeit. Was '
        'gerade läuft, dauert so viel länger, auch jede Sperre. Eilbotin, '
        'Navigatorin und Mondtempel helfen so lange nicht.',
    'Discard it after a trick: no time passes for two rounds. Whatever '
        'is running lasts that much longer, including every lock. Courier, '
        'navigator and moon temple do not help during that time.',
    doubles: true,
  ),
  mindReader(
    'Gedankenleserin',
    'Mind Reader',
    [KroneKind.demand],
    KroneUse.acts,
    'Sie bleibt vor dir liegen. Hast du die Karten eines Mitspielers '
        'gestochen, kannst du sie ablegen: Er zeigt dir seine zwei höchsten '
        'Karten, und eine darfst du nehmen.',
    "She stays in front of you. When you have beaten another player's "
        'cards, you can discard her: they show you their two highest '
        'cards, and you may take one.',
  ),
  secretSociety(
    'Geheimbund',
    'Secret Society',
    [KroneKind.support],
    KroneUse.acts,
    'Bestimme eine deiner Karten und wirf den Vierer-Würfel, eine 1 zählt als '
        '5. Wer diese Karte ausspielt, darf bis zu so viele Karten mehr '
        'zählen. Mit jedem Mal wird es eine weniger.',
    'Choose one of your cards and roll the four-sided die, a 1 counts '
        'as 5. Whoever plays this card may count up to that many cards '
        'more. It becomes one fewer each time.',
    doubles: true,
  ),
  sphinx(
    'Sphinx',
    'Sphinx',
    [KroneKind.negative],
    KroneUse.held,
    'Sie liegt offen vor dir. Solange du sie hast, wirfst du zu Beginn jeder '
        'Runde den Vierer-Würfel. In dieser Runde sind bei 1 deine Karten um '
        'einen zweiten Wurf niedriger, bei 2 zählen sie als zwei weniger, bei '
        '3 hast du keine Fähigkeiten, bei 4 suchst du es dir aus. Zweimal '
        'hintereinander kommt nie dasselbe.',
    'She lies face up in front of you. As long as you have her, you '
        'roll the four-sided die at the start of every round. In that '
        'round, on 1 your cards are lower by a second roll, on 2 they '
        'count as two fewer, on 3 you have no abilities, on 4 you choose. '
        'The same thing never happens twice in a row.',
    once: true,
  ),
  secretPassage(
    'Geheimgang',
    'Secret Passage',
    [KroneKind.support],
    KroneUse.acts,
    'Wirf den Vierer-Würfel, eine 1 zählt als 5. So viele Runden gehören dir '
        'die Orte aller Mitspieler, und du nutzt von jedem einen. Sie selbst '
        'können so lange keine Orte nutzen.',
    'Roll the four-sided die, a 1 counts as 5. For that many rounds '
        'the places of all other players belong to you, and you use one '
        'from each. They cannot use any places themselves during that time.',
    doubles: true,
  ),
  privyCouncil(
    'Geheimrat',
    'Privy Adviser',
    [KroneKind.attack],
    KroneUse.acts,
    'Wirf den Vierer-Würfel. So viele Runden bestimmst du, in welcher '
        'Reihenfolge alle dran sind. Nur wer anspielt, steht fest. Oder du '
        'beendest es früher und lässt dafür einen Mitspieler zurücknehmen, was '
        'er gerade legt.',
    'Roll the four-sided die. For that many rounds you decide the '
        'order in which everyone takes their turn. Only the player who '
        'leads is fixed. Or you end it early and in return make another '
        'player take back what they are playing.',
    doubles: true,
  ),
  abyss(
    'Abgrund',
    'Abyss',
    [KroneKind.attack],
    KroneUse.acts,
    'Jeder Mitspieler muss für jedes Pack im Spiel eine Karte ab Bube ablegen, '
        'die er sich aussucht. Negative Karten zählen nicht.',
    'For each pack in the game, each other player has to discard a '
        'card from jack upwards of their choice. Negative cards do not '
        'count.',
    doubles: true,
  ),
  phantom(
    'Phantom',
    'Phantom',
    [KroneKind.support],
    KroneUse.counts,
    'Es zählt als bis zu drei Karten. Danach geht es an den Spieler vor dir, spätestens nach so vielen '
        'Runden, wie der Sechser-Würfel zeigt. Wer es bekommt, darf es gleich '
        'weitergeben. Will es niemand, ist es fort.',
    'It counts as up to three cards. After that it goes to the player '
        'before you, at the latest after as many rounds as the six-sided '
        'die shows. Whoever gets it may pass it on right away. If nobody '
        'wants it, it is gone.',
  ),
  seventhSense(
    'Siebter Sinn',
    'Seventh Sense',
    [KroneKind.support, KroneKind.attack],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Zweimal, aber nur einmal je Stich, sind deine '
        'Karten beim Legen um sieben höher, höchstens so hoch wie eine 2. Beim '
        'zweiten Mal sind die letzten zwei, die du gestochen hast, eine Runde '
        'gesperrt.',
    'It stays in front of you. Twice, but only once per trick, your '
        'cards are seven higher when you play them, but no higher than a '
        '2. The second time, the last two players you have beaten are '
        'locked for one round.',
  ),
  nameless(
    'Namenloser',
    'Nameless One',
    [KroneKind.all],
    KroneUse.held,
    'Vor dem ersten Stich zieht jeder heimlich, was der Namenlose bei ihm kann: '
        'die Fähigkeit eines anderen Jokers. Einmal darfst du neu ziehen. Auf '
        'der Hand kann ihm keine Fähigkeit etwas anhaben. Wurde er gespielt, '
        'würfeln alle um ihn, die ihn noch nicht gespielt haben.',
    'Before the first trick, everyone secretly draws what the nameless '
        'one can do for them: the ability of another joker. You may redraw '
        'once. No ability can touch him in your hand. Once he has been '
        'played, everyone who has not played him yet rolls for him.',
  ),

  // --- Pack 10 -------------------------------------------------------------
  bannerman(
    'Fahnenträger',
    'Standard-Bearer',
    [KroneKind.support],
    KroneUse.counts,
    'Je zwei Buben seiner Farbe, ihn mitgezählt, machen alle Buben, die du mit '
        'ihm legst, um eins höher. Außerdem dürfen sie als einer mehr zählen.',
    'Every two jacks of his suit, himself included, raise all jacks '
        'you play with him by one. They may also count as one more.',
  ),
  tallier(
    'Sammlerin',
    'Collector',
    [KroneKind.support],
    KroneUse.acts,
    'Solange du sie auf der Hand hast, zählt sie deine gewonnenen Stiche. '
        'Spielst du sie aus, wähle: So viele Runden sind deine Karten um zwei '
        'höher, zählen als zwei mehr oder beides um eins.',
    'As long as you hold her, she counts the tricks you win. When you '
        'play her, choose: for that many rounds your cards are two higher, '
        'count as two more, or both by one.',
    doubles: true,
  ),
  rebel(
    'Rebellin',
    'Rebel',
    [KroneKind.counter],
    KroneUse.acts,
    'Alles, was dir gerade schadet, ist für dich vorbei. Niemand kann sie '
        'verbieten oder ihr die Fähigkeit nehmen. Gegen eine Sperre hilft sie '
        'nicht, denn gesperrt kannst du sie nicht legen.',
    'Everything that currently harms you is over for you. Nobody can '
        'ban her or take away her ability. She does not help against a '
        'lock, because you cannot play her while you are locked.',
  ),
  seer(
    'Seherin',
    'Seer',
    [KroneKind.support],
    KroneUse.acts,
    'Bestimme eine Karte, die ein Mitspieler noch auf der Hand hat. Wird sie '
        'ausgespielt oder abgelegt, bekommst du sie, und ihre Fähigkeit ist '
        'erneuert. Vorher darf sie der andere noch nutzen.',
    'Choose a card that another player still holds. When it is played '
        'or discarded, you get it, and its ability is renewed. The other '
        'player may still use it before that.',
    doubles: true,
  ),
  moonTemple(
    'Mondtempel',
    'Moon Temple',
    [KroneKind.place, KroneKind.support],
    KroneUse.acts,
    'Solange er dein aktiver Ort ist, darfst du zu Beginn einer Runde eine '
        'Karte ab Bube ablegen: Eine Zeit, die dir nützt, dauert eine Runde '
        'länger, jede nur einmal. Wurde auch der Sonnentempel ausgespielt, '
        'kannst du stattdessen kürzen, was dir schadet. Sind beide deine '
        'aktiven Orte, geht das mit jeder Zeit.',
    'As long as it is your active place, you may discard a card from '
        'jack upwards at the start of a round: something that benefits you '
        'lasts one round longer, each only once. If the sun temple has '
        'been played as well, you can shorten something that harms you '
        'instead. If both are your active places, it works with any '
        'duration.',
  ),
  conqueror(
    'Eroberer',
    'Conqueror',
    [KroneKind.attack],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Stichst du Karten, deren Fähigkeit gerade '
        'gewirkt hat, kannst du ihn ablegen: Dann nutzt du sie statt des '
        'anderen.',
    'He stays in front of you. When you beat cards whose ability has '
        'just taken effect, you can discard him: then you use it instead '
        'of the other player.',
  ),
  tyrant(
    'Tyrann',
    'Tyrant',
    [KroneKind.attack, KroneKind.demand],
    KroneUse.acts,
    'Viermal darfst du einen Mitspieler auffordern, dir eine Karte mit '
        'Fähigkeit zu zeigen. Du bestimmst, ob er sie ablegt oder wer sie '
        'bekommt, vielleicht er selbst.',
    'Four times you may tell another player to show you a card with an '
        'ability. You decide whether they discard it or who gets it, '
        'perhaps they themselves.',
    doubles: true,
  ),
  duelist(
    'Duellant',
    'Duelist',
    [KroneKind.support],
    KroneUse.acts,
    'Hast du im Stich schon gelegt, kannst du ihn am Ende des Stichs aus der '
        'Hand ablegen: Du bist gleich noch einmal an der Reihe und darfst auch '
        'deine eigenen Karten stechen. Spielst du ihn aus, bleibt er dafür vor '
        'dir liegen.',
    'If you have already played in the trick, you can discard him from '
        'your hand at the end of it: it is your turn again at once, and '
        'you may even beat your own cards. If you play him, he stays in '
        'front of you for that purpose.',
  ),
  sunTemple(
    'Sonnentempel',
    'Sun Temple',
    [KroneKind.place, KroneKind.demand],
    KroneUse.acts,
    'Solange er dein aktiver Ort ist, darfst du nach jedem Stich von einem '
        'Mitspieler eine Karte bis 10 fordern, du nennst die Höhe. Wurde auch '
        'der Mondtempel ausgespielt, geht das bei jedem. Sind beide aktiv, '
        'auch bei jedem, den du stichst. Sind beide deine, einmal im Stich '
        'auch eine Karte ab Bube, die er aussucht.',
    'As long as it is your active place, you may demand a card up to '
        '10 from another player after every trick, you name the rank. If '
        'the moon temple has been played as well, this works with '
        'everyone. If both are active, also with everyone you beat. If '
        'both are yours, once per trick also a card from jack upwards of '
        'their choice.',
  ),
  archmage(
    'Erzmagier',
    'Archmage',
    [KroneKind.all],
    KroneUse.acts,
    'Er bleibt so viele Runden vor dir liegen, wie der Vierer-Würfel zeigt. Zu '
        'Beginn jeder davon wählst du eine Fähigkeit, die schon ausgespielt '
        'wurde: Er nutzt sie, jede nur einmal. Bliebe sie sonst liegen und '
        'ist dann verbraucht, ist auch er fort.',
    'He stays in front of you for as many rounds as the four-sided die '
        'shows. At the start of each of them you choose an ability that '
        'has already been played: he uses it, each one only once. If it '
        'would otherwise stay on the table and is then used up, he is '
        'gone, too.',
  ),
  minotaur(
    'Minotaurus',
    'Minotaur',
    [KroneKind.attack],
    KroneUse.acts,
    'Er bleibt vor dir liegen. Vor jedem Stich darfst du Mitspieler für diese '
        'Runde sperren, nur nicht den, der anspielt, und jeden höchstens '
        'zweimal. Sperrst du mehrere, muss außer dir noch einer übrig '
        'bleiben.',
    'He stays in front of you. Before every trick you may lock other '
        'players for this round, just not the one who leads, and each of '
        'them twice at most. If you lock several, someone besides you has '
        'to be left.',
  ),
  hydra(
    'Hydra',
    'Hydra',
    [KroneKind.counter, KroneKind.attack],
    KroneUse.acts,
    'Sie bleibt liegen. Kein Mitspieler kann Fähigkeiten nutzen, bis er zwei '
        'Karten ausgespielt hat, deren Fähigkeit wegen ihr nicht wirkt.',
    'It stays on the table. No other player can use abilities until '
        'they have played two cards whose ability does not work because of '
        'it.',
  );

  const KroneAbility(
    this._label,
    this._englishLabel,
    this.kinds,
    this.use,
    this._text,
    this._englishText, {
    this.once = false,
    this.doubles = false,
  });

  /// Name der Karte.
  String get label => tr(_label, _englishLabel);
  final String _label;
  final String _englishLabel;
  final List<KroneKind> kinds;
  final KroneUse use;
  String get text => tr(_text, _englishText);
  final String _text;
  final String _englishText;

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
