import 'package:card_core/card_core.dart';

import 'rules.dart';
import 'sim.dart';

const int _groups = TarockSim.groups;
const int _mondBit = 20;
const int _skuesBit = 21;
const int _trullBits = 1 | 1 << _mondBit | 1 << _skuesBit;

/// Rechnet ein Spiel um Stiche (Piccolo, Bettler) bei offenen Karten genau aus:
/// Kann der Spieler es gegen die besten Gegner noch schaffen?
class TarockSolver {
  /// Gibt nach [budget] Karten auf.
  TarockSolver(TarockSim sim, {this.budget = 20000})
      : _declarer = sim.declarer,
        _goal = sim.contract.goal!,
        _hands = List.of(sim.hands),
        _leader = (sim.toMove - sim.trick.length) % tarockPlayers,
        _tricks = sim.declarerTricks {
    for (final (i, id) in sim.trick.indexed) {
      _lay((_leader + i) % tarockPlayers, TarockSim.groupOf(id),
          TarockSim.bitOf(id));
    }
    _toMove = sim.toMove;
  }

  final int budget;
  final int _declarer;
  final int _goal;
  final List<int> _hands;
  final int _leader;
  late final int _toMove;
  int _tricks;
  int _nodes = 0;

  // Der laufende Stich.
  int _count = 0;
  int _led = 0;
  int _bestGroup = 0;
  int _bestBit = 0;
  int _winner = 0;
  int _trull = 0;
  int _pagatFrom = 0;

  /// Je Stand vor einem Stich, ob es der Spieler schafft.
  final Map<(int, int), bool> _known = {};

  /// Ob der Spieler es schafft; `null`, wenn es zu lange dauert.
  bool? solve() {
    if (_tricks > _goal) return false;
    final result = _count == 0 ? _lead(_toMove) : _play(_toMove);
    return _nodes > budget ? null : result;
  }

  void _lay(int player, int group, int bit) {
    if (_count == 0) _led = group;
    if (_count == 0 || (group == _bestGroup ? bit > _bestBit : group == 0)) {
      _bestGroup = group;
      _bestBit = bit;
      _winner = player;
    }
    if (group == 0 && _trullBits >> bit & 1 == 1) {
      _trull |= 1 << bit;
      if (bit == 0) _pagatFrom = player;
      if (_trull == _trullBits) _winner = _pagatFrom;
    }
    _count++;
  }

  bool _lead(int p) {
    var tarocks = p;
    var suits = 0;
    var left = 0;
    for (var q = 0, at = 0; q < tarockPlayers; q++, at += _groups) {
      left |= _hands[at] << 2;
      for (var g = 1; g < _groups; g++) {
        suits += _hands[at + g] << 8 * (g - 1);
      }
    }
    if (left == 0 && suits == 0) return _tricks == _goal;
    tarocks += left + (_tricks << 24);
    final key = (tarocks, suits);
    return _known[key] ??= _play(p);
  }

  bool _play(int p) {
    if (++_nodes > budget) return false;
    final own = p * _groups;
    var tarocks = _hands[own];
    if (tarocks & (tarocks - 1) != 0) tarocks &= ~1;
    final mine = p == _declarer;
    if (_count == 0) {
      for (var g = _groups - 1; g >= 0; g--) {
        if (_try(p, g, g == 0 ? tarocks : _hands[own + g]) == mine) {
          return mine;
        }
      }
      return !mine;
    }
    final same = _led == 0 ? tarocks : _hands[own + _led];
    final group = same != 0 ? _led : 0;
    final cards = same != 0 ? same : tarocks;
    if (cards == 0) {
      for (var g = 1; g < _groups; g++) {
        if (_try(p, g, _hands[own + g]) == mine) return mine;
      }
      return !mine;
    }
    final beating = group == _bestGroup
        ? cards & ~((1 << _bestBit + 1) - 1)
        : group == 0
            ? cards
            : 0;
    return _try(p, group, beating != 0 ? beating : cards);
  }

  /// Ob es der Spieler schafft, wenn [p] eine der [cards] legt und die für sich
  /// beste nimmt.
  bool _try(int p, int group, int cards) {
    final mine = p == _declarer;
    // Nachbarn, zwischen denen keine Karte mehr im Spiel ist, sind gleich gut.
    var others = 0;
    for (var q = 0, at = group; q < tarockPlayers; q++, at += _groups) {
      if (q != p) others |= _hands[at];
    }
    if (_count > 0 && group == _bestGroup) others |= 1 << _bestBit;
    final at = p * _groups + group;
    final hand = _hands[at];
    final count = _count;
    final led = _led;
    final bestGroup = _bestGroup;
    final bestBit = _bestBit;
    final winner = _winner;
    final trull = _trull;
    final pagatFrom = _pagatFrom;
    final tricks = _tricks;
    var last = -1;
    for (var m = cards; m != 0; m &= m - 1) {
      final bit = lowestBit(m);
      final between =
          last < 0 ? 1 : others & ((1 << bit) - 1) & ~((1 << last + 1) - 1);
      final special = group == 0 && (bit == _mondBit || last == 0);
      if (between == 0 && !special) {
        last = bit;
        continue;
      }
      last = bit;
      _hands[at] = hand & ~(1 << bit);
      _lay(p, group, bit);
      final bool good;
      if (_count < tarockPlayers) {
        good = _play((p + 1) % tarockPlayers);
      } else {
        final next = _winner;
        if (next == _declarer) _tricks++;
        _count = 0;
        _trull = 0;
        good = _tricks <= _goal && _lead(next);
      }
      _hands[at] = hand;
      _count = count;
      _led = led;
      _bestGroup = bestGroup;
      _bestBit = bestBit;
      _winner = winner;
      _trull = trull;
      _pagatFrom = pagatFrom;
      _tricks = tricks;
      if (good == mine) return mine;
      if (_nodes > budget) return false;
    }
    return !mine;
  }
}
