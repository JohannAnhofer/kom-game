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

  /// So viele Stiche dauert sie noch.
  final int rounds;

  /// Um so viel höher oder niedriger.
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
  final int start;
  final int from;
  final int until;

  /// Um so viel höher oder niedriger.
  final int amount;

  /// Diese Karte ist verboten.
  final Card? card;

  /// Vom Kerkermeister: endet, sobald [owner] keine Karten mehr hat.
  final bool jailed;

  bool activeAt(int time) => from <= time && time < until;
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

/// Eine Karte, die offen vor [player] liegen bleibt.
class Laid {
  const Laid(this.player, this.card, this.ability, this.start);

  final int player;
  final Card card;
  final KroneAbility ability;
  final int start;
}

/// Durch [card] wirkt nach dem Stich noch etwas.
class Claim {
  const Claim(this.ability, this.card, this.play);

  final KroneAbility ability;
  final Card card;
  final KronePlayed play;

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
