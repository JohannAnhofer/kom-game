import 'dart:math';

/// Alle Sprüche, die am Tisch fallen können.
///
/// Über das Netz geht nur der [name]; frei getippte Texte gibt es nicht.
enum Taunt {
  // Zur Auswahl für Spieler, siehe [tauntMenu].
  holz('Karte oder ein Stück Holz!'),
  oma('Meine Oma spielt schneller!'),
  angst('Na, Angst?'),
  alles('War das schon alles?'),
  ueben('Das üben wir noch!'),
  zittern('Deine Karten zittern ja!'),
  profi('Vorsicht, hier sitzt ein Profi!'),
  schlaf('Das gewinn ich im Schlaf!'),
  krone('Putzt schon mal meine Krone!'),
  meister('Schaut zu und lernt was!'),
  autogramm('Autogramme gibt es nachher!'),
  abwarten('Wart nur ab!'),
  rache('Das gibt Rache!'),
  glueck('Reines Glück!'),
  gemischt('Wer hat denn da gemischt?'),
  klappe('Große Klappe, kleine Karten!'),
  respekt('Respekt!'),

  // Beim Warten.
  eingeschlafen('Schläfst du schon?'),
  kaffee('Ich hol mir mal einen Kaffee.'),
  weihnachten('Wird das heuer noch was?'),
  wurzeln('Ich schlag hier gleich Wurzeln!'),

  // Beim Legen und Stechen.
  nimmDas('Nimm das!'),
  paket('Gleich im ganzen Paket!'),
  mehr('Darf es ein bisserl mehr sein?'),
  bietet('Na, wer bietet mehr?'),
  tutWeh('Die tut weh, gell?'),
  lacht('Der Joker lacht am besten!'),
  basta('Joker. Ende der Diskussion!'),
  schonWieder('Joker? So kann das jeder!'),
  aermel('Hast du den aus dem Ärmel?'),
  herDamit('Her damit!'),
  danke('Danke, den nehm ich!'),
  schaut('Da schaut ihr, was?'),
  gehoertMir('Der gehört mir!'),
  schonGenug('Schon genug?'),
  zuHoch('Tja, zu hoch für dich?'),
  gestochen('Zack, gestochen!'),
  trumpf('Trumpf ist Trumpf!'),
  aufgehoben('Den hab ich mir aufgehoben!'),

  // Unter Partnern.
  verlass('Auf dich ist Verlass, Partner!'),
  somacht('So macht man das, Partner!'),
  unschlagbar('Wir zwei sind unschlagbar!'),

  // Rund ums Ende der Runde.
  gleichWeg('Gleich bin ich weg!'),
  feierabend('Ich riech schon den Feierabend!'),
  aufpassen('Jetzt aufgepasst, Leute!'),
  verneigt('Verneigt euch!'),
  ersterUndIhr('Fertig! Und ihr so?'),
  winke('Ich wink euch von oben zu!'),
  anfaenger('Anfängerglück!'),
  geschenkt('Das war geschenkt!'),
  gutGenug('Mir reicht das völlig!'),
  absicht('Das war volle Absicht!'),
  gewinnenLassen('Ich hab euch gewinnen lassen!'),
  einerMuss('Einer muss ja Letzter sein …'),
  abwasch('Du machst heute den Abwasch!'),
  sieben('Damit gehört die Runde uns!'),
  fuersKommen('Danke fürs Mitspielen!'),
  naechste('Wartet auf die nächste Runde!'),

  // Beim Schnapsen.
  paar('Ein schönes Paar, gell?'),
  hochzeit('Da läuten die Glocken!'),
  zugedreht('Zu ist! Jetzt gilt es!'),
  langt('Das geht sich locker aus!'),
  mutig('Ganz schön mutig!'),
  zuFrueh('Ob das nicht zu früh war?'),
  genug('Danke, ich hab genug!'),
  bummerl('Das Bummerl schreib ich dir an!'),
  aufgewaermt('Ich hab mich nur aufgewärmt!'),

  // Antworten auf einen Spruch.
  redNicht('Red nicht, spiel!'),
  bellen('Hunde, die bellen …'),
  huh('Huh, jetzt hab ich aber Angst!'),
  lauter('Lauter, ich hör dich nicht!'),
  merken('Das merk ich mir!'),
  selberSchuld('Das sagst ausgerechnet du!'),
  dankeDanke('Danke, danke!'),
  hoertMan('Das hört man gern!');

  const Taunt(this.text);
  final String text;
}

/// Was ein Spieler sagen kann, nach Laune sortiert.
const tauntMenu = <String, List<Taunt>>{
  'Sticheln': [
    Taunt.holz,
    Taunt.oma,
    Taunt.angst,
    Taunt.alles,
    Taunt.ueben,
    Taunt.zittern,
  ],
  'Prahlen': [
    Taunt.profi,
    Taunt.schlaf,
    Taunt.krone,
    Taunt.meister,
    Taunt.autogramm,
  ],
  'Kontern': [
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
