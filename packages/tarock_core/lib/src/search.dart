import 'dart:math';

import 'package:card_core/card_core.dart';

import 'board.dart';
import 'cards.dart';
import 'moves.dart';
import 'result.dart';
import 'rules.dart';
import 'sim.dart';
import 'solver.dart';
import 'view.dart';

/// Verteilt die unbekannten Karten immer wieder zufällig und spielt jede
/// Möglichkeit mit Faustregeln zu Ende.
class TarockSearch implements MoveSearch<TarockMove> {
  TarockSearch(this.view, {required Random random, required this.deals})
      : _random = random {
    _options = _optionsOf(view);
    _sums = List.filled(_options.length, 0);
  }

  final TarockView view;
  final Random _random;

  /// So oft werden die Karten verteilt.
  final int deals;
  int _done = 0;

  late final List<_Option> _options;
  late final List<double> _sums;

  /// Liegt alles offen, wird jede Karte genau einmal nachgerechnet, in jedem
  /// Schritt eine: Das dauert länger als eine Verteilung auszuspielen.
  bool get _exact => view.board.open != null;

  @override
  bool get isDone =>
      _options.length < 2 || _done >= (_exact ? _options.length : deals);

  @override
  void step() {
    final deal = _Deal(view, _random);
    for (final (i, option) in _options.indexed) {
      if (!_exact || i == _done) _sums[i] += option.value(deal);
    }
    _done++;
  }

  @override
  TarockMove get best {
    var best = 0;
    for (var i = 1; i < _options.length; i++) {
      if (_sums[i] > _sums[best]) best = i;
    }
    return _options[best].move;
  }
}

/// Eine Möglichkeit und was sie bei einer bestimmten Verteilung bringt.
class _Option {
  const _Option(this.move, this.value);
  final TarockMove move;
  final double Function(_Deal deal) value;
}

/// Erst ab diesem erwarteten Gewinn bietet die KI, statt zu passen.
const double _courage = 0.3;

/// Spiele um Stiche gehen ganz oder gar nicht. Deshalb irrt sich die Schätzung
/// bei ihnen öfter, und sie müssen um diesen Teil ihres Werts besser aussehen.
const double _doubt = 0.6;

/// Mit so vielen Karten rechnet die KI ein offenes Spiel höchstens nach, beim
/// Bieten und beim Ausspielen.
const int _bidBudget = 4000;
const int _playBudget = 60000;

List<_Option> _optionsOf(TarockView view) {
  final me = view.seat;
  final board = view.board;
  final hand = view.hand;
  final contract = board.contract;
  switch (board.step) {
    case TarockStep.bid:
      return [
        for (final c in board.options)
          _Option(
            TarockMove.bid(c),
            c == null
                ? (_) => _courage
                : c.goal == null
                    ? (deal) => deal.playContract(c, me, hand)
                    : (deal) =>
                        deal.playContract(c, me, hand) - c.value * _doubt,
          ),
      ];
    case TarockStep.callKing:
      return [
        for (final suit in _callable(hand))
          _Option(
            TarockMove.callKing(suit),
            (deal) => deal.playContract(contract!, me, hand, called: suit),
          ),
      ];
    case TarockStep.takeTalon:
      return [
        for (final half in [0, 1])
          _Option(TarockMove.takeHalf(half), (deal) {
            final all = [...hand, ...board.halfOf(half)];
            final away = tarockLayAway(all, tarockHalf, board.called);
            return deal.playHand(contract!, me, board.calledKing, all, away,
                left: board.halfOf(1 - half));
          }),
        if (board.kingInTalon)
          _Option(
            const TarockMove.giveUp(),
            (_) => -3.0 * contract!.lostValue,
          ),
      ];
    case TarockStep.discard:
      return [
        for (final away
            in _layAways(hand, contract!.exchange, board.called).take(6))
          _Option(
            TarockMove.discard(away),
            (deal) => deal.playHand(contract, me, board.calledKing, hand, away,
                left: board.leftTalon),
          ),
      ];
    case TarockStep.play || TarockStep.done:
      final start = TarockSim.fromView(view);
      if (board.open != null) {
        final usual = start.choose();
        return [
          for (final c in view.legal)
            _Option(
              TarockMove.play(c),
              (deal) => deal.playOpen(start, c) + (c.id == usual ? 0.01 : 0),
            ),
        ];
      }
      return [
        for (final c in view.legal)
          _Option(TarockMove.play(c), (deal) => deal.playCard(start, c)),
      ];
  }
}

