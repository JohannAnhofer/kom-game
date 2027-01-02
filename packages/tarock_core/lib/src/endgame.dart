import 'package:card_core/card_core.dart';

import 'cards.dart';
import 'result.dart';
import 'rules.dart';
import 'sim.dart';

const int _groups = TarockSim.groups;
const int _mondBit = 20;
const int _skuesBit = 21;
const int _trull = 1 | 1 << _mondBit | 1 << _skuesBit;
const int _kingBit = 7;

/// Rechnet die letzten Stiche eines Spiels um Punkte bei offenen Karten genau
/// aus: Was bekommt der Spieler, wenn ab jetzt alle bestmöglich spielen?
///
/// Zählt wie [countTarock], mit allen Prämien und Ansagen. Ein klarer Sieg ist
/// etwas mehr wert als ein knapper.
class TarockEndgame {
  TarockEndgame(
    TarockSim sim, {
    required int? partner,
    required List<TarockCard> talon,
    required List<TarockCard> discards,
    required List<TarockClaim> claims,
  })  : _contract = sim.contract,
        _claims = claims,
        _reserved = sim.reserved,
        _hands = sim.hands,
        _called = sim.called,
        _done = sim.tricks.length {
    _attackers = 1 << sim.declarer | (partner == null ? 0 : 1 << partner);
    _thirds = tarockThirds(discards);
    final own = _contract == TarockContract.solorufer &&
        _called >= 0 &&
        talon.any((c) => c.id == _called);
    if (own) {
      _thirds += tarockThirds(talon);
      for (final c in talon) {
        _collect(c.id);
      }
    }
    for (final t in sim.tricks) {
      if (!_attacks(t.winner)) continue;
      _tricks++;
      for (final (_, c) in t.cards) {
        _thirds += _worth[c.id];
        _collect(c.id);
      }
    }
    for (final (i, t) in sim.tricks.indexed) {
      for (final (p, c) in t.cards) {
        _ultimo(i, p, c.id, t.winner);
      }
    }
    _toMove = sim.toMove;
    for (final (i, id) in sim.trick.indexed) {
      _lay((sim.toMove - sim.trick.length + i) % tarockPlayers,
          TarockSim.groupOf(id), TarockSim.bitOf(id));
    }
  }

  /// Die Drittelpunkte jeder Karte.
  static final List<int> _worth = [
    for (final c in tarockDeck) tarockThirds([c]),
  ];

  final TarockContract _contract;
  final List<TarockClaim> _claims;
  final Map<int, int> _reserved;
  final int _called;
  final List<int> _hands;
  late final int _attackers;
  late final int _toMove;

  // Was die Seite des Spielers bisher hat.
  int _thirds = 0;
  int _tricks = 0;
  int _trulls = 0;
  int _kings = 0;

  /// Je Prämie, die an einem bestimmten Stich hängt: 1 für den Spieler, −1 für
  /// die Gegner.
  final List<int> _late = List.filled(TarockBonus.values.length, 0);
  int _done;

  // Der laufende Stich.
  final List<int> _cards = List.filled(tarockPlayers, 0);
  int _count = 0;
  int _leader = 0;
  int _led = 0;
  int _bestGroup = 0;
  int _bestBit = 0;
  int _winner = 0;

  bool _attacks(int p) => _attackers >> p & 1 == 1;

  void _collect(int id) {
    final bit = TarockSim.bitOf(id);
    if (TarockSim.groupOf(id) == 0) {
      if (_trull >> bit & 1 == 1) _trulls++;
    } else if (bit == _kingBit) {
      _kings++;
    }
  }

  void _ultimo(int trick, int player, int id, int winner) {
    final left = tarockTricks - 1 - trick;
    if (left == 0 && id == _called) {
      _late[TarockBonus.kingUltimo.index] = _attacks(winner) ? 1 : -1;
    }
    if (left < 4 && TarockSim.groupOf(id) == 0 && TarockSim.bitOf(id) == left) {
      _late[TarockBonus.birds[left].index] =
          _attacks(player) == (winner == player) ? 1 : -1;
    }
  }

  /// Was der Spieler von jedem Gegner bekommt.
  /// Müsste er dafür mehr als [budget] Karten durchspielen, kommt null.
  double? solve({int budget = 1000000000}) {
    _left = budget;
    final value = _go(_toMove, -1e9, 1e9);
    return _left < 0 ? null : value;
  }

  int _left = 0;

