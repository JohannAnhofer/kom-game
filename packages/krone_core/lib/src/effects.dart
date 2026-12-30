import 'package:card_core/card_core.dart';

import 'abilities.dart';
import 'events.dart';

/// Was eine laufende Wirkung mit einem Spieler macht.
enum KroneMark {
  locked('gesperrt', 'locked'),
  raised('höher', 'higher'),
  lowered('niedriger', 'lower'),
  silenced('ohne Fähigkeiten', 'without abilities'),
  immune('gegen Negatives geschützt', 'safe from negative cards'),
  shielded('geschützt', 'protected'),
  resting('setzt aus', 'sits out'),
  more('mehr Karten', 'more cards'),
  fewer('weniger Karten', 'fewer cards'),

  /// Bei diesen beiden sagt die Stärke, welche Farbe oder Höhe gemeint ist.
  muted('Farbe zählt nicht', "suit doesn't count"),
  sealed('Höhe verboten', 'rank banned'),
  shackled('gefesselt', 'shackled'),

  /// Eine Karte hat für eine Runde keine Fähigkeit.
  hushed('ohne Fähigkeit', 'without ability'),
  trapping('Falle gestellt', 'trap set'),
  banned('verboten', 'banned'),

  /// Vom Bleizwerg: bis zum nächsten Austeilen und nicht für Joker.
  leaden('niedriger, außer Joker', 'lower, except jokers'),

  /// Was er anderen antut, trifft ihn selbst.
  echoing('schadet sich selbst', 'harms themselves'),
  raging('Steinschlag', 'rockfall'),

  /// Mitternacht: Es vergeht keine Zeit.
  timeless('Zeit steht', 'time stands still'),

  /// Vom Geheimrat und vom Erzmagier.
  presiding('bestimmt die Reihenfolge', 'decides the order'),
  conjuring('zaubert', 'casting'),

  /// Durch den Geheimgang eines anderen.
  grounded('ohne Orte', 'without places'),

  /// Von der Hydra: Die Stärke sagt, wie viele Karten es noch braucht.
  cowed('muss Fähigkeiten opfern', 'has to sacrifice abilities');

  const KroneMark(this._german, this._english);
  final String _german;
  final String _english;
  String get label => tr(_german, _english);

  /// Schadet dem, auf den es wirkt.
  bool get isHarmful => const {
        locked,
        lowered,
        silenced,
        fewer,
        muted,
        sealed,
        shackled,
        banned,
        echoing,
        grounded,
        cowed,
      }.contains(this);

  /// Hilft dem, auf den es wirkt.
  bool get isHelpful => const {
        raised,
        more,
        immune,
        raging,
        presiding,
        conjuring,
      }.contains(this);
}

/// Eine laufende Wirkung, wie sie alle am Tisch sehen.
class KroneStatus {
  const KroneStatus(this.player, this.mark, this.rounds, [this.amount = 0]);

  factory KroneStatus.fromJson(List<Object?> json) => KroneStatus(
        json[0]! as int,
        KroneMark.values.byName(json[1]! as String),
        json[2]! as int,
        json[3]! as int,
      );

  final int player;
  final KroneMark mark;

  /// So viele Stiche dauert sie noch; 0, wenn das offen ist.
  final int rounds;

  /// Um so viel höher oder niedriger. Bei [KroneMark.muted] und
  /// [KroneMark.sealed] die Nummer der Farbe oder Höhe.
  final int amount;

  KroneStatus seenBy(int viewer, int players) =>
      KroneStatus((player - viewer) % players, mark, rounds, amount);

  List<Object?> toJson() => [player, mark.name, rounds, amount];
}

/// Eine Wirkung auf [target] von [from] bis vor [until], in halben Runden.
/// Verhängt wurde sie zur Zeit [start].
class Effect {
  const Effect(
    this.mark, {
    required this.source,
    required this.owner,
    required this.target,
    required this.start,
    required this.from,
    required this.until,
    this.amount = 0,
    this.card,
    this.jailed = false,
    this.loan,
    this.petrifies = false,
  });

  final KroneMark mark;

  /// Die Karte, von der sie kommt.
  final Card source;
  final int owner;
  final int target;

  /// In welchem Stich sie entstanden ist, für den Drachen.
  final int start;

  final int from;
  final int until;

  /// Wie bei [KroneStatus.amount].
  final int amount;

  /// Diese Karte ist verboten, gefesselt oder ohne Fähigkeit.
  final Card? card;

