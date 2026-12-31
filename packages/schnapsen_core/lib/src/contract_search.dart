import 'dart:math';

import 'package:card_core/card_core.dart';

import 'bits.dart';
import 'contract.dart';
import 'contract_board.dart';
import 'contract_bots.dart';
import 'contract_match.dart';
import 'contract_sim.dart';
import 'rules.dart';

/// Die schrittweise Suche hinter [ContractBot]: verteilt die unbekannten
/// Karten zufällig und spielt jeden möglichen Zug mit Faustregeln zu Ende.
class ContractSearch implements MoveSearch<ContractMove> {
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
        // Bei Gleichstand gewinnt das erste Paar: Was am ehesten wegkann, steht
        // vorn, damit die hohen Karten einer sicheren Farbe bleiben.
        final sim = _beginCurrent();
        final hand = view.hand.fold(0, (m, c) => m | 1 << sim.encode(c.id));
        int keep(Card c) => sim.keep(sim.encode(c.id), hand);
        final cards = contractDiscardable(board, view.hand)
          ..sort((a, b) => keep(a) - keep(b));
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
        } else if (bot.sloppy == 0 && view.isSafe) {
          _fixed = const ContractMove.layDown();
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

  @override
  bool get isDone => _fixed != null || _done >= _deals;

  @override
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

  ContractSim _startOfPlay() => ContractSim.at(view.board)
    ..setHand(view.seat, view.hand.fold(0, (m, c) => m | 1 << c.id));

  /// Spielt eine zufällige Kartenverteilung mit jedem Zug durch.
  @override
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

  double _value(ContractSim sim) {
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
    ContractSim? chosen;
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
  int _promise(ContractSim sim) {
    final declarer = sim.declarer;
    final others = [
      for (var code = 0; code < 20; code++)
        if (sim.hands[declarer] >> code & 1 == 0) code,
    ];
    var won = 0;
    for (var i = 0; i < _checks; i++) {
      others.shuffle(_random);
      final trial = ContractSim.copy(sim);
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
  ContractSim _beginCurrent() {
    final board = view.board;
    return ContractSim(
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
      final sim = ContractSim.copy(start)
        ..play(start.encode(move.cards.single.id));
      _totals[i] += _value(sim);
    }
  }

  ContractSim _begin(
    ContractCall call,
    int declarer,
    List<int> hands,
    List<int> talon,
  ) {
    final sim = ContractSim(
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
