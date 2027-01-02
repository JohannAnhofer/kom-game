import 'dart:math';

import 'board.dart';
import 'cards.dart';
import 'rules.dart';
import 'search.dart';
import 'sim.dart';
import 'view.dart';

/// Eine mögliche Verteilung: die Karten der anderen und was verdeckt liegt, also
/// der Talon oder was der Spieler verlegt hat. Die eigene Hand ist leer.
typedef TarockGuess = ({
  List<List<TarockCard>> hands,
  List<TarockCard> hidden,
});

/// Verteilt die Karten, die ein Spieler nicht sieht. Von mehreren Möglichkeiten
/// nimmt er eher die, die zu dem passt, was die anderen gesagt haben.
class TarockDealer {
  TarockDealer(
    this.view,
    this._random, {
    required this.candidates,
  }) {
    final board = view.board;
    final playing = board.step.index >= TarockStep.announce.index;
    _sim = board.step == TarockStep.play ? TarockSim.fromView(view) : null;
    // Was der Spieler aus dem offenen Talon genommen hat, hat er noch, oder er
    // hat es verdeckt verlegt.
    final taken = {
      if (board.half case final half?
          when board.talon.isNotEmpty && view.seat != board.declarer)
        ...board.halfOf(half),
    };
    final known = {
      ...view.hand,
      for (final c in board.talon)
        if (!taken.contains(c)) c,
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
    // Liegt alles offen, ist nur der Talon unbekannt.
    if (board.open case final open?) {
      _open = (
        hands: [
          for (final (p, h) in open.indexed) p == view.seat ? const [] : h,
        ],
        hidden: unknown,
      );
      return;
    }
    for (var p = 0; p < tarockPlayers; p++) {
      if (p == view.seat) continue;
      _room[p] = tarockTricks -
          board.tricks.length -
          (board.trick.any((t) => t.player == p) ? 1 : 0);
    }
    _room[_hiddenPlace] = unknown.length - _room.reduce((a, b) => a + b);
    // Wer einen Vogel angesagt hat, hat ihn auch. Beim gerufenen König weiß man
    // es, oder (−1) man weiß nur, wer ihn nicht hat.
    final holders = {
      if (board.calledKing case final king?) king: board.partner ?? -1,
      for (final c in board.claims)
        if (c.bonus case final bonus? when bonus.isBird) bonus.card: c.player,
    };
    // Verdeckt verlegt werden nur kleine Farbkarten.
    final laidAway = playing && board.contract!.exchange > 0;
    bool fits(TarockCard c, int place) => place == _hiddenPlace
        ? !laidAway || !c.isTarock && !c.isKing
        : _canHold(place, c) &&
            (!taken.contains(c) || place == board.declarer) &&
            switch (holders[c]) {
              null => true,
              final p when p < 0 => board.attacks(place) != false,
              final p => p == place,
            };
    for (final c in unknown) {
      final places = [
        for (var i = 0; i <= _hiddenPlace; i++)
          if (_room[i] > 0 && fits(c, i)) i,
      ];
      _byChoice[places.length].add((c, places));
      _placesOf[c.id] = places;
    }
    _layAways = playing &&
        board.contract!.exchange > 0 &&
        view.seat != board.declarer &&
        _room[_hiddenPlace] > 0;
    _findShown();
  }

  static const _hiddenPlace = tarockPlayers;

  final TarockView view;
  final Random _random;

  /// So viele Verteilungen stehen zur Wahl, wenn man etwas über sie weiß.
  final int candidates;

  late final TarockSim? _sim;
  TarockGuess? _open;
  final List<int> _room = List.filled(tarockPlayers + 1, 0);

  /// Die unbekannten Karten mit ihren möglichen Plätzen, nach deren Zahl. Die
  /// mit wenigen kommen zuerst dran.
  final List<List<(TarockCard, List<int>)>> _byChoice =
      List.generate(tarockPlayers + 2, (_) => []);
  final List<List<int>> _placesOf = List.filled(tarockDeck.length, const []);
  bool _layAways = false;

  /// Wie oft jemand Stärke gezeigt hat; beim Spieler in einem negativen Spiel
  /// unter null.
  final List<int> _shown = List.filled(tarockPlayers, 0);
  bool _anyShown = false;

  bool _canHold(int player, TarockCard card) =>
      _sim == null || !_sim.isVoid(player, card.id);

  /// Wer spielt oder Kontra gibt, hat meistens gute Karten.
  void _findShown() {
    final board = view.board;
    final contract = board.contract;
    if (contract == null ||
        !contract.hasDeclarer ||
        board.step.index < TarockStep.announce.index) {
      return;
    }
    // Aus 18 Karten zwölf zu behalten ist noch einmal mehr.
    _shown[board.declarer!] = (contract.exchange == tarockTalon ? 2 : 1) *
        (contract.goal == null ? 1 : -1);
    for (final e in view.events) {
      if (e is TarockAnnounced && e.says.any((s) => s.level > 0)) {
        _shown[e.player]++;
      }
    }
    _shown[view.seat] = 0;
    _anyShown = _shown.any((n) => n != 0);
  }

  double _strength(TarockCard c) => view.board.contract!.suitsOnly
      ? (c.isTarock ? 0 : 1 + c.strength / 4)
      : c.isTarock
          ? 1 + c.strength / 11
          : c.isKing
              ? 1.5
              : 0;

  double _fit(TarockGuess guess) {
    var sum = 0.0;
    for (var p = 0; p < tarockPlayers; p++) {
      if (_shown[p] == 0) continue;
      var strength = 0.0;
      for (final c in guess.hands[p]) {
        strength += _strength(c);
      }
      sum += _shown[p] * strength;
    }
    return sum;
  }

  /// Die nächste Verteilung.
  TarockGuess next() {
    if (_open case final open?) return open;
    var best = _deal();
    if (_anyShown) {
      var bestFit = _fit(best);
      final tries = candidates * _shown.fold(0, (a, b) => a + b.abs());
      for (var i = 1; i < tries; i++) {
        final guess = _deal();
        final value = _fit(guess);
        if (value > bestFit) {
          bestFit = value;
          best = guess;
        }
      }
    }
    return _layAways ? _layAway(best) : best;
  }

  /// Irgendeine Verteilung, die zu den bekannten Karten passt.
  TarockGuess _deal() {
    final left = List.filled(tarockPlayers + 1, 0);
    for (var attempt = 0; attempt < 30; attempt++) {
      left.setAll(0, _room);
      final hands =
          List.generate(tarockPlayers, (_) => <TarockCard>[], growable: false);
      final hidden = <TarockCard>[];
      var complete = true;
      outer:
      for (final cards in _byChoice) {
        cards.shuffle(_random);
        for (final (card, places) in cards) {
          var total = 0;
          for (final i in places) {
            total += left[i];
          }
          if (total == 0) {
            if (_makeRoom(places, hands, hidden, left) case final i?) {
              (i == _hiddenPlace ? hidden : hands[i]).add(card);
              continue;
            }
            complete = false;
            break outer;
          }
          var pick = _random.nextInt(total);
          for (final i in places) {
            pick -= left[i];
            if (pick >= 0) continue;
            left[i]--;
            (i == _hiddenPlace ? hidden : hands[i]).add(card);
            break;
          }
        }
      }
      if (complete) return (hands: hands, hidden: hidden);
    }
    // Passt es nie, gelten die Farben als unbekannt.
    left.setAll(0, _room);
    final hands = List.generate(tarockPlayers, (_) => <TarockCard>[]);
    final hidden = <TarockCard>[];
    for (final cards in _byChoice) {
      for (final (card, _) in cards) {
        final i = left.indexWhere((n) => n > 0);
        left[i]--;
        (i == _hiddenPlace ? hidden : hands[i]).add(card);
      }
    }
    return (hands: hands, hidden: hidden);
  }

  /// Schiebt eine schon verteilte Karte weiter, damit an einem von [places] eine
  /// Karte Platz hat, und sagt, wo.
  int? _makeRoom(
    List<int> places,
    List<List<TarockCard>> hands,
    List<TarockCard> hidden,
    List<int> left,
  ) {
    for (final i in places) {
      final from = i == _hiddenPlace ? hidden : hands[i];
      for (var k = 0; k < from.length; k++) {
        for (final j in _placesOf[from[k].id]) {
          if (left[j] == 0) continue;
          left[j]--;
          (j == _hiddenPlace ? hidden : hands[j]).add(from.removeAt(k));
          return i;
        }
      }
    }
    return null;
  }

  /// Der Spieler verlegt nicht irgendetwas, sondern was ihm am meisten bringt.
  TarockGuess _layAway(TarockGuess guess) {
    final board = view.board;
    final declarer = board.declarer!;
    // Was er nicht mehr haben kann, liegt sicher dort.
    final sure = [
      for (final c in guess.hidden)
        if (!_canHold(declarer, c)) c,
    ];
    final count = guess.hidden.length - sure.length;
    if (count == 0) return guess;
    final free = [
      ...guess.hands[declarer],
      for (final c in guess.hidden)
        if (!sure.contains(c)) c,
    ];
    final away = count <= tarockHalf
        ? tarockLayAway(free, count, board.called)
        : ([
            for (final c in free)
              if (!c.isTarock && !c.isKing) c,
          ]..sort((a, b) => b.points - a.points))
            .take(count)
            .toList();
    if (away.length < count) return guess;
    return (
      hands: [
        for (final (p, hand) in guess.hands.indexed)
          p == declarer
              ? [
                  for (final c in free)
                    if (!away.contains(c)) c,
                ]
              : hand,
      ],
      hidden: [...sure, ...away],
    );
  }
}
