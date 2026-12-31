import 'dart:math';

import 'package:card_core/card_core.dart';

import 'abilities.dart';
import 'bots.dart';
import 'krone_net.dart';
import 'krone_outlook.dart';
import 'moves.dart';
import 'question.dart';
import 'rules.dart';

/// Stufe „Schwer“: probiert jeden Zug an zufälligen Verteilungen der fremden
/// Karten aus.
///
/// Der Zug und was er sofort bewirkt laufen dabei nach den echten Regeln. Wie
/// gut der Stand danach ist, schätzt [KroneNet]. Der Bot kennt nur, was in
/// [KroneView] steht: Was er nicht gesehen hat, mischt [KroneView.sketch] neu.
class KroneHardBot extends KroneBot with SearchingBot<KroneView, KroneMove> {
  KroneHardBot({Random? random, this.deals = KroneSearch.defaultDeals})
      : _random = random ?? Random();

  final Random _random;

  /// Wie viele Verteilungen je Zug höchstens ausprobiert werden.
  final int deals;

  @override
  bool get looksAhead => true;

  @override
  KroneSearch search(KroneView view, {Random? random}) =>
      KroneSearch(view, random: random ?? _random, deals: deals);
}

/// Die schrittweise Suche hinter [KroneHardBot].
///
/// Jeder [step] probiert einen Zug an einer Verteilung aus. So kann die
/// Oberfläche zwischendurch zeichnen oder die Suche nach einer Zeitgrenze mit
/// [best] beenden.
class KroneSearch implements MoveSearch<KroneMove> {
  /// Die [view] braucht einen [KroneView.sketch].
  KroneSearch(this.view, {Random? random, this.deals = defaultDeals})
      : _random = random ?? Random() {
    _candidates.add(_solid);
    for (final move in _options()) {
      if (!_isSame(move, _solid.move)) _candidates.add(_Candidate(move));
    }
    _seed = _random.nextInt(_seeds);
  }

  static const defaultDeals = 24;

  /// Ab welchem Vorteil (in Punkten je Runde) die Suche von der Faustregel
  /// abweicht.
  static const _margin = 0.1;

  /// So viele Züge und Antworten sieht sie sich höchstens an.
  static const _mostPlays = 14;
  static const _mostAnswers = 18;

  /// Nach so vielen Verteilungen bleibt die bessere Hälfte übrig, und nach so
  /// vielen die besten vier.
  static const _firstCut = 4;
  static const _secondCut = 10;

  static const _seeds = 1 << 31;

  static final _rule = KroneMediumBot();

  final KroneView view;
  final int deals;
  final Random _random;

  /// Der Zug nach Faustregel, wie bei „Mittel“.
  late final _solid = _Candidate(_rule.chooseMove(view));
  final List<_Candidate> _candidates = [];

  /// Die laufende Verteilung und was die ersten Züge an ihr wert sind.
  late int _seed;
  final List<double> _values = [];
  int _dealsDone = 0;

  /// So viele Verteilungen ließen sich nicht zu Ende spielen.
  int failed = 0;

  @override
  bool get isDone => _candidates.length <= 1 || _dealsDone + failed >= deals;

  /// Der bisher beste Zug.
  @override
  KroneMove get best {
    if (_dealsDone == 0) return _solid.move;
    final top = _ranked().first;
    final gain = (top.total - _solid.total) / _dealsDone;
    return (gain >= _margin ? top : _solid).move;
  }

  List<_Candidate> _ranked() =>
      [..._candidates]..sort((a, b) => b.total.compareTo(a.total));

  @override
  void step() {
    if (isDone) return;
    try {
      _values.add(_tryOut(_candidates[_values.length].move));
    } on Error {
      // Mitten in einer Frage steht manchmal schon fest, wer eine Karte hat,
      // die hier jemand anderes bekam. Diese Verteilung passt dann nicht.
      failed++;
      _nextDeal();
      return;
    }
    if (_values.length < _candidates.length) return;
    for (final (i, c) in _candidates.indexed) {
      c.total += _values[i];
    }
    _dealsDone++;
    _nextDeal();
    if (_dealsDone == _firstCut) _keepBest((_candidates.length + 1) ~/ 2);
    if (_dealsDone == _secondCut) _keepBest(4);
  }

  void _nextDeal() {
    _values.clear();
    _seed = _random.nextInt(_seeds);
  }

  void _keepBest(int count) {
    if (_candidates.length <= count) return;
    final best = _ranked().take(count).toList();
    if (!best.contains(_solid)) best.add(_solid);
    _candidates
      ..clear()
      ..addAll(best);
  }

