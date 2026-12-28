import 'package:card_core/card_core.dart';

import 'bits.dart';
import 'contract.dart';
import 'contract_board.dart';
import 'rules.dart';

/// Kompakter Spielstand. Wer 66 Augen hat, meldet sich hier sofort. Beim
/// Zehnergang sind die Karten umgerechnet, damit eine höhere Zahl immer die
/// stärkere Karte ist.
class ContractSim {
  ContractSim(
    this.seats,
    this.contract,
    this.calledSuit,
    this.declarer, {
    this.bonus = 0,
  })  : trump = contract.trumps ? calledSuit.index : -1,
        partner = seats.pairs ? declarer ^ 2 : -1,
        hands = List.filled(seats.players, 0);

  /// Der Stand von [board], während ausgespielt wird, noch ohne Handkarten.
  factory ContractSim.at(ContractBoard board) {
    final sim = ContractSim(
      board.seats,
      board.contract,
      board.calledSuit!,
      board.declarer,
      bonus: board.call.bonus,
    )..toMove = board.toMove!;
    for (final card in [
      for (final tricks in board.taken) ...tricks.expand((t) => t),
      ...board.trickCards,
    ]) {
      sim.gone |= 1 << sim.encode(card.id);
    }
    for (final (i, p) in board.trick.indexed) {
      sim.addToTrick(p.player, sim.encode(p.card.id), first: i == 0);
    }
    for (var side = 0; side < 2; side++) {
      sim.tricks[side] = board.tricksOf(side);
      sim.eyes[side] = board.eyes(side) + board.waitingMeld(side);
    }
    if (board.contract.goal == ContractGoal.quick) {
      sim.eyes[0] = board.trickEyes(0);
      board.meldsOf(0).forEach(sim.addQuickMeld);
    }
    return sim;
  }

  ContractSim.copy(ContractSim o)
      : seats = o.seats,
        contract = o.contract,
        bonus = o.bonus,
        calledSuit = o.calledSuit,
        declarer = o.declarer,
        trump = o.trump,
        partner = o.partner,
        hands = [...o.hands],
        toMove = o.toMove,
        gone = o.gone,
        led = o.led,
        best = o.best,
        winner = o.winner,
        inTrick = o.inTrick,
        trickEyes = o.trickEyes,
        twenties = o.twenties,
        forties = o.forties,
        value = o.value {
    eyes.setAll(0, o.eyes);
    tricks.setAll(0, o.tricks);
  }

  final ContractSeats seats;
  final Contract contract;
  final Suit calledSuit;
  final int declarer;

  /// Ein Punkt mehr für ein Spiel von der Hand.
  final int bonus;
  final int trump;
  int toMove = 0;

  /// Der Partner des Alleinspielers, zu dritt -1.
  final int partner;
  final List<int> hands;
  int gone = 0;

  /// Je Seite: 0 ist der Alleinspieler. Seine Ansagen bei einem Schnapser
  /// stehen in [twenties] und [forties], weil sie nicht immer zählen.
  final List<int> eyes = [0, 0];
  int twenties = 0;
  int forties = 0;
  final List<int> tricks = [0, 0];

  int led = -1;
  int best = -1;
  int winner = -1;
  int inTrick = 0;
  int trickEyes = 0;

  /// Punkte aus Sicht des Alleinspielers, sobald die Runde entschieden ist.
  int? value;

  bool get _tenHigh => contract == Contract.zehnergang;

  int encode(int id) => _tenHigh ? id - id % 5 + (id % 5 + 1) % 5 : id;
  int decode(int code) =>
      _tenHigh ? code - code % 5 + (code % 5 + 4) % 5 : code;

  int _side(int p) =>
      p == declarer || p == partner && contract == Contract.normal ? 0 : 1;

  /// Beim Bettler setzt der Partner aus.
  bool get _threeCards => partner >= 0 && contract.goal == ContractGoal.noTrick;

  int _next(int p) {
    final n = seats.next(p);
    return _threeCards && n == partner ? seats.next(n) : n;
  }

  int get _trickSize => _threeCards ? 3 : seats.players;