/// Könige, die zu rufen sich lohnen kann: nur fremde, außer man hat alle.
List<Suit> _callable(List<TarockCard> hand) {
  const suits = [Suit.spades, Suit.hearts, Suit.clubs, Suit.diamonds];
  final missing = [
    for (final s in suits)
      if (!hand.contains(tarockCard(s, 8))) s,
  ];
  return missing.isEmpty ? suits : missing;
}

/// Der König, den man nach Faustregel ruft: in der kürzesten Farbe.
Suit _usualCall(List<TarockCard> hand) {
  int length(Suit s) => hand.where((c) => c.suit == s).length;
  return _callable(hand).reduce((a, b) => length(b) < length(a) ? b : a);
}

/// Die Karten, die man nach Faustregel verlegt.
List<TarockCard> tarockLayAway(
  List<TarockCard> hand,
  int count,
  Suit? called,
) =>
    _layAways(hand, count, called).first;

/// Was man verlegen kann, das Beste zuerst: hohe Karten in Sicherheit bringen
/// und Farben loswerden.
List<List<TarockCard>> _layAways(
  List<TarockCard> hand,
  int count,
  Suit? called,
) {
  final plain = [
    for (final c in hand)
      if (!c.isTarock && !c.isKing) c,
  ];
  if (plain.length <= count) {
    // Zu wenig Farbkarten: Dazu kommen die kleinsten Tarock.
    final low = tarockSorted(hand.where((c) => c.isTarock && !c.isTrull));
    return [
      [...plain, ...low.take(count - plain.length)],
    ];
  }
  final lengths = <Suit, int>{};
  for (final c in hand) {
    lengths[c.suit] = (lengths[c.suit] ?? 0) + 1;
  }
  double value(List<TarockCard> away) {
    var sum = 0.0;
    final left = Map.of(lengths);
    for (final c in away) {
      // Mit dem König daneben ist auch eine Dame sicher.
      final guarded = hand.contains(tarockCard(c.suit, 8));
      sum += (c.points - 1) * (guarded ? 0.6 : 1);
      left[c.suit] = left[c.suit]! - 1;
    }
    for (final MapEntry(key: suit, value: n) in left.entries) {
      if (suit == Suit.none || lengths[suit] == n) continue;
      if (n == 0) sum += suit == called ? 1 : 2.5;
    }
    return sum;
  }

  final all = <(double, List<TarockCard>)>[];
  final chosen = <TarockCard>[];
  void choose(int from) {
    if (chosen.length == count) {
      all.add((value(chosen), List.of(chosen)));
      return;
    }
    for (var i = from; i <= plain.length - (count - chosen.length); i++) {
      chosen.add(plain[i]);
      choose(i + 1);
      chosen.removeLast();
    }
  }

  choose(0);
  all.sort((a, b) => b.$1.compareTo(a.$1));
  return [for (final (_, cards) in all) cards];
}