  /// So viele Punkte bringt [move] an der laufenden Verteilung ungefähr.
  double _tryOut(KroneMove move) {
    final sketch = view.sketch!;
    final me = sketch.viewer;
    final round = sketch.draw(_seed);
    move.tryOn(round, me);
    // Bis das nächste Mal jemand legt, entscheiden alle nach Faustregeln.
    while (round.question != null) {
      final p = round.toMove!;
      _rule.chooseMove(KroneView.ofRound(round, p)).tryOn(round, p);
    }
    final place = round.finishOrder.indexOf(me);
    if (place >= 0) return kronePlaceValue(place, round.playerCount);
    // Er hat keine Karten mehr und wartet nur noch eine Sperre ab.
    if (!round.isPlaying(me)) {
      return kronePlaceValue(round.finishOrder.length, round.playerCount);
    }
    return KroneNet.learned.estimate(KroneOutlook(round, me));
  }

  static bool _isSame(KroneMove a, KroneMove b) => switch ((a, b)) {
        (KronePass(), KronePass()) => true,
        (final KronePlay a, final KronePlay b) => a.means(b) &&
            a.cards.length == b.cards.length &&
            a.cards.every(b.cards.contains),
        (KroneGiveAlms(rank: final a), KroneGiveAlms(rank: final b)) => a == b,
        (KroneAnswer(choices: final a), KroneAnswer(choices: final b)) =>
          a.join(',') == b.join(','),
        _ => false,
      };

  /// Züge, die einen Versuch wert sind.
  List<KroneMove> _options() {
    if (view.awaitsAlms) {
      return [
        for (final rank in {
          for (final c in view.hand)
            if (!kronePurelyNegative(c)) c.rank,
        })
          KroneGiveAlms(rank),
      ];
    }
    if (view.question case final question?) return _answers(question);
    return _plays();
  }

  List<KroneMove> _plays() {
    final situation = view.situation;
    final sizes = <Rank, int>{};
    for (final c in view.hand) {
      sizes[c.rank] = (sizes[c.rank] ?? 0) + 1;
    }
    bool breaks(KronePlay play) => play.cards.any(
          (c) =>
              play.cards.where((o) => o.rank == c.rank).length < sizes[c.rank]!,
        );
    // Je kleiner, desto eher lohnt es sich.
    int cost(KronePlay play) =>
        play.rank.index * 4 -
        3 * play.cards.length +
        (breaks(play) ? 12 : 0) +
        play.items.length * 12 +
        (play.sense == null ? 0 : 40);
    final sorted = [for (final play in view.plays) (cost(play), play)]
      ..sort((a, b) => a.$1.compareTo(b.$1));
    // Von Zügen, die dasselbe bedeuten, reicht einer.
    final kinds = <String, KronePlay>{};
    for (final (_, play) in sorted) {
      if (kinds.length >= _mostPlays) break;
      final key = [
        play.rank.index,
        play.size,
        play.copied?.id,
        play.mimicked?.id,
        for (final c in play.cards)
          (c.rank.index, situation.abilityOf(c)?.index),
      ].join(',');
      kinds[key] ??= play;
    }
    return [
      if (situation.toBeat != null && !situation.mustBeat) const KronePass(),
      ...kinds.values,
    ];
  }

  /// Gar nichts, einzelne Möglichkeiten und einige zufällige Antworten.
  List<KroneMove> _answers(KroneQuestion question) {
    final result = <String, KroneAnswer>{};
    void add(List<int> choices) {
      if (result.length < _mostAnswers && question.allows(choices)) {
        result[choices.join(',')] ??= KroneAnswer(choices);
      }
    }

    add(const []);
    if (question.ask == KroneAsk.play) {
      ([...question.sets]..shuffle(_random)).forEach(add);
    } else {
      final count = switch (question.ask) {
        KroneAsk.player => question.players.length,
        KroneAsk.option => question.options.length,
        _ => question.cards.length,
      };
      final single = [for (var i = 0; i < count; i++) i]..shuffle(_random);
      for (final i in single.take(_mostAnswers * 2 ~/ 3)) {
        add([i]);
      }
    }
    for (var i = 0; i < _mostAnswers; i++) {
      add(kroneAnyAnswer(question, _random));
    }
    return result.values.toList();
  }
}

class _Candidate {
  _Candidate(this.move);

  final KroneMove move;
  double total = 0;
}

/// Was Platz [place], von 0 an gezählt, unter [players] Spielern wert ist: die
/// Punkte und ein kleiner Anreiz für jeden besseren Platz.
double kronePlaceValue(int place, int players) {
  final titles = kroneTitles([for (var p = 0; p < players; p++) p]);
  return titles[place].points + (players - 1 - place) / players;
}
