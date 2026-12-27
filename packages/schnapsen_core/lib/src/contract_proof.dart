import 'package:card_core/card_core.dart';

import 'bits.dart';
import 'contract_board.dart';
import 'contract_sim.dart';
import 'rules.dart';

/// Prüft ein aufgelegtes Spiel: Alle Karten sind offen, der Alleinspieler
/// spielt so gut wie möglich, und die Gegner spielen gemeinsam so gut wie
/// möglich dagegen. Zu viert hilft ihm sein Partner beim Abwerfen.
class ContractProof {
  /// [hands] sind die Karten, die jeder Spieler noch auf der Hand hat.
  factory ContractProof(ContractBoard board, List<List<Card>> hands) {
    final sim = ContractSim.at(board);
    for (final (p, hand) in hands.indexed) {
      sim.setHand(p, hand.fold(0, (mask, c) => mask | 1 << c.id));
    }
    final search = _Search();
    if (sim.canClaim || search.survives(sim) == _Search.won) {
      return const ContractProof._(holds: true);
    }
    return ContractProof._(holds: false, beatenBy: _refute(search, sim));
  }

  const ContractProof._({required this.holds, this.beatenBy});

  /// Ob das Spiel nicht zu verlieren ist.
  final bool holds;

  /// Wer den Stich macht, an dem das Spiel scheitert, und womit. `null` auch
  /// dann, wenn alle Stiche gelingen, aber die Augen nicht reichen.
  final (int, Card)? beatenBy;

  /// Spielt von [now] aus die besten Züge aller, bis das Spiel verloren ist.
  static (int, Card)? _refute(_Search search, ContractSim now) {
    while (true) {
      final next = search.best(now)!;
      if (next.value == null) {
        now = next;
        continue;
      }
      if (next.tricks[1] == 0) return null;
      // Wer den Stich gemacht hat, ist als Nächster dran.
      final code = next.toMove == now.toMove
          ? lowestBit(next.gone ^ now.gone)
          : now.best;
      return (next.toMove, schnapsenDeck[next.decode(code)]);
    }
  }
}

class _Search {
  static const won = 99;

  final Map<(int, int, int), int> _known = {};

  /// Wie lange sich das Spiel halten lässt, je Stich 2, sonst [won]. Nur an
  /// den Augen zu scheitern zählt 1 mehr, als den letzten Stich abzugeben.
  int survives(ContractSim sim) {
    if (sim.value case final value?) {
      if (value > 0) return won;
      return sim.tricks[1] == 0 ? 2 * sim.tricks[0] + 1 : _tricks(sim) * 2;
    }
    if (sim.inTrick > 0) return _judge(sim).$1;
    // Vor jedem Stich legen die gespielten Karten schon die Augen fest.
    final key = (
      sim.gone,
      sim.twenties + sim.forties * 100,
      sim.toMove,
    );
    return _known[key] ??= _judge(sim).$1;
  }

  static int _tricks(ContractSim sim) => sim.tricks[0] + sim.tricks[1];

  /// Der Stand nach dem besten Zug.
  ContractSim? best(ContractSim sim) => _judge(sim).$2;

  (int, ContractSim?) _judge(ContractSim sim) {
    final helps = sim.toMove == sim.declarer || sim.toMove == sim.partner;
    // Früher kann das Spiel nicht mehr verloren gehen.
    final soonest = 2 * (_tricks(sim) + 1);
    var result = helps ? -1 : won + 1;
    ContractSim? after;
    for (var m = sim.legal; m != 0;) {
      final code = highestBit(m);
      m &= ~(1 << code);
      final next = ContractSim.copy(sim)..play(code);
      final tricks = survives(next);
      if (helps ? tricks > result : tricks < result) {
        result = tricks;
        after = next;
      }
      if (result == (helps ? won : soonest)) break;
    }
    return (result, after);
  }
}
