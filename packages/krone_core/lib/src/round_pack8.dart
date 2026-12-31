part of 'round.dart';

/// Pack 8: Ereignisse, Zwergenstatuen und die drei Trolle.
extension _Pack8 on KroneRound {
  // --- Ereignisse ----------------------------------------------------------

  /// Das Ereignis [ability] auf der Hand von [player], wenn er es jetzt nutzen
  /// kann.
  Card? _eventOf(int player, KroneAbility ability) {
    if (!isPlaying(player) || _isLocked(player) || _isResting(player)) {
      return null;
    }
    if (!_hands[player].any((c) => _own(c) == ability)) return null;
    final now = situation(player);
    return _hands[player]
        .where((c) => now.abilityOf(c) == ability && !now.isBanned(c))
        .firstOrNull;
  }

  /// Fragt [player] nach seinem Ereignis [card]. Nutzt er es, legt er es ab, und
  /// es folgt [then] mit seiner Antwort.
  void _offerEvent(
    int player,
    Card card,
    KroneAbility ability,
    KroneQuestion question,
    void Function(List<int> choices) then,
  ) {
    final before = _acting;
    _acting = Acting(
      player,
      card,
      ability,
      charter: _charterFor(player, ability),
    );
    _first([
      () => _settle(player),
      () => _acting = before,
    ]);
    _ask(question, (choices) {
      if (choices.isEmpty) return;
      _useUp(card, ability);
      _discard(player, ability, [card], loss: false);
      then(choices);
    });
  }

  KroneQuestion _eventQuestion(
    int player,
    KroneAbility ability, {
    int amount = 1,
    int? to,
    KroneAbility? cause,
  }) =>
      KroneQuestion(
        _decider(player),
        KroneAsk.option,
        ability,
        on: player,
        options: [
          [amount],
        ],
        to: to,
        cause: cause,
      );

  /// Goldader: [player] hat einen Stich gewonnen, in dem vor ihm [beaten]
  /// Spieler gelegt haben.
  void _offerVein(int player, int beaten) {
    const ability = KroneAbility.goldVein;
    if (beaten == 0) return;
    final card = _eventOf(player, ability);
    if (card == null) return;
    final factor = _factor(player, ability);
    _offerEvent(
      player,
      card,
      ability,
      _eventQuestion(player, ability, amount: beaten * factor),
      (_) {
        _drain(player, ability);
        final amount = beaten * factor;
        _impose(
          KroneMark.raised,
          card,
          player,
          player,
          3,
          from: _time + 2,
          amount: amount,
        );
        _events.add(KroneShifted(player, player, amount, 3));
      },
    );
  }

  /// [player] hat durch eine Fähigkeit Karten abgelegt.
  void _fall(int player) {
    if (!_hands.any((h) => h.any((c) => _own(c) == KroneAbility.caveIn))) {
      return;
    }
    _losers.add(player);
    _first([_offerCaveIn]);
  }

  /// Stolleneinsturz: Hat gerade ein Mitspieler Karten abgelegt, müssen alle
  /// anderen ihre höchste hergeben.
  void _offerCaveIn() {
    const ability = KroneAbility.caveIn;
    final losers = _losers.toSet();
    _losers.clear();
    if (losers.isEmpty) return;
    for (var p = 0; p < playerCount; p++) {
      final others = losers.difference({p});
      if (others.isEmpty) continue;
      final card = _eventOf(p, ability);
      if (card == null) continue;
      final factor = _factor(p, ability);
      _offerEvent(
        p,
        card,
        ability,
        _eventQuestion(p, ability, to: others.first),
        (_) {
          _drain(p, ability);
          _first([
            for (final other in _rivals(p))
              () => _strike(
                    other,
                    ability,
                    p,
                    () => _loseBest(other, p, factor),
                  ),
          ]);
        },
      );
      return;
    }
  }

  /// [player] legt seine [count] höchsten Karten ab.
  void _loseBest(int player, int to, int count) {
    const ability = KroneAbility.caveIn;
    final cards = _loose(player);
    if (cards.isEmpty) return;
    _highest(
      ability,
      player,
      to,
      cards,
      count,
      (some) => _discard(player, ability, some),
    );
  }

