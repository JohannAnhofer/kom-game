import 'dart:math';

import 'package:card_core/card_core.dart';

import 'bits.dart';
import 'contract.dart';
import 'contract_board.dart';
import 'contract_bots.dart';
import 'contract_match.dart';
import 'rules.dart';

/// Die schrittweise Suche hinter [ContractBot]: verteilt die unbekannten
/// Karten zufällig und spielt jeden möglichen Zug mit Faustregeln zu Ende.
class ContractSearch {
  ContractSearch(this.view, this.bot, this._random) {
    final board = view.board;
    switch (board.step) {
      case ContractStep.nameTrump:
        _fixed = ContractMove.trump(_bestTrump());
      case ContractStep.bid:
        final options = contractBiddable(board, view.seat, view.hand);
        if (options.isEmpty) {
          _fixed = const ContractMove.bid();
        } else {
          _options = [
            const ContractMove.bid(),
            for (final c in options) ContractMove.bid(c),
          ];
        }
      case ContractStep.discard:
        final cards = contractDiscardable(board, view.hand);
        _options = [
          for (final (i, a) in cards.indexed)
            for (final b in cards.skip(i + 1)) ContractMove.discard([a, b]),
          for (final c in contractBiddable(board, view.seat, view.hand))
            ContractMove.bid(c),
        ];
      case ContractStep.kontra:
        _options = const [
          ContractMove.kontra(said: false),
          ContractMove.kontra(said: true),
        ];
      case ContractStep.play:
        final legal = view.legal;
        if (view.canProve66()) {
          _fixed = ContractMove.claim();
        } else if (legal.length == 1) {
          _fixed = ContractMove.play(legal.single);
        } else if (_random.nextDouble() < bot.sloppy) {
          _fixed = ContractMove.play(legal[_random.nextInt(legal.length)]);
        } else {
          final sim = _startOfPlay();
          final solid = schnapsenDeck[sim.decode(sim.rule())];
          if (bot.playDeals == 0) _fixed = ContractMove.play(solid);
          // Die Faustregel steht vorn und gewinnt bei Gleichstand.
          _options = [
            ContractMove.play(solid),
            for (final c in legal)
              if (c != solid) ContractMove.play(c),
          ];
        }
      case ContractStep.done:
        throw StateError('Die Runde ist vorbei');
    }
    _totals = List.filled(_options.length, 0);
    _noteCards();
  }

  final ContractView view;
  final ContractBot bot;
  final Random _random;

  ContractMove? _fixed;
  List<ContractMove> _options = const [];
  late final List<double> _totals;
  int _done = 0;

  /// Karten, die für diesen Platz irgendwo verdeckt sind.
  final List<int> _unseen = [];

  /// Antworten der anderen: wer, die Karten davor, die gelegte Karte.
  final List<(int, List<Card>, Card)> _replies = [];

  int get _deals => switch (view.board.step) {
        ContractStep.play => bot.playDeals,
        // Hier ist jede Verteilung schon mehrfach geprüft.
        ContractStep.kontra => min(60, bot.bidDeals),
        _ => bot.bidDeals,
      };

  bool get isDone => _fixed != null || _done >= _deals;

  ContractMove get best {
    final move = _best;
    // Die leichte Stufe vergisst das Melden oft.
    return bot.sloppy > 0 && _random.nextBool() ? _forget(move) : _claim(move);
  }

  ContractMove _claim(ContractMove move) =>
      move.action == ContractAction.play ? view.claiming(move) : move;

  /// Spielt weiter, statt 66 zu melden.
  ContractMove _forget(ContractMove move) => move.action == ContractAction.claim
      ? ContractMove.play(view.legal[_random.nextInt(view.legal.length)])
      : move;