  /// Am Zug ist der Partner, der dem Alleinspieler keinen Stich nehmen darf.
  bool get _mustDuck => toMove == partner && contract != Contract.normal;

  void setHand(int p, int ids) {
    var mask = 0;
    for (var m = ids; m != 0; m &= m - 1) {
      mask |= 1 << encode(lowestBit(m));
    }
    hands[p] = mask;
  }

  bool _beats(int code) =>
      code ~/ 5 == best ~/ 5 ? code > best : code ~/ 5 == trump;

  void addToTrick(int p, int code, {required bool first}) {
    if (first) led = code;
    if (first || _beats(code)) {
      best = code;
      winner = p;
    }
    inTrick++;
    trickEyes += eyesByRank[decode(code) % 5];
  }

  void play(int code) {
    final p = toMove;
    final first = inTrick == 0;
    hands[p] &= ~(1 << code);
    gone |= 1 << code;
    if (first && contract.melds) {
      final rank = code % 5;
      final mate = code - rank + 3 - rank;
      if ((rank == 1 || rank == 2) && hands[p] >> mate & 1 == 1) {
        final meld = code ~/ 5 == trump ? 40 : 20;
        if (contract.goal == ContractGoal.quick && p == declarer) {
          addQuickMeld(meld);
        } else {
          eyes[_side(p)] += meld;
        }
      }
    }
    addToTrick(p, code, first: first);
    toMove = _next(p);
    if (inTrick == _trickSize) {
      final side = _side(winner);
      eyes[side] += trickEyes;
      tricks[side]++;
      toMove = winner;
      led = best = winner = -1;
      inTrick = trickEyes = 0;
      _decide(side);
    } else if (first) {
      _decide(null);
    }
  }

  void addQuickMeld(int meld) => meld == 40 ? forties += 40 : twenties += 20;

  /// Was der Alleinspieler bei einem Schnapser gerade melden kann.
  int get _quickEyes {
    final done = tricks[0] + tricks[1];
    return eyes[0] +
        (done <= seats.quickTricksWith(20) ? twenties : 0) +
        (done <= seats.quickTricksWith(40) ? forties : 0);
  }

  /// Ob der Alleinspieler einen Schnapser gleich melden könnte.
  bool get canClaim =>
      contract.goal == ContractGoal.quick &&
      inTrick == 0 &&
      tricks[0] > 0 &&
      _quickEyes >= schnapsenGoal;

  void _decide(int? lastSide) {
    final done = tricks[0] + tricks[1];
    final points = contract.points + bonus;
    switch (contract.goal) {
      case ContractGoal.normal:
        for (final s in [0, 1]) {
          if (tricks[s] == 0 || eyes[s] < schnapsenGoal) continue;
          final worth = tricks[1 - s] == 0
              ? 3
              : eyes[1 - s] < 33
                  ? 2
                  : 1;
          value = s == 0 ? worth + bonus : -worth - bonus;
          return;
        }
        if (done == seats.handSize) {
          value = lastSide == 0 ? 1 + bonus : -1 - bonus;
        }
      case ContractGoal.noTrick:
        if (tricks[0] > 0) {
          value = -points;
        } else if (done == seats.handSize) {
          value = points;
        }
      case ContractGoal.quick:
        if (tricks[1] > 0) {
          value = -points;
        } else if (tricks[0] > 0 && _quickEyes >= schnapsenGoal) {
          value = points;
        } else if (done == seats.quickTricks) {
          value = -points;
        }
      case ContractGoal.allTricks:
        if (tricks[1] > 0) {
          value = -points;
        } else if (done == seats.handSize) {
          value = points;
        }
    }
  }

  int finish() {
    while (value == null) {
      play(rule());
    }
    return value!;
  }

  // --- Faustregeln ---------------------------------------------------------
  // Sie nutzen nur, was der Spieler am Zug wissen darf.

  int get _mine => hands[toMove];

