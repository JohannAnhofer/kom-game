part of 'round.dart';

/// Kopien der Runde, mit denen die KI „Schwer“ vorausdenkt.
extension KroneFork on KroneRound {
  /// Merkt sich den Stand vor dem Zug [move], damit eine Kopie ihn wiederholen
  /// kann.
  void _remember(void Function(KroneRound round) move) {
    // Kopien werden nicht noch einmal kopiert, solange eine Frage offen ist.
    final dice = _random;
    if (dice is! _Dice) return;
    final now = KroneRound._from(this, const _NoDice());
    _outset = (random) => KroneRound._from(now, random);
    dice.rolled.clear();
    _since
      ..clear()
      ..add(move);
  }

  /// Hält den jetzigen Stand für [KroneSketch.draw] fest.
  KroneSketch sketch(int viewer) {
    if (question == null) {
      final now = KroneRound._from(this, const _NoDice());
      return KroneSketch._(
        viewer,
        (random) => KroneRound._from(now, random),
        const [],
        const [],
      );
    }
    final dice = _random;
    if (dice is! _Dice) throw StateError('Eine Kopie merkt sich keine Züge');
    return KroneSketch._(viewer, _outset!, [..._since], [...dice.rolled]);
  }

  /// Die Handkarten jedes Spielers, die [viewer] nicht kennen kann.
  List<List<Card>> hiddenFrom(int viewer) {
    final known = _knownBy(viewer);
    final asked = question?.cards.toSet() ?? const <Card>{};
    return [
      for (final (p, hand) in _hands.indexed)
        [
          if (p != viewer)
            for (final c in hand)
              if (known[c] != p &&
                  !asked.contains(c) &&
                  !(kroneLiesOpen(c) && !_spent.contains(c)))
                c,
        ],
    ];
  }

  /// Verteilt sie neu.
  void _shuffleHidden(int viewer, Random random) {
    final hidden = hiddenFrom(viewer);
    // Sortiert, damit nichts davon abhängt, wer sie wirklich hat.
    final free = hidden.expand((h) => h).toList()
      ..sort()
      ..shuffle(random);
    var next = 0;
    for (final (p, cards) in hidden.indexed) {
      if (cards.isEmpty) continue;
      final gone = cards.toSet();
      _hands[p] = [
        for (final c in _hands[p])
          if (!gone.contains(c)) c,
        ...free.getRange(next, next += cards.length),
      ]..sort(_byRank);
      // In der Schatzkammer liegt wohl das Beste.
      for (final l in _laid) {
        if (l.player != p || l.stored.isEmpty) continue;
        final count = l.stored.length;
        l.stored
          ..clear()
          ..addAll(_hands[p].reversed.take(count));
      }
    }
    // Auch was der Namenlose bei wem kann, weiß man erst, wenn er gespielt ist.
    final masked = [
      for (final p in _masks.keys)
        if (p != viewer && !_unveiled.contains(p)) p,
    ]..sort();
    final masks = [for (final p in masked) _masks[p]!]
      ..sort((a, b) => a.index.compareTo(b.index))
      ..shuffle(random);
    _masks.addAll(Map.fromIterables(masked, masks));
  }

  /// Fremde Handkarten, die [viewer] gesehen hat, und wer sie seither hat.
  Map<Card, int> _knownBy(int viewer) {
    final known = <Card, int>{};
    for (final e in _events) {
      switch (e) {
        case KroneGift(:final cards?, :final to) when e.involves(viewer):
          for (final c in cards) {
            known[c] = to;
          }
        case KroneGift(:final from, :final count) when count > 0:
          known.removeWhere((_, p) => p == from);
        case KroneTaken(:final player, :final cards):
          for (final c in cards) {
            known[c] = player;
          }
        case KronePlayed(:final cards) || KroneDiscarded(:final cards):
          cards.forEach(known.remove);
        default:
      }
    }
    return known;
  }