/// Eine mögliche Verteilung der Karten, die [view] nicht sieht.
class _Deal {
  _Deal(this.view, Random random) {
    final board = view.board;
    final playing = board.step == TarockStep.play;
    final sim = playing ? TarockSim.fromView(view) : null;
    final known = {
      ...view.hand,
      ...board.talon,
      ...view.discards,
      for (final t in board.tricks)
        for (final (_, card) in t.cards) card,
      for (final t in board.trick) t.card,
      for (final h in board.open ?? const <List<TarockCard>>[]) ...h,
    };
    final unknown = [
      for (final c in tarockDeck)
        if (!known.contains(c)) c,
    ];
    final room = [
      for (var p = 0; p < tarockPlayers; p++)
        p == view.seat
            ? 0
            : tarockTricks -
                board.tricks.length -
                (board.trick.any((t) => t.player == p) ? 1 : 0),
    ];
    // Der Rest liegt verdeckt: der Talon oder was der Spieler verlegt hat.
    final away = unknown.length - room.fold<int>(0, (a, b) => a + b);
    // Verdeckt verlegt werden nur kleine Farbkarten.
    final laidAway = playing && board.contract!.exchange > 0;
    bool fits(TarockCard c, int place) => place == tarockPlayers
        ? !laidAway || !c.isTarock && !c.isKing
        : sim == null || !sim.isVoid(place, c.id);

    // Liegt alles offen, ist nur der Talon unbekannt.
    if (board.open case final open?) {
      hands = [
        for (final (p, h) in open.indexed) p == view.seat ? [] : h,
      ];
      hidden = unknown;
      return;
    }
    for (var attempt = 0; attempt < 30; attempt++) {
      final left = [...room, away];
      hands = List.generate(tarockPlayers, (_) => []);
      hidden = [];
      unknown.shuffle(random);
      // Zuerst Karten, für die es wenige Plätze gibt.
      final order = [
        for (final c in unknown)
          (
            [
              for (var i = 0; i < left.length; i++)
                if (left[i] > 0 && fits(c, i)) i,
            ],
            c,
          ),
      ]..sort((a, b) => a.$1.length - b.$1.length);
      var complete = true;
      for (final (places, card) in order) {
        var total = 0;
        for (final i in places) {
          total += left[i];
        }
        if (total == 0) {
          complete = false;
          break;
        }
        var pick = random.nextInt(total);
        for (final i in places) {
          pick -= left[i];
          if (pick >= 0) continue;
          left[i]--;
          (i == tarockPlayers ? hidden : hands[i]).add(card);
          break;
        }
      }
      if (complete) return;
    }
    // Passt es nie, gelten die Farben als unbekannt.
    final left = [...room, away];
    hands = List.generate(tarockPlayers, (_) => []);
    hidden = [];
    for (final card in unknown) {
      final i = left.indexWhere((n) => n > 0);
      left[i]--;
      (i == tarockPlayers ? hidden : hands[i]).add(card);
    }
  }

  final TarockView view;

  /// Die Karten der anderen; die eigene Hand ist leer.
  late List<List<TarockCard>> hands;

  /// Talon oder verdeckt verlegte Karten.
  late List<TarockCard> hidden;

  /// Spielt [contract] von [declarer] mit der [hand] vor dem Talon.
  double playContract(
    TarockContract contract,
    int declarer,
    List<TarockCard> hand, {
    Suit? called,
  }) {
    final suit = contract.calls ? called ?? _usualCall(hand) : null;
    final king = suit == null ? null : tarockCard(suit, 8);
    if (contract.exchange == 0) {
      return playHand(contract, declarer, king, hand, const [], left: hidden);
    }
    if (contract.exchange == tarockTalon) {
      final all = [...hand, ...hidden];
      return playHand(
          contract, declarer, king, all, tarockLayAway(all, tarockTalon, null));
    }
    final halves = [
      hidden.sublist(0, tarockHalf),
      hidden.sublist(tarockHalf),
    ];
    final take = _worth(halves[1]) > _worth(halves[0]) ? 1 : 0;
    final all = [...hand, ...halves[take]];
    return playHand(
        contract, declarer, king, all, tarockLayAway(all, tarockHalf, suit),
        left: halves[1 - take]);
  }

  /// Was drei Karten aus dem Talon ungefähr wert sind.
  static double _worth(List<TarockCard> cards) => cards.fold(0.0,
      (sum, c) => sum + c.points + (c.isTarock ? 1.5 + c.strength / 10 : 0));