  void _lay(int player, int group, int bit) {
    if (_count == 0) {
      _led = group;
      _leader = player;
    }
    if (_count == 0 ||
        (group == _bestGroup
            ? bit > _bestBit
            : group == 0 && !_contract.suitsOnly)) {
      _bestGroup = group;
      _bestBit = bit;
      _winner = player;
    }
    _cards[_count++] = group * tarockCount + bit;
  }

  double _value() {
    final needed = _thirds >= tarockNeeded;
    var level = 0;
    for (final c in _claims) {
      if (c.bonus == null) level = c.level;
    }
    var sum =
        ((needed ? _contract.value : -_contract.lostValue) << level).toDouble();
    for (final b in TarockBonus.values) {
      final silent = switch (b) {
        TarockBonus.valat => _tricks == tarockTricks
            ? 1
            : _tricks == 0
                ? -1
                : 0,
        _ when _contract.suitsOnly => 0,
        TarockBonus.trull => _trulls == 3
            ? 1
            : _trulls == 0
                ? -1
                : 0,
        TarockBonus.kings => _kings == 4
            ? 1
            : _kings == 0
                ? -1
                : 0,
        _ => _late[b.index],
      };
      TarockClaim? claim;
      for (final c in _claims) {
        if (c.bonus == b) claim = c;
      }
      if (claim == null && silent == 0) continue;
      final sign = claim == null
          ? silent
          : silent == (claim.attacks ? 1 : -1)
              ? silent
              : (claim.attacks ? -1 : 1);
      final value = b == TarockBonus.valat
          ? 4 * _contract.value
          : b.value * (_contract.solo ? 2 : 1);
      sum +=
          sign * ((claim == null ? value : 2 * value) << (claim?.level ?? 0));
    }
    return sum + (_thirds - tarockNeeded) * 0.01;
  }

  double _go(int p, double low, double high) {
    if (--_left < 0) return 0;
    final own = p * _groups;
    if (_count == 0) {
      var any = 0;
      for (var g = 0; g < _groups; g++) {
        any |= _hands[own + g];
      }
      if (any == 0) return _value();
    }
    final up = _attacks(p);
    var best = up ? -1e9 : 1e9;
    final int from, to;
    if (_count == 0) {
      var suits = 0;
      for (var g = 1; g < _groups; g++) {
        suits |= _hands[own + g];
      }
      from = _contract.suitsOnly && suits != 0 ? 1 : 0;
      to = _groups;
    } else if (_hands[own + _led] != 0) {
      from = _led;
      to = _led + 1;
    } else if (_hands[own] != 0) {
      from = 0;
      to = 1;
    } else {
      from = 1;
      to = _groups;
    }
    final keep = _reserved.isEmpty ? 0 : _kept(own, from, to);
    // Die Züge, die vermutlich besten zuerst: So fallen die anderen schneller
    // weg.
    final first = (_done * tarockPlayers + _count) * _width;
    var n = first;
    final ours = _count > 0 && _attacks(_winner) == up;
    for (var g = from; g < to; g++) {
      final at = own + g;
      var others = 0;
      for (var q = g; q < _hands.length; q += _groups) {
        if (q != at) others |= _hands[q];
      }
      if (_count > 0 && g == _bestGroup) others |= 1 << _bestBit;
      var last = -1;
      for (var m = _hands[at]; m != 0;) {
        final bit = highestBit(m);
        m ^= 1 << bit;
        if (keep != 0 && !_may(keep, g, bit)) continue;
        // Nachbarn gleichen Werts, zwischen denen keine Karte mehr im Spiel
        // ist, sind gleich gut.
        if (last >= 0 &&
            others & ((1 << last) - 1) & ~((1 << bit) - 1) == 0 &&
            _same(g, last, bit)) {
          last = bit;
          continue;
        }
        last = bit;
        final card = g * tarockCount + bit;
        final worth = _worth[_pointsOf[card]];
        final int rank;
        if (_count == 0) {
          // Sichere Stiche zuerst.
          rank = others >> bit == 0 ? 100 + worth : worth;
        } else {
          final beats =
              g == _bestGroup ? bit > _bestBit : g == 0 && !_contract.suitsOnly;
          rank = beats
              ? (ours ? 20 + worth - bit : 200 + worth - bit)
              : ours
                  ? 100 + worth
                  : 50 - worth;
        }
        var k = n++;
        while (k > first && _ranks[k - 1] < rank) {
          _ranks[k] = _ranks[k - 1];
          _moves[k] = _moves[k - 1];
          k--;
        }
        _ranks[k] = rank;
        _moves[k] = card;
      }
    }
    for (var k = first; k < n; k++) {
      final card = _moves[k];
      final g = card ~/ tarockCount;
      final value = _try(p, own + g, g, card - g * tarockCount, low, high);
      if (up) {
        if (value > best) best = value;
        if (best > low) low = best;
      } else {
        if (value < best) best = value;
        if (best < high) high = best;
      }
      if (low >= high) return best;
    }
    return best;
  }