  /// Übernimmt den Stand von [o]. Dort darf kein Schritt mehr offen sein.
  void _adopt(KroneRound o) {
    assert(o._steps.isEmpty && o._open == null);
    final laid = <Laid, Laid>{};
    Laid copyLaid(Laid l) => laid[l] ??= _copyLaid(l);
    // Was sich der Grubenherr geborgt hat, hängt an den Wirkungen und umgekehrt.
    final loans = <Loan, Loan>{};
    late final Effect Function(Effect) copyEffect;
    Loan copyLoan(Loan l) {
      if (loans[l] case final known?) return known;
      final copy = loans[l] = Loan(l.source, l.player, l.start, l.until);
      copy.hosts.addAll(l.hosts);
      copy.opened.addAll(l.opened.map(copyLaid));
      copy.items.addAll({
        for (final MapEntry(key: i, value: p) in l.items.entries)
          copyLaid(i): p,
      });
      copy.traps.addAll(l.traps);
      copy.before.addAll(l.before.map(copyEffect));
      return copy;
    }

    copyEffect = (e) =>
        e.loan == null ? e : e.during(e.from, e.until, loan: copyLoan(e.loan!));

    _events.addAll(o._events);
    _almsDue.addAll(o._almsDue);
    _toMove = o._toMove;
    _seating.setAll(0, o._seating);
    _acted.addAll(o._acted);
    _finishOrder.addAll(o._finishOrder);
    _waiting.addAll(o._waiting);
    _time = o._time;
    _effects.addAll(o._effects.map(copyEffect));
    for (final f in o._frosts) {
      _frosts.add(
        Frost(f.source, f.owner, f.start, [...f.left], f.factor)
          ..until = f.until,
      );
    }
    _laid.addAll(o._laid.map(copyLaid));
    if (o._puppet case final p?) {
      _puppet = Puppet(p.source, p.owner, p.target, p.start, p.tricks)
        ..acted = p.acted;
    }
    _swaps.addAll(o._swaps);
    _lifts.addAll(o._lifts);
    _learned.addAll(o._learned);
    _seen.addAll(o._seen);
    _switched.addAll(o._switched);
    _stowed.addAll(o._stowed);
    _collected = o._collected?.toSet();
    _traps.addAll(o._traps);
    if (o._ring case final r?) {
      _ring = Ring(r.card, r.player, r.rounds, 0)
        ..free = r.free
        ..until = r.until
        ..struck = r.struck;
    }
    _due.addAll(o._due);
    _pile.addAll(o._pile);
    _heap.addAll(o._heap);
    _hoard = _copyHoard(o._hoard);
    _haunt = _copyHoard(o._haunt);
    _masks.addAll(o._masks);
    _unveiled.addAll(o._unveiled);
    _onStage = o._onStage;
    _halt = o._halt;
    _riddle = o._riddle;
    for (final c in o._crowds) {
      _crowds.add(Crowd(c.card, c.source, c.owner, c.start, c.amount));
    }
    for (final p in o._prophecies) {
      _prophecies.add(
        Prophecy(p.named, p.source, p.owner, p.start)..aim = p.aim,
      );
    }
    _order = o._order?.toList();
    for (final MapEntry(key: p, value: all) in o._victims.entries) {
      _victims[p] = [...all];
    }
    _sensed.addAll(o._sensed);
    _deeds.addAll(o._deeds);
    _tally = o._tally;
    _tended.addAll(o._tended);
    _fed.addAll(o._fed);
    _tolled.addAll(o._tolled);
    _keepsDuel.addAll(o._keepsDuel);
    _plundered = o._plundered;
    _mutinied.addAll(o._mutinied);
    _unmoved.addAll(o._unmoved);
    _dogAsked.addAll(o._dogAsked);
    _swimmers.addAll(o._swimmers);
    _usurper = o._usurper;
    _giantDone = o._giantDone;
    _weights.addAll(o._weights);
    _loans.addAll(o._loans.map(copyLoan));
    _losers.addAll(o._losers);
    for (final MapEntry(key: p, value: all) in o._missed.entries) {
      _missed[p] = [...all];
    }
    _lastPlays.addAll(o._lastPlays);
    _mainPlays.addAll(o._mainPlays);
    _ledger.addAll(o._ledger);
    _played.addAll(o._played);
    _quaking = o._quaking;
    _quaked = o._quaked;
    _sideDue = o._sideDue;
    _side = o._side;
    _winner = o._winner;
    _keepsShoes.addAll(o._keepsShoes);
    _shoesWinner = o._shoesWinner;
    if (o._acting case final a?) {
      _acting = Acting(
        a.player,
        a.card,
        a.ability,
        puller: a.puller,
        charter: a.charter == null ? null : copyLaid(a.charter!),
        victim: a.victim,
      )
        ..announced = a.announced
        ..used = a.used
        ..stopped = a.stopped
        ..harmless = a.harmless;
    }
    _pulled.addAll(o._pulled);
    _skipped.addAll(o._skipped);
    _jumped.addAll(o._jumped);
    _quelled.addAll(o._quelled);
    _spent.addAll(o._spent);
    _stripped.addAll(o._stripped);
    _risen.addAll(o._risen);
    _rising.addAll(o._rising);
    _necromancerUses = o._necromancerUses;
    _necromancerClaims = o._necromancerClaims;
    _begun = o._begun;
    _lastUsed.addAll(o._lastUsed);
    _lastUsedIn = o._lastUsedIn;
    _moves = o._moves;
    _handsOn = o._handsOn;
    _klabauterFrom = o._klabauterFrom;
    _forced = o._forced;
    _trick.addAll(o._trick);
    _table.addAll(o._table);
    _claims.addAll(o._claims);
  }

