import 'dart:math';

import '../language.dart';

/// Alle Sprüche, die am Tisch fallen können.
///
/// Über das Netz geht nur der [name]; frei getippte Texte gibt es nicht.
enum Taunt {
  // Zur Auswahl für Spieler, siehe [tauntMenu].
  holz('Karte oder ein Stück Holz!', 'Play a card or a piece of wood!'),
  oma('Meine Oma spielt schneller!', 'My granny plays faster!'),
  angst('Na, Angst?', 'Scared, are we?'),
  alles('War das schon alles?', "Was that all you've got?"),
  ueben('Das üben wir noch!', "We'll have to practise that!"),
  zittern('Deine Karten zittern ja!', 'Your cards are trembling!'),
  profi('Vorsicht, hier sitzt ein Profi!', 'Careful, a pro sits here!'),
  schlaf('Das gewinn ich im Schlaf!', 'I could win this asleep!'),
  krone('Putzt schon mal meine Krone!', 'Go on, polish my crown!'),
  meister('Schaut zu und lernt was!', 'Watch and learn!'),
  autogramm('Autogramme gibt es nachher!', 'Autographs come later!'),
  abwarten('Wart nur ab!', 'Just you wait!'),
  rache('Das gibt Rache!', "I'll have my revenge!"),
  glueck('Reines Glück!', 'Pure luck!'),
  gemischt('Wer hat denn da gemischt?', 'Who shuffled these cards?'),
  klappe('Große Klappe, kleine Karten!', 'Big mouth, small cards!'),
  respekt('Respekt!', 'Respect!'),

  // Beim Warten.
  eingeschlafen('Schläfst du schon?', 'Have you nodded off?'),
  kaffee('Ich hol mir mal einen Kaffee.', "I'll go and get a coffee."),
  weihnachten('Wird das heuer noch was?', 'Will it be done by Christmas?'),
  wurzeln('Ich schlag hier gleich Wurzeln!', "I'm growing roots here!"),

  // Beim Legen und Stechen.
  nimmDas('Nimm das!', 'Take that!'),
  paket('Gleich im ganzen Paket!', 'The whole bundle at once!'),
  mehr('Darf es ein bisserl mehr sein?', 'A little more, perhaps?'),
  bietet('Na, wer bietet mehr?', "Well, who'll bid higher?"),
  tutWeh('Die tut weh, gell?', "That one hurts, doesn't it?"),
  lacht('Der Joker lacht am besten!', 'The joker laughs best!'),
  basta('Joker. Ende der Diskussion!', 'Joker. End of discussion!'),
  schonWieder('Joker? So kann das jeder!', 'A joker? Anyone can do that!'),
  aermel('Hast du den aus dem Ärmel?', 'Was that up your sleeve?'),
  herDamit('Her damit!', 'Hand it over!'),
  danke('Danke, den nehm ich!', "Thanks, I'll take that!"),
  schaut('Da schaut ihr, was?', "Now you're staring, eh?"),
  gehoertMir('Der gehört mir!', 'That one is mine!'),
  schonGenug('Schon genug?', 'Had enough already?'),
  zuHoch('Tja, zu hoch für dich?', 'Well, too high for you?'),
  gestochen('Zack, gestochen!', 'Bam, trumped!'),
  trumpf('Trumpf ist Trumpf!', 'Trumps are trumps!'),
  aufgehoben('Den hab ich mir aufgehoben!', 'I saved that one up!'),

  // Unter Partnern.
  verlass('Auf dich ist Verlass, Partner!', 'I can count on you, partner!'),
  somacht('So macht man das, Partner!', "That's how it's done, partner!"),
  unschlagbar('Wir zwei sind unschlagbar!', 'We two are unbeatable!'),

  // Rund ums Ende der Runde.
  gleichWeg('Gleich bin ich weg!', "I'm nearly out!"),
  feierabend('Ich riech schon den Feierabend!', 'I can smell the finish line!'),
  aufpassen('Jetzt aufgepasst, Leute!', 'Watch out now, folks!'),
  verneigt('Verneigt euch!', 'Bow down!'),
  ersterUndIhr('Fertig! Und ihr so?', 'Done! And how about you?'),
  winke('Ich wink euch von oben zu!', "I'll wave to you from up here!"),
  anfaenger('Anfängerglück!', "Beginner's luck!"),
  geschenkt('Das war geschenkt!', 'That was a gift!'),
  gutGenug('Mir reicht das völlig!', 'Good enough for me!'),
  absicht('Das war volle Absicht!', 'I totally meant to do that!'),
  gewinnenLassen('Ich hab euch gewinnen lassen!', 'I let you win!'),
  einerMuss('Einer muss ja Letzter sein …', 'Someone has to be last …'),
  abwasch('Du machst heute den Abwasch!', "You're on dish duty tonight!"),
  sieben('Damit gehört die Runde uns!', 'That makes this round ours!'),
  fuersKommen('Danke fürs Mitspielen!', 'Thanks for playing!'),
  naechste('Wartet auf die nächste Runde!', 'Just wait for the next round!'),