  /// Grubenrettung: [player] ist nicht mehr gesperrt und kann sich eine Karte
  /// aus den Stichen nehmen, die er verpasst hat.
  void _offerRescue(int player) {
    const ability = KroneAbility.mineRescue;
    if (_isLocked(player)) return;
    final missed = _missed.remove(player);
    if (missed == null) return;
    final card = _eventOf(player, ability);
    if (card == null) return;
    final cards = <Card>[];
    for (final c in sortedCards(missed.where(_pile.contains))) {
      if (!cards.any((o) => kroneSameCard(o, c))) cards.add(c);
    }
    if (cards.isEmpty) return;
    _offerEvent(
      player,
      card,
      ability,
      KroneQuestion(
        _decider(player),
        KroneAsk.cards,
        ability,
        on: player,
        cards: cards,
        single: cards.toSet(),
        limit: _factor(player, ability),
      ),
      (choices) {
        final chosen = [for (final i in choices) cards[i]];
        _drain(player, ability, when: chosen.length > 1);
        _pile.removeWhere(chosen.contains);
        _necromancerLeaves(chosen);
        chosen.forEach(_renew);
        _take(player, ability, chosen);
      },
    );
  }

  // --- Förderkorb ----------------------------------------------------------

  /// Merkt sich, was [_acting] mit [cards] gemacht hat.
  void _record(List<Card> cards, int? from, int? to, {bool discarded = false}) {
    final acting = _acting;
    if (acting == null || !_begun) return;
    _lap.ledger.add(
      Moved(acting.player, List.of(cards), from, to, discarded: discarded),
    );
  }

  /// Karten, die [player] in dieser Runde gelegt hat und die noch im Stapel oder
  /// vor jemandem liegen.
  List<Card> _liftable(int player) => [
        for (final e in _lap.lastPlays)
          if (e.player == player)
            for (final c in e.cards)
              if (_pile.contains(c) ||
                  _laid.any((l) => l.card == c || l.builder == c))
                c,
      ];

  /// Förderkorb: Am Ende der Runde kann [player] alles rückgängig machen, was er
  /// darin getan hat. Danach folgt [then].
  void _offerLift(int player, _Step then) {
    const ability = KroneAbility.mineLift;
    final card = _eventOf(player, ability);
    if (card == null || _liftable(player).isEmpty) return;
    // Was danach noch geschieht, gehört nicht dazu.
    final ledger = _lap.ledger.reversed.where((m) => m.by == player).toList();
    _offerEvent(
      player,
      card,
      ability,
      _eventQuestion(player, ability),
      (_) {
        _lift(player, ledger);
        then();
      },
    );
  }

  void _lift(int player, List<Moved> ledger) {
    const ability = KroneAbility.mineLift;
    final since = 2 * (_time.isOdd ? _time - 1 : _time);
    final (_, laid) = _undo(
      (owner, start) => owner == player && start >= since,
      places: true,
    );
    for (final l in laid) {
      _clear(l);
      _pile.add(l.card);
    }
    for (final Moved(:cards, :from, :to, :discarded) in ledger) {
      if (discarded) {
        final some = cards.where(_heap.contains).toList();
        if (from == null || !isPlaying(from) || some.isEmpty) continue;
        _heap.removeWhere(some.contains);
        if (from == player) _spent.removeAll(some);
        _take(from, ability, some);
        continue;
      }
      final some = cards.where(_hands[to!].contains).toList();
      if (some.isEmpty) continue;
      if (from == null) {
        _hands[to].removeWhere(some.contains);
        _unstore(some);
        _pile.addAll(some);
        _events.add(KroneDiscarded(to, ability, some));
      } else if (isPlaying(from)) {
        _give(some, to, from, ability);
      }
    }
    final own = _liftable(player);
    // Einen Piraten kann inzwischen eine Kapitänin haben.
    _laid.where((l) => own.contains(l.card)).toList().forEach(_clear);
    for (final l in _laid) {
      if (own.contains(l.builder)) l.builder = null;
    }
    _pile.removeWhere(own.contains);
    if (own.contains(_nameless)) {
      _onStage = null;
      _unveiled.remove(player);
    }
    for (final c in own) {
      _renew(c);
      if (!(_giantDone && _own(c) == KroneAbility.giantPirate)) {
        _spent.remove(c);
      }
    }
    _played.remove(player);
    if (own.isNotEmpty) _take(player, ability, own);
  }