  /// Vom Kerkermeister: endet, sobald [owner] keine Karten mehr hat.
  final bool jailed;

  /// Der Grubenherr hat sie sich geborgt oder unterbrochen.
  final Loan? loan;

  bool activeAt(int time) => from <= time && time < until;

  /// Vom Basilisken: Nichts kann daran etwas ändern.
  bool get isFixed => petrifies || kroneUntouchable(source);

  /// Der Namenlose war der Basilisk.
  final bool petrifies;

  /// Auch die Galionsfigur schützt nicht davor.
  bool get isRelentless =>
      isFixed || kroneAbilityOf(source) == KroneAbility.ironDwarf;

  /// Dieselbe Wirkung zu einer anderen Zeit, mit [by] für den, der sie sich
  /// geborgt hat.
  Effect during(int from, int until, {int? by, Loan? loan}) => Effect(
        mark,
        source: source,
        owner: by ?? owner,
        target: by ?? target,
        start: start,
        from: from,
        until: until,
        amount: amount,
        card: card,
        jailed: jailed,
        loan: loan ?? this.loan,
        petrifies: petrifies,
      );
}

/// Der Poltergeist geht um: Nach der laufenden Sperre ist der Nächste dran.
class Frost {
  Frost(this.source, this.owner, this.start, this.left, this.factor);

  final Card source;
  final int owner;
  final int start;

  /// Wen es noch trifft, der Reihe nach.
  final List<int> left;
  final int factor;

  /// Bis dahin läuft die Sperre des Letzten.
  int until = 0;
}

/// Eine Karte, die vor [player] liegen bleibt.
class Laid {
  Laid(this.player, this.card, this.ability, this.start, {int? owner})
      : uses = ability.uses,
        owner = owner ?? player;

  int player;

  /// Wer sie gelegt hat. Nur der Schwarze Fleck liegt vor jemand anderem.
  int owner;
  final Card card;
  final KroneAbility ability;
  final int start;

  /// So oft lässt sie sich noch nutzen.
  int uses;

  /// Beim Drahtzieher: Wie viele Fähigkeiten der Mitspieler zum Lenken er sich
  /// noch ansehen kann. Beim Querschläger, wen er noch fragt. Beim Minotaurus,
  /// wie oft er jeden noch sperren kann, und bei der Hydra, wie viele
  /// Fähigkeiten jeder noch opfern muss.
  final Map<int, int> strings = {};

  /// Die Karte, auf die der Meuterer wartet.
  Card? aim;

  /// Was der Erzmagier schon nachgeahmt hat.
  final Set<KroneAbility> cast = {};

  /// Wessen Ort das ist, solange ihn ein anderer mit dem Geheimgang nutzt.
  int? host;

  /// Bei Orten: ob er der aktive ist. Die anderen liegen verdeckt daneben.
  bool open = true;

  /// Der Baumeister neben diesem Ort.
  Card? builder;

  /// Ob ihn die Schwarzmagierin verdoppelt hat.
  bool doubled = false;

  /// So oft wirkt er: 2, wenn ihn die Schwarzmagierin verdoppelt oder einen Ort
  /// der Baumeister ausgebaut hat.
  int get factor => doubled || builder != null ? 2 : 1;

  /// Ab dann, in halben Runden, wirkt ein Ort wieder, der es nur jede zweite
  /// Runde tut.
  int due = 0;

  /// Was in der Schatzkammer liegt. Gezählt wird es weiter zur Hand.
  final Set<Card> stored = {};

  /// Was der Gelehrte schon kann, und wie viele davon auch genutzt wurden.
  final List<KroneAbility> lessons = [];
  int practised = 0;
}

/// Eine Falle der Fallenstellerin [source] für den Nächsten, der [owner]
/// sticht.
class Trap {
  const Trap(this.source, this.owner, this.start, this.rounds);

  final Card source;
  final int owner;
  final int start;
  final int rounds;
}

/// Das Goldzepter [source] hat [card] um [amount] erhöht oder der Intrigant sie
/// erniedrigt, dann ist er unter 0.
class Lift {
  const Lift(this.card, this.source, this.owner, this.start, this.amount);

  final Card card;
  final Card source;
  final int owner;
  final int start;
  final int amount;
}

/// Hinter [card] steht der Geheimbund [source]: Mit ihr zählt bis zu [amount]
/// mehr.
class Crowd {
  Crowd(this.card, this.source, this.owner, this.start, this.amount);

  final Card card;
  final Card source;
  final int owner;
  final int start;
  int amount;
}