  // Beim Schnapsen.
  paar('Ein schönes Paar, gell?', "A lovely couple, aren't they?"),
  hochzeit('Da läuten die Glocken!', 'I hear wedding bells!'),
  zugedreht('Zu ist! Jetzt gilt es!', 'Closed! Now it counts!'),
  langt('Das geht sich locker aus!', "That's easily enough!"),
  mutig('Ganz schön mutig!', 'How very brave!'),
  zuFrueh('Ob das nicht zu früh war?', "Wasn't that a bit early?"),
  genug('Danke, ich hab genug!', "Thanks, I've got enough!"),
  bummerl('Das Bummerl schreib ich dir an!', 'That bummerl goes on your tab!'),
  aufgewaermt('Ich hab mich nur aufgewärmt!', 'I was only warming up!'),

  // Antworten auf einen Spruch.
  redNicht('Red nicht, spiel!', 'Less talk, more play!'),
  bellen('Hunde, die bellen …', 'All bark and no bite …'),
  huh('Huh, jetzt hab ich aber Angst!', "Ooh, now I'm really scared!"),
  lauter('Lauter, ich hör dich nicht!', "Louder, I can't hear you!"),
  merken('Das merk ich mir!', "I'll remember that!"),
  selberSchuld('Das sagst ausgerechnet du!', "Look who's talking!"),
  dankeDanke('Danke, danke!', 'Thank you, thank you!'),
  hoertMan('Das hört man gern!', 'Music to my ears!');

  const Taunt(this._german, this._english);
  final String _german;
  final String _english;
  String get text => tr(_german, _english);
}

/// Was ein Spieler sagen kann, nach Laune sortiert.
Map<String, List<Taunt>> get tauntMenu => {
      tr('Sticheln', 'Tease'): const [
        Taunt.holz,
        Taunt.oma,
        Taunt.angst,
        Taunt.alles,
        Taunt.ueben,
        Taunt.zittern,
      ],
      tr('Prahlen', 'Boast'): const [
        Taunt.profi,
        Taunt.schlaf,
        Taunt.krone,
        Taunt.meister,
        Taunt.autogramm,
      ],
      tr('Kontern', 'Hit back'): const [
        Taunt.abwarten,
        Taunt.rache,
        Taunt.glueck,
        Taunt.gemischt,
        Taunt.klappe,
        Taunt.respekt,
      ],
    };

/// Anlässe, zu denen die KI von sich aus etwas sagt.
enum TauntOccasion {
  /// Hat selbst einen Joker gelegt.
  joker(0.5, [Taunt.lacht, Taunt.basta, Taunt.schaut]),

  /// Jemand anderes hat einen Joker gelegt.
  othersJoker(0.35, [Taunt.schonWieder, Taunt.aermel, Taunt.gemischt]),

  /// Hat drei oder mehr gleiche gelegt.
  bigPlay(0.3, [Taunt.paket, Taunt.mehr, Taunt.nimmDas]),

  /// Hat eine sehr hohe Karte gelegt.
  highPlay(0.22, [Taunt.bietet, Taunt.tutWeh, Taunt.nimmDas]),
  trickWon(0.14, [
    Taunt.herDamit,
    Taunt.danke,
    Taunt.schaut,
    Taunt.gehoertMir,
    Taunt.schlaf,
  ]),

  /// Jemand hat auf die eigene Karte freiwillig gepasst.
  scaredOff(0.22, [Taunt.angst, Taunt.schonGenug, Taunt.zuHoch]),
  trumped(0.4, [Taunt.gestochen, Taunt.trumpf, Taunt.aufgehoben]),
  partnerTrick(0.16, [Taunt.verlass, Taunt.somacht, Taunt.unschlagbar]),
  almostDone(0.35, [Taunt.gleichWeg, Taunt.feierabend, Taunt.aufpassen]),

  finishedFirst(0.9, [Taunt.verneigt, Taunt.ersterUndIhr, Taunt.winke],
      always: true),

  /// Jemand anderes ist als Erster fertig.
  othersFirst(0.6, [Taunt.anfaenger, Taunt.geschenkt, Taunt.glueck],
      always: true),
  finished(0.3, [Taunt.gutGenug, Taunt.ersterUndIhr]),
  finishedLast(0.9, [Taunt.absicht, Taunt.gewinnenLassen, Taunt.einerMuss],
      always: true),

  /// Jemand anderes ist Letzter geworden.
  othersLast(0.7, [Taunt.abwasch, Taunt.ueben, Taunt.alles], always: true),

  /// Das eigene Paar hat die Mehrheit der Stiche.
  roundWon(0.8, [Taunt.sieben, Taunt.fuersKommen, Taunt.unschlagbar],
      always: true),
  roundLost(0.5, [Taunt.naechste, Taunt.gemischt, Taunt.geschenkt],
      always: true),

  /// Hat 20 oder 40 angesagt.
  melded(0.4, [Taunt.paar, Taunt.hochzeit, Taunt.schaut]),

  /// Hat den Talon zugedreht.
  talonClosed(0.7, [Taunt.zugedreht, Taunt.langt, Taunt.aufpassen],
      always: true),