  /// Wer den letzten Stich gewonnen hätte, wenn [player] nichts gelegt hätte;
  /// sonst bleibt es [winner].
  int _winnerWithout(int player, int winner) => winner != player
      ? winner
      : _lap.mainPlays.where((e) => e.player != player).lastOrNull?.player ??
          winner;

  // --- Zwergenstatuen ------------------------------------------------------

  /// Karten anderer Zwerge, die gerade gegen [player] oder für jemand anderen
  /// wirken.
  List<Card> _dwarfsAgainst(int player) => sortedCards({
        for (final l in _laid)
          if (l.ability == KroneAbility.goldDwarf && l.player != player) l.card,
        for (final w in _weights)
          if (w.owner != player) w.source,
        for (final e in _effects)
          if (e.mark == KroneMark.locked &&
              e.owner != player &&
              e.until > _time &&
              _own(e.source) == KroneAbility.ironDwarf)
            e.source,
      });

  void _statue(int player, Card card, KroneAbility ability, int factor) {
    final acting = _acting!;
    // Umgelenkt geht es nur um ihre erste Fähigkeit.
    if (acting.victim != null) return _erect(player, card, ability, factor);
    final others = _dwarfsAgainst(player);
    final works = _rivals(player).isNotEmpty &&
        // Den Bleizwerg gibt es nur, solange man mitspielt.
        (isPlaying(player) || ability == KroneAbility.ironDwarf);
    final options = [
      if (works) [0],
      if (others.isNotEmpty) [1],
    ];
    if (options.isEmpty) return;
    void choose(int choice) => options[choice].single == 0
        ? _erect(player, card, ability, factor)
        : _topple(player, card, ability, others);
    options.length == 1
        ? choose(0)
        : _askOption(player, ability, options, choose);
  }