  ContractMove get _best {
    if (_fixed case final move?) return move;
    var top = 0;
    // „Weiter“ und die Faustregel stehen vorn und brauchen einen klaren Grund.
    final lead = switch (view.board.step) {
      ContractStep.bid => bot.caution,
      ContractStep.kontra => bot.kontraFrom,
      ContractStep.play => 0.03 * max(3, view.board.contract.points),
      _ => 0.0,
    };
    for (var i = 1; i < _totals.length; i++) {
      // Auch Erhöhen muss klar besser sein als das beste Ablegen.
      final raises = view.board.step == ContractStep.discard &&
          _options[i].call != null &&
          _options[top].call == null;
      final needed = raises
          ? bot.caution * _done
          : top == 0
              ? lead * _done
              : 0;
      if (_totals[i] > _totals[top] + needed) top = i;
    }
    return _options[top];
  }

  void _noteCards() {
    var seen = 0;
    for (final c in view.dealt) {
      seen |= 1 << c.id;
    }
    final before = <Card>[];
    final board = view.board;
    for (final e in view.events) {
      switch (e) {
        case ContractTalonTaken(:final cards?):
          for (final c in cards) {
            seen |= 1 << c.id;
          }
        case ContractPlayed(:final player, :final card):
          seen |= 1 << card.id;
          if (player != view.seat && before.isNotEmpty) {
            _replies.add((player, [...before], card));
          }
          before.add(card);
        case ContractTrickWon():
          before.clear();
        case ContractTrumpNamed(:final player, :final turned?):
          if (player != view.seat) _turned = turned.id;
        default:
          break;
      }
    }
    for (var code = 0; code < 20; code++) {
      if (seen >> code & 1 == 0) _unseen.add(code);
    }
    if (_turned case final code?) {
      // Die aufgeschlagene Karte steckt beim Rufer, außer er konnte sie
      // ablegen oder hat sie schon gespielt.
      if (!_unseen.contains(code) ||
          view.seats.talonSize > 0 &&
              !board.call.fromHand &&
              board.declarer == board.caller) {
        _turned = null;
      }
    }
  }

  int? _turned;

  int get _players => view.seats.players;

  /// Die beste Trumpffarbe unter den ersten drei Karten.
  Card _bestTrump() {
    int worth(Suit suit) {
      final same = view.hand.where((c) => c.suit == suit).toList();
      final pair = same.any((c) => same.contains(schnapsenMate(c)));
      return same.fold(0, (sum, c) => sum + 10 + schnapsenEyes(c.rank)) +
          (pair ? 20 : 0);
    }

    return view.hand.reduce((a, b) => worth(b.suit) > worth(a.suit) ? b : a);
  }

  bool _plausible(List<int> hands) {
    final held = [
      for (final mask in hands)
        [
          for (final c in schnapsenDeck)
            if (mask >> c.id & 1 == 1) c,
        ],
    ];
    final board = view.board;
    for (final (player, trick, card) in _replies.reversed) {
      held[player].add(card);
      final legal = board.contract.legal(held[player], trick, board.trump);
      if (!legal.contains(card)) return false;
    }
    return true;
  }

  /// Verteilt die unbekannten Karten auf die Hände der anderen; übrig bleibt,
  /// was im Talon liegt oder abgelegt ist.
  (List<int>, List<int>) _deal(List<int> sizes) {
    final own = view.hand.fold(0, (mask, c) => mask | 1 << c.id);
    late List<int> hands;
    late List<int> rest;
    for (var attempt = 0; attempt < 40; attempt++) {
      final pool = [
        for (final c in _unseen)
          if (c != _turned) c,
      ]..shuffle(_random);
      hands = List.filled(_players, 0);
      hands[view.seat] = own;
      if (_turned case final code?) hands[view.caller] |= 1 << code;
      var i = 0;
      for (var p = 0; p < _players; p++) {
        if (p == view.seat) continue;
        while (countBits(hands[p]) < sizes[p]) {
          hands[p] |= 1 << pool[i++];
        }
      }
      rest = pool.sublist(i);
      if (_replies.isEmpty || _plausible(hands)) break;
    }
    return (hands, rest);
  }