  /// Der Gegner hat den Talon zugedreht.
  othersClosed(0.5, [Taunt.mutig, Taunt.zuFrueh, Taunt.abwarten], always: true),

  /// Hat eine Runde zu zweit gewonnen.
  duelWon(0.7, [Taunt.genug, Taunt.bummerl, Taunt.schlaf], always: true),
  duelLost(0.6, [Taunt.aufgewaermt, Taunt.rache, Taunt.gemischt], always: true),

  /// Hat eine Runde Whist ohne festen Partner gewonnen.
  wonAlone(0.7, [Taunt.schlaf, Taunt.krone, Taunt.meister], always: true);

  const TauntOccasion(this.chance, this.lines, {this.always = false});

  /// Wahrscheinlichkeit, dass jemand etwas sagt.
  final double chance;
  final List<Taunt> lines;

  /// Zählt auch dann, wenn gerade erst ein Spruch gefallen ist.
  final bool always;
}

const _waitingLines = [
  Taunt.holz,
  Taunt.oma,
  Taunt.eingeschlafen,
  Taunt.kaffee,
  Taunt.weihnachten,
  Taunt.wurzeln,
];

/// Wer von der KI was sagt.
typedef BotRemark = ({String speaker, Taunt taunt});

/// Entscheidet, was die KI während einer Runde von sich gibt.
///
/// Der Zufall hängt nur vom Spielverlauf ab: Geräte, die dieselben Ereignisse
/// in derselben Reihenfolge melden, zeigen ohne Absprache dieselben Sprüche,
/// und zwar dann, wenn das Ereignis bei ihnen zu sehen ist. Sprecher werden
/// deshalb mit Namen genannt, denn die Platznummern unterscheiden sich.
class BotTalk {
  BotTalk(int round) {
    _mix(round);
  }

  /// So viele Züge ist nach einem Spruch mindestens Ruhe.
  static const pause = 6;

  int _state = 1;
  int _plays = 0;
  int _quietUntil = 0;
  final Set<Taunt> _said = {};

  // Alle Zwischenwerte bleiben unter 2^53, damit Browser und Handy gleich
  // rechnen. Random(seed) ist nicht auf allen Plattformen gleich.
  static const _modulus = 2147483647;

  static int _step(int state) => state * 48271 % _modulus;

  int _next() => _state = _step(_state);

  void _mix(int value) {
    _state = _step((_state * 31 + value) % (_modulus - 1) + 1);
  }

  /// Meldet einen Zug. [value] beschreibt ihn, z. B. die Summe der Karten-Ids.
  void played(int value) {
    _plays++;
    _mix(value);
  }

  /// Meldet einen Anlass, zu dem einer von [bots] etwas sagen könnte. Auch
  /// ohne Kandidaten aufrufen, damit alle Geräte im Gleichschritt bleiben.
  BotRemark? consider(TauntOccasion occasion, Iterable<String> bots) {
    final roll = _next() / _modulus;
    final who = _next();
    final what = _next();
    if (bots.isEmpty || roll >= occasion.chance) return null;
    if (!occasion.always && _plays < _quietUntil) return null;
    var lines = occasion.lines.where((t) => !_said.contains(t)).toList();
    if (lines.isEmpty) lines = occasion.lines;
    final taunt = lines[what % lines.length];
    _said.add(taunt);
    _quietUntil = _plays + pause;
    return (speaker: _pick(bots, who), taunt: taunt);
  }

  /// Jemand überlegt schon lange. Verändert nichts, weil nicht jedes Gerät
  /// gleich lange wartet.
  BotRemark? waiting(Iterable<String> bots) {
    final roll = _step(_state);
    final who = _step(roll);
    final what = _step(who);
    if (bots.isEmpty || roll / _modulus >= 0.6) return null;
    return (
      speaker: _pick(bots, who),
      taunt: _waitingLines[what % _waitingLines.length],
    );
  }

  static String _pick(Iterable<String> bots, int number) {
    final sorted = bots.toList()..sort();
    return sorted[number % sorted.length];
  }
}

const _replies = [
  Taunt.redNicht,
  Taunt.bellen,
  Taunt.huh,
  Taunt.lauter,
  Taunt.merken,
  Taunt.selberSchuld,
  Taunt.klappe,
  Taunt.abwarten,
];

/// So lange braucht die KI für eine Antwort.
const tauntReplyTime = Duration(milliseconds: 1300);

/// Was einer der Plätze [bots] auf [taunt] antwortet; oft auch nichts.
({int seat, Taunt taunt})? replyToTaunt(
  Taunt taunt,
  List<int> bots,
  Random random,
) {
  if (bots.isEmpty || random.nextDouble() >= 0.65) return null;
  final lines = taunt == Taunt.respekt
      ? const [Taunt.dankeDanke, Taunt.hoertMan]
      : [
          for (final t in _replies)
            if (t != taunt) t,
        ];
  return (
    seat: bots[random.nextInt(bots.length)],
    taunt: lines[random.nextInt(lines.length)],
  );
}