  /// Der Alleinspieler nimmt die Karten [extra] und legt zwei ab.
  void exchange(int extra) {
    for (var m = extra; m != 0; m &= m - 1) {
      hands[declarer] |= 1 << encode(lowestBit(m));
    }
    for (var i = 0; i < seats.talonSize; i++) {
      final hand = hands[declarer];
      var worst = -1;
      var lowest = 1 << 20;
      for (var m = hand; m != 0; m &= m - 1) {
        final code = lowestBit(m);
        final value = keep(code, hand);
        if (value < lowest) {
          lowest = value;
          worst = code;
        }
      }
      hands[declarer] &= ~(1 << worst);
    }
  }

  /// Wie gern der Alleinspieler die Karte behält.
  int keep(int code, int hand) {
    final rank = code % 5;
    final suit = hand & suitBits(code ~/ 5);
    if (contract.goal == ContractGoal.noTrick) {
      // Hohe Karten müssen weg, außer genug niedrige schützen sie.
      final below = countBits(suit & (1 << code) - 1);
      return 10 * (2 * below - rank);
    }
    if (contract.wholeSuit) {
      return countBits(suit) == 5 ? 1000 : rank;
    }
    // Karten der Farbe darüber, die andere haben könnten.
    final above = 4 - rank - countBits(suit >> code + 1);
    var keep = 10 * rank - 12 * above + 4 * countBits(suit);
    if (code ~/ 5 == trump) keep += 100;
    if (contract.melds &&
        (rank == 1 || rank == 2) &&
        suit & pairBits(code ~/ 5) == pairBits(code ~/ 5)) {
      keep += 60;
    }
    return keep;
  }

  /// Karten, die noch bei anderen sein können.
  int get _outside => allCardBits & ~gone & ~_mine;

  bool _isMaster(int code) =>
      (_outside & suitBits(code ~/ 5)) >> code + 1 << code + 1 == 0;

  int rule() => inTrick == 0 ? _lead() : _reply();

  int _lead() {
    final mine = _mine;
    final own = _side(toMove) == 0;
    if (_mustDuck) return _lowestLead(mine);
    if (contract.goal == ContractGoal.noTrick) return _lowestLead(mine);
    if (contract.melds) {
      for (final s in [trump, 0, 1, 2, 3]) {
        if (mine & pairBits(s) != pairBits(s)) continue;
        if (contract.goal == ContractGoal.quick && own) {
          final meld = s == trump ? 40 : 20;
          final left = seats.quickTricksWith(meld) - tricks[0];
          if (left < 0) continue;
          if (left == 0) {
            // Die letzte Gelegenheit: Das Paar muss sofort reichen.
            if (_quickEyes + meld < schnapsenGoal) continue;
            return s * 5 + 1;
          }
          // Vor dem Paar gehen sichere Stiche vor, solange es noch zählt.
          final top = highestBit(mine & suitBits(s));
          if (_isMaster(top) && top % 5 > 2) return top;
          final sure = _sureLead(mine & ~pairBits(s));
          if (sure >= 0) return sure;
          final king = s * 5 + 2;
          return _isMaster(king) ? king : s * 5 + 1;
        }
        return s * 5 + 1;
      }
    }
    // Trümpfe ziehen, solange andere welche haben.
    if (trump >= 0) {
      final trumps = mine & suitBits(trump);
      if (trumps != 0 &&
          own &&
          _outside & suitBits(trump) != 0 &&
          _isMaster(highestBit(trumps))) {
        return highestBit(trumps);
      }
    }
    final sure = _sureLead(mine);
    if (sure >= 0) return sure;
    if (contract.goal != ContractGoal.normal && own) return highestBit(mine);
    return _lowestLead(mine);
  }

  /// Die höchste Karte einer Farbe aus [cards], über der keine andere mehr
  /// ist, lange Farben zuerst; -1, wenn es keine gibt.
  int _sureLead(int cards) {
    var result = -1;
    var longest = 0;
    for (var s = 0; s < 4; s++) {
      final suit = cards & suitBits(s);
      if (suit == 0) continue;
      final top = highestBit(suit);
      final length = countBits(suit) + (s == trump ? 0 : 5);
      if (_isMaster(top) && length > longest) {
        longest = length;
        result = top;
      }
    }
    return result;
  }