  _Sim _startOfPlay() {
    final board = view.board;
    final sim = _Sim(
      view.seats,
      board.contract,
      board.calledSuit!,
      board.declarer,
      bonus: board.call.bonus,
    )..toMove = view.seat;
    for (final e in view.events) {
      if (e is ContractPlayed) sim.gone |= 1 << sim.encode(e.card.id);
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
    sim.setHand(view.seat, view.hand.fold(0, (m, c) => m | 1 << c.id));
    return sim;
  }

  /// Spielt eine zufällige Kartenverteilung mit jedem Zug durch.
  void step() {
    if (isDone) return;
    switch (view.board.step) {
      case ContractStep.bid:
        _stepBid();
      case ContractStep.discard:
        _stepDiscard();
      case ContractStep.kontra:
        _stepKontra();
      case ContractStep.play:
        _stepPlay();
      case ContractStep.nameTrump || ContractStep.done:
        break;
    }
    _done++;
  }

  double _value(_Sim sim) {
    final points = sim.finish();
    if (view.seats.together(view.seat, sim.declarer)) return points.toDouble();
    // Gegenüber dem Schnitt am Tisch wiegt eine Runde zu dritt für den
    // Alleinspieler doppelt so viel wie für jeden seiner Gegner.
    return view.seats.pairs ? -points.toDouble() : -points / 2;
  }

  void _stepBid() {
    final board = view.board;
    final (hands, talon) = _deal(
      List.filled(_players, view.seats.handSize),
    );
    for (final (i, move) in _options.indexed) {
      final call = move.call ?? board.call;
      final declarer = move.call == null ? board.declarer : view.seat;
      _totals[i] += _value(_begin(call, declarer, hands, talon));
    }
  }

  /// Wie viel die Runde im Verhältnis zu ihrem Wert bringt. Spritzen lohnt
  /// sich, wenn das deutlich über null liegt.
  void _stepKontra() {
    final board = view.board;
    final seats = view.seats;
    final declarer = board.declarer;
    final extra = board.call.fromHand ? 0 : seats.talonSize;
    _Sim? chosen;
    var strongest = -1;
    // Wer angesagt hat, hatte einen Grund: Seine Karten müssen das Spiel auch
    // aus seiner Sicht hergeben.
    final guess = view.seat != declarer && board.call != Contract.normal.plain;
    for (var i = 0; i < (guess ? 24 : 1) && strongest < _checks - 1; i++) {
      final (hands, _) = _deal([
        for (var p = 0; p < seats.players; p++)
          seats.handSize + (p == declarer && p != view.seat ? extra : 0),
      ]);
      final sim = _beginCurrent();
      for (var p = 0; p < seats.players; p++) {
        sim.setHand(p, hands[p]);
      }
      if (view.seat != declarer && extra > 0) sim.exchange(0);
      final strength = guess ? _promise(sim) : 0;
      if (strength > strongest) {
        strongest = strength;
        chosen = sim;
      }
    }
    if (guess && strongest < _checks - 1) {
      // Gegen die eigenen Karten bleibt ihm kein brauchbares Blatt, das sich
      // leicht finden lässt. Er wird trotzdem eines haben.
      _totals[1] -= 1;
      return;
    }
    final worth = max(1.5, board.contract.points.toDouble()) + board.call.bonus;
    final points = chosen!.finish() / worth;
    _totals[1] += seats.together(view.seat, declarer) ? points : -points;
  }

  static const _checks = 5;

  /// Wie oft die Hand des Alleinspielers aus [sim] bei [_checks] zufälligen
  /// Verteilungen der übrigen Karten gewinnt.
  int _promise(_Sim sim) {
    final declarer = sim.declarer;
    final others = [
      for (var code = 0; code < 20; code++)
        if (sim.hands[declarer] >> code & 1 == 0) code,
    ];
    var won = 0;
    for (var i = 0; i < _checks; i++) {
      others.shuffle(_random);
      final trial = _Sim.copy(sim);
      var next = 0;
      for (var p = 0; p < _players; p++) {
        if (p == declarer) continue;
        trial.hands[p] = 0;
        for (var n = 0; n < view.seats.handSize; n++) {
          trial.hands[p] |= 1 << others[next++];
        }
      }
      if (trial.finish() > 0) won++;
    }
    return won;
  }

  /// Das laufende Spiel vor dem ersten Stich, noch ohne Karten.
  _Sim _beginCurrent() {
    final board = view.board;
    return _Sim(
      view.seats,
      board.contract,
      board.calledSuit!,
      board.declarer,
      bonus: board.call.bonus,
    )..toMove = board.contract.trumps ? board.caller : board.declarer;
  }

  void _stepDiscard() {
    final (hands, _) = _deal([
      for (var p = 0; p < _players; p++)
        p == view.seat ? 0 : view.seats.handSize,
    ]);
    for (final (i, move) in _options.indexed) {
      if (move.call case final call?) {
        // Was nach dem Erhöhen wegkommt, entscheidet hier die Faustregel.
        _totals[i] += _value(_begin(call, view.seat, hands, const []));
        continue;
      }
      final mine =
          move.cards.fold(hands[view.seat], (mask, c) => mask & ~(1 << c.id));
      final sim = _beginCurrent();
      for (var p = 0; p < _players; p++) {
        sim.setHand(p, p == view.seat ? mine : hands[p]);
      }
      _totals[i] += _value(sim);
    }
  }

  void _stepPlay() {
    final sizes = List.filled(_players, 0);
    for (var p = 0; p < _players; p++) {
      final played =
          view.events.where((e) => e is ContractPlayed && e.player == p);
      sizes[p] = view.seats.handSize - played.length;
    }
    // Die abgelegten Karten des Alleinspielers bleiben im Rest.
    final (hands, _) = _deal(sizes);
    final start = _startOfPlay();
    for (var p = 0; p < _players; p++) {
      start.setHand(p, hands[p]);
    }
    for (final (i, move) in _options.indexed) {
      final sim = _Sim.copy(start)..play(start.encode(move.cards.single.id));
      _totals[i] += _value(sim);
    }
  }

  _Sim _begin(
    ContractCall call,
    int declarer,
    List<int> hands,
    List<int> talon,
  ) {
    final sim = _Sim(
      view.seats,
      call.contract,
      view.board.calledSuit!,
      declarer,
      bonus: call.bonus,
    )..toMove = call.contract.trumps ? view.board.caller : declarer;
    for (var p = 0; p < _players; p++) {
      sim.setHand(p, hands[p]);
    }
    if (!call.fromHand) {
      sim.exchange(talon.fold(0, (mask, c) => mask | 1 << c));
    }
    return sim;
  }
}

/// Kompakter Spielstand. Wer 66 Augen hat, meldet sich hier sofort. Beim Zehnergang sind die Karten umgerechnet, damit
/// eine höhere Zahl immer die stärkere Karte ist.
class _Sim {
  _Sim(
    this.seats,
    this.contract,
    this.calledSuit,
    this.declarer, {
    this.bonus = 0,
  })  : trump = contract.trumps ? calledSuit.index : -1,
        partner = seats.pairs ? declarer ^ 2 : -1,
        hands = List.filled(seats.players, 0);

  _Sim.copy(_Sim o)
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
        final keep = _keep(code, hand);
        if (keep < lowest) {
          lowest = keep;
          worst = code;
        }
      }
      hands[declarer] &= ~(1 << worst);
    }
  }

  /// Wie gern der Alleinspieler die Karte behält.
  int _keep(int code, int hand) {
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

  int get _legal {
    final mine = _mine;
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
    final legal = _legal;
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