  /// Die Statue [card] beendet, was ein anderer der Zwerge [others] bewirkt.
  void _topple(
    int player,
    Card card,
    KroneAbility ability,
    List<Card> others,
  ) {
    void end(Card other) {
      final acting = _acting!..harmless = true;
      _announce(acting, () {
        _useUp(card, ability);
        _events.add(KroneFeat(player, ability, cards: [other]));
        _weights.removeWhere((w) => w.source == other);
        _effects.removeWhere((e) => e.source == other);
        _laid
            .where(
              (l) => l.card == other && l.ability == KroneAbility.goldDwarf,
            )
            .toList()
            .forEach(_clear);
      });
    }

    if (others.length == 1) return end(others.single);
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.cards,
        ability,
        on: player,
        cards: others,
        single: others.toSet(),
        optional: false,
      ),
      (choices) => end(others[choices.single]),
    );
  }

  /// Die erste Fähigkeit der Statue [card].
  void _erect(int player, Card card, KroneAbility ability, int factor) {
    final acting = _acting!;
    void announced(_Step then, [int? target]) =>
        acting.victim != null ? then() : _announce(acting, then, target);
    void used() => _useUp(card, ability);
    switch (ability) {
      case KroneAbility.goldDwarf:
        announced(() {
          if (!_canStay(card)) return;
          used();
          _spent.remove(card);
          _layOpen(player, card, ability);
        });
      case KroneAbility.leadDwarf:
        _askPlayer(player, ability, _rivals(player), (target) {
          announced(() {
            used();
            _strike(target, ability, player, lasting: true, () {
              _drain(player, ability);
              _weights.add(Weight(target, card, player, _stamp, factor));
              _events.add(KroneFeat(player, ability, target: target));
            });
          }, target);
        });
      case KroneAbility.silverDwarf:
        announced(() {
          used();
          _demandHeights(player, factor);
        });
      default:
        announced(() {
          used();
          _drain(player, ability);
          final roll = Die.d4.roll(_random);
          final rounds = kroneOneAsFive(roll) * factor;
          _events.add(KroneCast(player, ability, roll, rounds: rounds));
          _shareOut(player, card, rounds, {});
        });
    }
  }

  /// Silberzwerg: Jeder Mitspieler bekommt eine andere Höhe genannt, zeigt zwei
  /// Karten davon und verliert eine, verdoppelt beide.
  void _demandHeights(int player, int factor) {
    const ability = KroneAbility.silverDwarf;
    final named = <Rank>{};
    void take(int from, Rank rank) {
      final cards = _loose(from).where((c) => _rankOf(c) == rank).toList();
      _surrender(ability, from, player, cards, 2, (shown) {
        _ask(
          KroneQuestion(
            _decider(player),
            KroneAsk.cards,
            ability,
            on: player,
            cards: shown,
            owners: List.filled(shown.length, from),
            single: shown.toSet(),
            limit: factor,
            to: from,
          ),
          (choices) {
            if (choices.isEmpty) return;
            _drain(player, ability, when: choices.length > 1);
            _give(
              [for (final i in choices) shown[i]],
              from,
              player,
              ability,
            );
          },
        );
      });
    }

    void name(int from) {
      final ranks = {for (final c in _loose(from)) _rankOf(c)}
          .difference(named)
          .toList()
        ..sort((a, b) => a.index.compareTo(b.index));
      if (ranks.isEmpty) return;
      _ask(
        KroneQuestion(
          _decider(player),
          KroneAsk.option,
          ability,
          on: player,
          options: [
            for (final r in ranks) [r.index],
          ],
          to: from,
        ),
        (choices) {
          if (choices.isEmpty) return;
          final rank = ranks[choices.single];
          named.add(rank);
          _events.add(
            KroneCast(player, ability, 0, target: from, value: rank.index),
          );
          take(from, rank);
        },
      );
    }

    _first([for (final p in _rivals(player)) () => name(p)]);
  }

  /// Eisenzwerg: [player] verteilt noch [left] Runden Sperre. Wer wie viele
  /// bekommen hat, steht in [shares].
  void _shareOut(int player, Card card, int left, Map<int, int> shares) {
    const ability = KroneAbility.ironDwarf;
    final rivals = _rivals(player);
    void lock() => shares.forEach(
          (p, rounds) => _lock(card, ability, player, p, rounds),
        );
    if (left == 0 || rivals.isEmpty) return lock();
    if (rivals.length == 1) {
      shares[rivals.single] = left;
      return lock();
    }
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.player,
        ability,
        on: player,
        players: rivals,
        count: left,
      ),
      (choices) {
        if (choices.isEmpty) return lock();
        final target = rivals[choices.single];
        shares[target] = (shares[target] ?? 0) + 1;
        _shareOut(player, card, left - 1, shares);
      },
    );
  }

  /// Fragt der Reihe nach die [others], ob sie eine Statue ablegen, um die von
  /// [acting] zu verhindern. Sonst folgt [then].
  void _counterStatue(Acting acting, _Step then, List<int> others) {
    if (acting.harmless) return then();
    while (others.isNotEmpty) {
      final p = others.removeAt(0);
      if (_isLocked(p)) continue;
      final now = situation(p);
      final statues = [
        for (final c in _hands[p])
          if (!now.isBanned(c) && (now.abilityOf(c)?.isStatue ?? false)) c,
      ];
      if (statues.isEmpty) continue;
      _ask(
        KroneQuestion(
          p,
          KroneAsk.cards,
          now.abilityOf(statues.first),
          cards: statues,
          single: statues.toSet(),
          to: acting.player,
          cause: acting.ability,
        ),
        (choices) {
          if (choices.isEmpty) return _counterStatue(acting, then, others);
          final card = statues[choices.single];
          final ability = now.abilityOf(card)!;
          _spent.add(card);
          _discard(p, ability, [card], loss: false);
          acting.stopped = true;
          _events.add(
            KroneFeat(p, ability, target: acting.player, other: acting.ability),
          );
          _useUp(acting.card, acting.ability);
          _first([() => _settle(p)]);
        },
      );
      return;
    }
    then();
  }

  /// Um so viel macht der Bleizwerg die Karten von [player] niedriger.
  int _leadOn(int player) => _weights
      .where((w) => w.target == player)
      .fold(0, (most, w) => max(most, w.amount));

  /// Diese Fähigkeiten kann der Goldzwerg gleich noch einmal wirken lassen.
  static const _repeats = {
    KroneAbility.jailer,
    KroneAbility.judge,
    KroneAbility.fishmonger,
    KroneAbility.breakwater,
    KroneAbility.messageBottle,
    KroneAbility.kraken,
    KroneAbility.curseWeaver,
    KroneAbility.poltergeist,
    KroneAbility.reaper,
    KroneAbility.gambler,
    KroneAbility.trapper,
    KroneAbility.shellGamer,
    KroneAbility.coiner,
    KroneAbility.graveRobber,
    KroneAbility.cornucopia,
    KroneAbility.shackle,
    KroneAbility.goldenScepter,
    KroneAbility.lodestone,
    KroneAbility.banSeal,
    KroneAbility.twinBlade,
    KroneAbility.schemer,
    KroneAbility.echo,
    KroneAbility.leadDwarf,
    KroneAbility.silverDwarf,
    KroneAbility.ironDwarf,
    KroneAbility.blackCat,
    KroneAbility.secretSociety,
    KroneAbility.abyss,
    KroneAbility.seer,
    KroneAbility.tyrant,
  };

  /// Hat [acting] gewirkt, darf es mit dem Goldzwerg gleich noch einmal.
  void _offerEncore(KronePlayed played, Acting acting) {
    final Acting(:player, :card, :ability) = acting;
    if (!acting.used || acting.stopped || acting.harmless) return;
    if (!isPlaying(player) || !_repeats.contains(ability)) return;
    final dwarf = _ready(player, KroneAbility.goldDwarf)
        .where((l) => l.card != card)
        .firstOrNull;
    if (dwarf == null) return;
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.option,
        KroneAbility.goldDwarf,
        on: player,
        options: const [
          [1],
        ],
        cause: ability,
      ),
      (choices) {
        if (choices.isEmpty) return;
        _useItem(dwarf);
        _events.add(
          KroneFeat(player, KroneAbility.goldDwarf, other: ability),
        );
        _first([() => _perform(played, card, ability)]);
      },
    );
  }

  // --- Trolle --------------------------------------------------------------

  /// Diese Karten kann sich der Grubenherr nicht borgen: Sie liegen nicht zum
  /// eigenen Nutzen da oder gehören zu etwas, das bleibt.
  static const _unlendable = {
    KroneAbility.blackSpot,
    KroneAbility.scholar,
  };

  /// Der Grubenherr: Was vor den anderen liegt und ihnen nützt, gehört für eine
  /// Weile [player]. Was sie ihm antun, ruht so lange.
  void _usurp(int player, Card card, int factor, _Step used) {
    const ability = KroneAbility.pitLord;
    used();
    _drain(player, ability);
    final roll = Die.d4.roll(_random);
    final rounds = kroneOneAsFive(roll) * factor;
    final loan = Loan(card, player, _stamp, _endOf(player, rounds));
    _loans.add(loan);
    _events.add(KroneCast(player, ability, roll, rounds: rounds));
    void borrow(int from) {
      for (final l in _laid) {
        if (l.player != from ||
            l.ability.isPlace ||
            _unlendable.contains(l.ability)) {
          continue;
        }
        loan.items[l] = from;
        l.player = player;
        _events.add(KroneLaid(player, l.card));
      }
      for (final (i, t) in _traps.indexed) {
        if (t.owner != from) continue;
        final trap = Trap(t.source, player, t.start, t.rounds);
        loan.traps[trap] = t;
        _traps[i] = trap;
      }
      for (final (i, e) in _effects.indexed) {
        if (e.target != from ||
            !e.mark.isHelpful ||
            e.isFixed ||
            e.loan != null ||
            e.until <= _time) {
          continue;
        }
        loan.before.add(e);
        _effects[i] = e.during(e.from, e.until, by: player, loan: loan);
      }
      _first([() => _thinOut(from)]);
      _effects.removeWhere((e) {
        final rests = e.target == player &&
            e.owner == from &&
            e.mark.isHarmful &&
            !e.isRelentless;
        if (rests) loan.before.add(e);
        return rests;
      });
    }

    _first([
      for (final p in _after(player))
        if (_acting?.victim == null || p == _acting?.victim)
          () => isPlaying(p)
              ? _strike(p, ability, player, () => borrow(p))
              : borrow(p),
    ]);
  }

  /// Was von [loan] noch übrig ist, geht zurück.
  void _repay(Loan loan) {
    if (!_loans.remove(loan)) return;
    for (final laid in loan.items.keys.toList()) {
      _return(loan, laid);
    }
    _first([
      for (final p in [loan.player, ...loan.hosts]) () => _thinOut(p),
    ]);
    for (final (i, t) in _traps.indexed) {
      if (loan.traps[t] case final before?) _traps[i] = before;
    }
    _effects
      ..removeWhere((e) => e.loan == loan)
      ..addAll(loan.before.where((e) => e.until > _time));
  }

  /// [laid] liegt wieder vor dem, von dem es sich jemand mit [loan] geholt hat.
  void _return(Loan loan, Laid laid) {
    final owner = loan.items.remove(laid)!;
    if (!_laid.contains(laid) || laid.player != loan.player) return;
    laid.player = owner;
    if (laid.host != null) {
      laid
        ..host = null
        ..open = loan.opened.contains(laid)
        ..stored.clear();
      if (!isPlaying(owner)) return _clear(laid);
    }
    if (isPlaying(owner)) _events.add(KroneLaid(owner, laid.card));
  }

  /// Hat [player] ohne die Schaluppe zu viele aktive Orte, sucht er einen aus,
  /// der verdeckt weiterliegt.
  void _thinOut(int player) {
    final places = _openPlacesOf(player);
    if (!isPlaying(player) || places.length <= _placesFor(player)) return;
    _ask(
      KroneQuestion(
        player,
        KroneAsk.cards,
        KroneAbility.dinghy,
        cards: [for (final l in places) l.card],
        single: {for (final l in places) l.card},
        optional: false,
      ),
      (choices) => _close(places[choices.single]),
    );
  }

  /// Steinschlag: [player] hat gestochen, und alle [earlier], die in diesem
  /// Stich schon gelegt haben, sind in der nächsten Runde gesperrt.
  void _crash(int player, Set<int> earlier) {
    const ability = KroneAbility.rockfall;
    final raging = _effects
        .where((e) => e.mark == KroneMark.raging && _applies(e, player))
        .firstOrNull;
    if (raging == null || _isSilenced(player)) return;
    final targets =
        _echoOn(player) == null ? earlier.difference(_lap.unmoved) : {player};
    _first([
      for (final p in targets)
        () => _strike(
              p,
              ability,
              player,
              lasting: true,
              () => _lock(
                raging.source,
                ability,
                player,
                p,
                1,
                from: _time + 2,
              ),
            ),
    ]);
  }

  /// Nachbeben: Am Ende des Stichs darf, wer es noch hat, damit noch einmal
  /// stechen, auch wenn er ihn gerade gewinnt. Ob jemand am Zug ist.
  bool _offerQuake() {
    if (_trick.quaked) return false;
    for (final p in [..._after(_trick.winner), _trick.winner]) {
      if (_isSkipped(p)) continue;
      if (_eventOf(p, KroneAbility.aftershock) == null) continue;
      _quaking = p;
      if (!situation(p).canPlay(_hands[p])) {
        _quaking = null;
        continue;
      }
      _trick.quaked = true;
      _turnTo(p);
      return true;
    }
    return false;
  }
}