  static const _width = tarockTricks;
  final List<int> _moves =
      List.filled(tarockTricks * tarockPlayers * _width, 0);
  final List<int> _ranks =
      List.filled(tarockTricks * tarockPlayers * _width, 0);

  static final List<int> _pointsOf = () {
    final list = List.filled(_groups * tarockCount, 0);
    for (final c in tarockDeck) {
      list[TarockSim.groupOf(c.id) * tarockCount + TarockSim.bitOf(c.id)] =
          c.id;
    }
    return list;
  }();

  static bool _same(int group, int a, int b) =>
      (group != 0 || b > 3 && a < _mondBit) &&
      _worth[_pointsOf[group * tarockCount + a]] ==
          _worth[_pointsOf[group * tarockCount + b]];

  // Angesagte Karten, siehe [tarockKeepReserved]: 1 heißt, nur was frei ist,
  // sonst steht dort die eine erlaubte Karte plus 2.
  int _kept(int own, int from, int to) {
    var free = false;
    var waits = false;
    var highest = -1;
    for (var g = from; g < to; g++) {
      for (var m = _hands[own + g]; m != 0; m &= m - 1) {
        final bit = lowestBit(m);
        final trick = _reserved[_pointsOf[g * tarockCount + bit]];
        if (trick == _done) return g * tarockCount + bit + 2;
        if (trick == null || trick < _done) {
          free = true;
        } else {
          waits = true;
          if (highest < 0 || bit > highest % tarockCount) {
            highest = g * tarockCount + bit;
          }
        }
      }
    }
    return !waits
        ? 0
        : free
            ? 1
            : highest + 2;
  }

  bool _may(int keep, int group, int bit) {
    final at = group * tarockCount + bit;
    if (keep > 1) return at == keep - 2;
    return (_reserved[_pointsOf[at]] ?? -1) < _done;
  }

  double _try(int p, int at, int group, int bit, double low, double high) {
    final hand = _hands[at];
    final count = _count;
    final led = _led;
    final leader = _leader;
    final bestGroup = _bestGroup;
    final bestBit = _bestBit;
    final winner = _winner;
    _hands[at] = hand & ~(1 << bit);
    _lay(p, group, bit);
    final double value;
    if (_count < tarockPlayers) {
      value = _go((p + 1) % tarockPlayers, low, high);
    } else {
      value = _endTrick(low, high);
    }
    _hands[at] = hand;
    _count = count;
    _led = led;
    _leader = leader;
    _bestGroup = bestGroup;
    _bestBit = bestBit;
    _winner = winner;
    return value;
  }

  double _endTrick(double low, double high) {
    final a = _cards[0], b = _cards[1], c = _cards[2], d = _cards[3];
    var winner = _winner;
    if (!_contract.suitsOnly || _led == 0) {
      var trull = 0;
      var pagat = 0;
      for (var i = 0; i < tarockPlayers; i++) {
        final bit = _cards[i];
        if (bit < tarockCount) trull |= 1 << bit & _trull;
        if (bit == 0) pagat = i;
      }
      if (trull == _trull) winner = (_leader + pagat) % tarockPlayers;
    }
    final thirds = _thirds;
    final tricks = _tricks;
    final trulls = _trulls;
    final kings = _kings;
    final left = tarockTricks - 1 - _done;
    final ultimo = _late[TarockBonus.kingUltimo.index];
    final bird = left < 4 ? _late[TarockBonus.birds[left].index] : 0;
    final mine = _attacks(winner);
    if (mine) _tricks++;
    for (var i = 0; i < tarockPlayers; i++) {
      final id = _pointsOf[_cards[i]];
      if (mine) {
        _thirds += _worth[id];
        _collect(id);
      }
      if (left < 4) _ultimo(_done, (_leader + i) % tarockPlayers, id, winner);
    }
    _done++;
    _count = 0;
    final value = _go(winner, low, high);
    _done--;
    _thirds = thirds;
    _tricks = tricks;
    _trulls = trulls;
    _kings = kings;
    _late[TarockBonus.kingUltimo.index] = ultimo;
    if (left < 4) _late[TarockBonus.birds[left].index] = bird;
    _cards[0] = a;
    _cards[1] = b;
    _cards[2] = c;
    _cards[3] = d;
    return value;
  }
}