  static Laid _copyLaid(Laid l) => Laid(
        l.player,
        l.card,
        l.ability,
        l.start,
        owner: l.owner,
      )
        ..uses = l.uses
        ..strings.addAll(l.strings)
        ..aim = l.aim
        ..cast.addAll(l.cast)
        ..host = l.host
        ..open = l.open
        ..builder = l.builder
        ..doubled = l.doubled
        ..due = l.due
        ..stored.addAll(l.stored)
        ..lessons.addAll(l.lessons)
        ..practised = l.practised;

  static Hoard? _copyHoard(Hoard? h) =>
      h == null ? null : Hoard(h.player, h.due);
}

/// Der Stand einer Runde, wie ihn ein Spieler kennt. Daraus zieht die KI
/// „Schwer“ beliebig viele mögliche Verteilungen der übrigen Karten.
class KroneSketch {
  const KroneSketch._(this.viewer, this._outset, this._since, this._rolled);

  final int viewer;
  final KroneRound Function(Random random) _outset;
  final List<void Function(KroneRound round)> _since;
  final List<int> _rolled;

  /// Eine Runde, in der die fremden Karten zufällig verteilt sind. Mit
  /// demselben [seed] ist es immer dieselbe.
  KroneRound draw(int seed) {
    final random = Random(seed);
    return copy(random).._shuffleHidden(viewer, random);
  }

  /// Genau die Runde selbst. Gewürfelt wird ab jetzt mit [random].
  KroneRound copy(Random random) {
    final round = _outset(_Replay(_rolled, random));
    for (final move in _since) {
      move(round);
    }
    return round;
  }
}

/// Merkt sich, was seit dem letzten Zug gewürfelt wurde.
class _Dice implements Random {
  _Dice(this._random);

  final Random _random;
  final List<int> rolled = [];

  @override
  int nextInt(int max) {
    final value = _random.nextInt(max);
    rolled.add(value);
    return value;
  }

  @override
  bool nextBool() => nextInt(2) == 1;

  @override
  double nextDouble() => throw UnsupportedError('nur ganze Zahlen');
}

/// Würfelt zuerst noch einmal dasselbe wie [_rolled].
class _Replay implements Random {
  _Replay(this._rolled, this._random);

  final List<int> _rolled;
  final Random _random;
  int _next = 0;

  @override
  int nextInt(int max) =>
      _next < _rolled.length ? _rolled[_next++] : _random.nextInt(max);

  @override
  bool nextBool() => nextInt(2) == 1;

  @override
  double nextDouble() => _random.nextDouble();
}

/// Für einen Stand, mit dem niemand weiterspielt.
class _NoDice implements Random {
  const _NoDice();

  @override
  int nextInt(int max) => throw StateError('Hier wird nicht gewürfelt');

  @override
  bool nextBool() => nextInt(2) == 1;

  @override
  double nextDouble() => 0;
}