  /// Die niedrigste Karte, bei Gleichstand aus der Farbe mit den meisten
  /// höheren Karten bei anderen. Trumpf nur zur Not.
  int _lowestLead(int cards) {
    var result = -1;
    var lowest = 1 << 20;
    for (var m = cards; m != 0; m &= m - 1) {
      final code = lowestBit(m);
      final above = countBits((_outside & suitBits(code ~/ 5)) >> code + 1);
      final cost = code % 5 * 10 - above + (code ~/ 5 == trump ? 100 : 0);
      if (cost < lowest) {
        lowest = cost;
        result = code;
      }
    }
    return result;
  }

  /// Was der Spieler am Zug legen darf.
  int get legal {
    final mine = _mine;
    if (inTrick == 0) return mine;
    final same = mine & suitBits(led ~/ 5);
    final trumps = trump < 0 ? 0 : mine & suitBits(trump);
    final overBest = -1 << best + 1;
    if (same != 0) {
      final higher = best ~/ 5 == led ~/ 5 ? same & overBest : 0;
      return higher != 0 ? higher : same;
    }
    if (trumps != 0) {
      final higher = best ~/ 5 == trump ? trumps & overBest : trumps;
      return higher != 0 ? higher : trumps;
    }
    return mine;
  }

  int _reply() {
    final legal = this.legal;
    if (legal & legal - 1 == 0) return lowestBit(legal);
    final last = inTrick == _trickSize - 1;
    final side = _side(toMove);
    if (_beats(lowestBit(legal)) &&
        legal & ~suitBits(lowestBit(legal) ~/ 5) == 0) {
      // Alle erlaubten Karten stechen.
      if (contract.goal == ContractGoal.noTrick) {
        // Der Alleinspieler wird hohe Karten los, wenn er schon stechen muss
        // und danach noch jemand kommt; sonst ist es egal.
        return lowestBit(legal);
      }
      if (last) {
        return legal & suitBits(led ~/ 5) != 0
            ? _mostEyes(legal)
            : lowestBit(legal);
      }
      final top = highestBit(legal);
      return _isMaster(top) ? top : lowestBit(legal);
    }
    if (_mustDuck || contract.goal == ContractGoal.noTrick) {
      // Der Alleinspieler wird die gefährlichsten Karten los, die Gegner
      // behalten ihre niedrigen, um ihn später hineinzuspielen. Der Partner
      // wirft hohe Karten weg, damit er später nicht stechen muss.
      return _mostRank(legal);
    }
    if (contract.goal == ContractGoal.normal &&
        side == _side(winner) &&
        (last || _isMaster(best))) {
      return _mostEyes(legal);
    }
    return _cheapest(legal);
  }

  int _mostEyes(int cards) {
    var result = -1;
    var most = -1;
    for (var m = cards; m != 0; m &= m - 1) {
      final code = lowestBit(m);
      final eyes = eyesByRank[code % 5] * 2 - (code ~/ 5 == trump ? 15 : 0);
      if (eyes > most || result < 0) {
        most = eyes;
        result = code;
      }
    }
    return result;
  }

  int _mostRank(int cards) {
    var result = lowestBit(cards);
    for (var m = cards; m != 0; m &= m - 1) {
      final code = lowestBit(m);
      if (code % 5 > result % 5) result = code;
    }
    return result;
  }

  int _cheapest(int cards) {
    var result = -1;
    var lowest = 1 << 20;
    for (var m = cards; m != 0; m &= m - 1) {
      final code = lowestBit(m);
      final suit = _mine & suitBits(code ~/ 5);
      var cost = code % 5 * 10 + (code ~/ 5 == trump ? 60 : 0);
      if (_isMaster(code)) cost += 40;
      // Der Schutz einer hohen Karte bleibt möglichst da.
      if (countBits(suit) == 2 && highestBit(suit) % 5 == 3) cost += 8;
      if (contract.melds &&
          (code % 5 == 1 || code % 5 == 2) &&
          suit & pairBits(code ~/ 5) == pairBits(code ~/ 5)) {
        cost += 30;
      }
      if (cost < lowest) {
        lowest = cost;
        result = code;
      }
    }
    return result;
  }
}