/// Die Seherin [source] hat [owner] eine Karte wie [named] vorausgesagt.
class Prophecy {
  Prophecy(this.named, this.source, this.owner, this.start);

  final Card named;
  final Card source;
  final int owner;
  final int start;

  /// Diese wurde gespielt oder abgelegt, und [owner] bekommt sie.
  Card? aim;
}

/// Der Bleizwerg [source] macht die Karten von [target] um [amount] niedriger.
class Weight {
  const Weight(this.target, this.source, this.owner, this.start, this.amount);

  final int target;
  final Card source;
  final int owner;
  final int start;
  final int amount;
}

/// Was sich [player] mit dem Grubenherrn [source] geborgt hat, oder mit dem
/// Geheimgang die Orte der [hosts]. Zur Zeit [until] geht es zurück.
class Loan {
  Loan(this.source, this.player, this.start, this.until);

  /// Wer so lange keine Orte nutzen kann.
  final Set<int> hosts = {};

  /// Welche der geborgten Orte vorher offen waren.
  final Set<Laid> opened = {};

  final Card source;
  final int player;
  final int start;
  int until;

  /// Die Karten und vor wem sie sonst liegen.
  final Map<Laid, int> items = {};

  /// Fallen, wie sie jetzt und wie sie vorher waren.
  final Map<Trap, Trap> traps = {};

  /// Die Wirkungen, wie sie vorher waren.
  final List<Effect> before = [];
}

/// [player] hat den Piratenschatz oder das Phantom, bis zur Zeit [due].
class Hoard {
  Hoard(this.player, this.due);

  final int player;
  int due;
}

/// Karten, die eine Fähigkeit von [by] bewegt hat. Ein Platz ist `null`, wenn es
/// der Tisch war; [discarded], wenn sie abgelegt wurden.
class Moved {
  const Moved(this.by, this.cards, this.from, this.to,
      {this.discarded = false});

  final int by;
  final List<Card> cards;
  final int? from;
  final int? to;
  final bool discarded;
}

/// Der Unglücksring von [player]: Bis [free] kann er ihn ausspielen, dann ist er
/// bis [until] gesperrt. Beides in halben Runden.
class Ring {
  Ring(this.card, this.player, this.rounds, int now)
      : free = now + 2 * rounds,
        until = now + 4 * rounds;

  final Card card;
  final int player;
  final int rounds;
  int free;
  int until;
  bool struck = false;
}

/// [player] nutzt gerade [ability] mit [card]. Alles, was sie bewirkt, geschieht,
/// bevor die nächste an der Reihe ist.
class Acting {
  Acting(
    this.player,
    this.card,
    this.ability, {
    this.puller,
    this.prevented,
    this.charter,
    this.victim,
  });

  final int player;
  final Card card;
  final KroneAbility ability;

  /// Der Drahtzieher, der statt [player] entscheidet.
  final int? puller;

  /// Was noch zu tun ist, wenn der Runenschild sie verhindert.
  final void Function()? prevented;

  /// Der Kaperbrief, mit dem niemand sie verhindern kann.
  final Laid? charter;

  /// Die Fähigkeit wurde umgelenkt: [player] nutzt sie jetzt gegen den, von dem
  /// sie kam.
  final int? victim;

  /// Der Runenschild hatte seine Gelegenheit.
  bool announced = false;

  /// Sie hat gewirkt, oder jemand hat sie verhindert oder umgelenkt.
  bool used = false;
  bool stopped = false;

  /// So eingesetzt schadet sie niemandem.
  bool harmless = false;

  /// Nichts kann verhindern, dass sie trifft.
  bool get isRelentless =>
      charter != null ||
      ability == KroneAbility.silverDwarf ||
      ability == KroneAbility.ironDwarf;
}

/// Durch [card] wirkt nach dem Stich noch etwas.
class Claim {
  const Claim(this.ability, this.card, this.play, this.puller);

  final KroneAbility ability;
  final Card card;
  final KronePlayed play;

  /// Siehe [Acting.puller].
  final int? puller;

  int get owner => play.player;
}

/// [owner] spielt mit der Karte [source] für [target].
class Puppet {
  Puppet(this.source, this.owner, this.target, this.start, this.tricks);

  final Card source;
  final int owner;
  final int target;
  final int start;

  /// So viele Stiche dauert es noch, mit dem laufenden.
  int tricks;

  /// Die eine Fähigkeit in der Zwischenrunde ist schon genutzt.
  bool acted = false;
}
