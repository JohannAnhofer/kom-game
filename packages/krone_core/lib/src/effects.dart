import 'package:card_core/card_core.dart';

import 'abilities.dart';
import 'events.dart';

/// Was eine laufende Wirkung mit einem Spieler macht.
enum KroneMark {
  locked('gesperrt'),
  raised('höher'),
  lowered('niedriger'),
  silenced('ohne Fähigkeiten'),
  immune('gegen Negatives geschützt'),
  shielded('geschützt'),
  resting('setzt aus'),
  more('mehr Karten'),
  fewer('weniger Karten'),

  /// Bei diesen beiden sagt die Stärke, welche Farbe oder Höhe gemeint ist.
  muted('Farbe zählt nicht'),
  sealed('Höhe verboten'),
  shackled('gefesselt'),

  /// Eine Karte hat für eine Runde keine Fähigkeit.
  hushed('ohne Fähigkeit'),
  trapping('Falle gestellt'),
  banned('verboten');

  const KroneMark(this.label);
  final String label;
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

  bool activeAt(int time) => from <= time && time < until;

  /// Vom Basilisken: Nichts kann daran etwas ändern.
  bool get isFixed => kroneUntouchable(source);

  /// Dieselbe Wirkung zu einer anderen Zeit.
  Effect during(int from, int until) => Effect(
        mark,
        source: source,
        owner: owner,
        target: target,
        start: start,
        from: from,
        until: until,
        amount: amount,
        card: card,
        jailed: jailed,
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
  Laid(this.player, this.card, this.ability, this.start) : uses = ability.uses;

  final int player;
  final Card card;
  final KroneAbility ability;
  final int start;

  /// So oft lässt sie sich noch nutzen.
  int uses;

  /// Beim Drahtzieher: Wie viele Fähigkeiten der Mitspieler zum Lenken er sich
  /// noch ansehen kann.
  final Map<int, int> strings = {};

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
  Acting(this.player, this.card, this.ability, {this.puller, this.prevented});

  final int player;
  final Card card;
  final KroneAbility ability;

  /// Der Drahtzieher, der statt [player] entscheidet.
  final int? puller;

  /// Was noch zu tun ist, wenn der Runenschild sie verhindert.
  final void Function()? prevented;

  /// Der Runenschild hatte seine Gelegenheit.
  bool announced = false;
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