  /// Spielt von Anfang an, wenn der Spieler von [hand] die Karten [away]
  /// verlegt und [left] im Talon bleibt.
  double playHand(
    TarockContract contract,
    int declarer,
    TarockCard? king,
    List<TarockCard> hand,
    List<TarockCard> away, {
    List<TarockCard> left = const [],
  }) {
    final sim = TarockSim(
      contract: contract,
      declarer: declarer,
      toMove: contract.declarerLeads ? declarer : view.board.forehand,
      called: king?.id ?? -1,
    );
    for (final c in hand) {
      if (!away.contains(c)) sim.give(declarer, c.id);
    }
    _giveOthers(sim);
    if (contract.open) {
      // Den ersten Stich spielen alle noch verdeckt.
      while (sim.tricksDone == 0) {
        sim.play(sim.choose());
      }
      if (TarockSolver(sim, budget: _bidBudget).solve() case final wins?) {
        return _openValue(contract, declarer, wins);
      }
    }
    return _finish(sim, left, away);
  }

  /// Was ein offenes Spiel bringt, das der Spieler gewinnt oder verliert.
  double _openValue(TarockContract contract, int declarer, bool wins) =>
      (view.seat == declarer ? 3.0 : -1.0) *
      (wins ? contract.value : -contract.lostValue);

  /// Wie [playCard], wenn alle Karten offen liegen. Ohne sicheres Ergebnis
  /// zählt halb, wie es nach Faustregeln ausgeht.
  double playOpen(TarockSim start, TarockCard card) {
    final sim = start.copy();
    _giveOthers(sim);
    sim.play(card.id);
    return switch (TarockSolver(sim, budget: _playBudget).solve()) {
      final wins? => _openValue(sim.contract, sim.declarer, wins),
      null => _finish(sim, hidden, const []) / 2,
    };
  }

  /// Spielt ab [start] weiter, nachdem der Spieler am Zug [card] gelegt hat.
  double playCard(TarockSim start, TarockCard card) {
    final sim = start.copy();
    _giveOthers(sim);
    sim.play(card.id);
    final board = view.board;
    final laidAway = board.contract!.exchange > 0;
    return _finish(
      sim,
      laidAway ? board.leftTalon : hidden,
      laidAway ? [...view.discards, ...hidden] : const [],
    );
  }

  void _giveOthers(TarockSim sim) {
    for (var p = 0; p < tarockPlayers; p++) {
      for (final c in hands[p]) {
        sim.give(p, c.id);
      }
    }
  }

  double _finish(
    TarockSim sim,
    List<TarockCard> talon,
    List<TarockCard> discards,
  ) {
    final me = view.seat;
    int? partner;
    final king = sim.called < 0 ? null : tarockDeck[sim.called];
    if (king != null) {
      partner = sim.shownPartner >= 0 ? sim.shownPartner : null;
      for (var p = 0; p < tarockPlayers; p++) {
        if (p != sim.declarer && sim.holds(p, sim.called)) partner = p;
      }
    }
    while (!sim.isOver) {
      sim.play(sim.choose());
    }
    if (!sim.contract.hasDeclarer) {
      final result = countTrischaken(
        forehand: sim.declarer,
        tricks: sim.tricks,
        talon: talon,
      );
      return result.points[me] - result.thirds[me] * 0.005;
    }
    final result = countTarock(
      contract: sim.contract,
      declarer: sim.declarer,
      partner: partner,
      calledKing: king,
      tricks: sim.tricks,
      talon: talon,
      discards: discards,
    );
    if (sim.contract.goal != null) return result.points[me].toDouble();
    // Ein klarer Sieg ist etwas besser als ein knapper, denn die anderen
    // spielen vielleicht geschickter.
    return result.points[me] +
        (result.attacks(me) ? 1 : -1) *
            (result.sideThirds - tarockNeeded) *
            0.01;
  }
}
