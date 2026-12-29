part of 'round.dart';

/// Pack 10: die beiden Tempel und alles, was Fähigkeiten übernimmt, nachahmt
/// oder verhindert.
extension _Pack10 on KroneRound {
  // --- Sammlerin -----------------------------------------------------------

  /// Wer die Sammlerin neu hat, fängt von vorn an zu zählen.
  void _watchTally() {
    if (!_begun) return;
    final holder = _hands.indexWhere(
      (h) => h.any((c) => _own(c) == KroneAbility.tallier),
    );
    if (holder >= 0 && _tally?.$1 != holder) _tally = (holder, 0);
  }

  /// [winner] hat einen Stich gewonnen.
  void _count(int winner) {
    if (_tally case (final p, final n)?
        when p == winner &&
            _hands[p].any((c) => _own(c) == KroneAbility.tallier)) {
      _tally = (p, n + 1);
    }
  }

  /// Die Sammlerin [card] zahlt aus.
  void _payOut(int player, Card card, int factor, _Step used) {
    const ability = KroneAbility.tallier;
    final tricks = _tally?.$1 == player ? _tally!.$2 : 0;
    _tally = null;
    if (tricks == 0) return;
    final rounds = tricks * factor;
    const gains = [(2, 0), (0, 2), (1, 1)];
    _askOption(
      player,
      ability,
      [
        for (final (up, more) in gains) [up, more, rounds],
      ],
      (choice) {
        used();
        _drain(player, ability);
        final (up, more) = gains[choice];
        void gain(KroneMark mark, int amount) {
          if (amount == 0) return;
          _impose(mark, card, player, player, rounds, amount: amount);
        }

        gain(KroneMark.raised, up);
        gain(KroneMark.more, more);
        _events.add(
          KroneCast(player, ability, 0, rounds: rounds, value: choice),
        );
      },
      optional: true,
    );
  }

  // --- Rebellin ------------------------------------------------------------

  /// Was [player] gerade schadet, ist für ihn vorbei.
  void _revolt(int player) {
    _events.add(KroneFeat(player, KroneAbility.rebel));
    _skipped.remove(player);
    _effects.removeWhere(
      (e) => e.target == player && e.mark.isHarmful && !e.isFixed,
    );
    _weights.removeWhere((w) => w.target == player);
    _lifts.removeWhere(
      (l) => l.amount < 0 && _hands[player].contains(l.card),
    );
    if (_puppet?.target == player) _puppet = null;
    for (final loan in _loans.toList()) {
      if (loan.player != player) _reclaim(loan, player);
    }
    for (final l in _laid.toList()) {
      if (l.player == player && l.ability == KroneAbility.blackSpot) {
        _clear(l);
      } else if (l.ability == KroneAbility.hydra) {
        l.strings.remove(player);
        if (l.strings.isEmpty) _clear(l);
      }
    }
    _thinOut(player);
  }

  /// Was sich jemand mit [loan] von [player] geholt hat, bekommt er zurück.
  void _reclaim(Loan loan, int player) {
    loan.hosts.remove(player);
    for (final l in loan.items.keys.toList()) {
      if (loan.items[l] == player) _return(loan, l);
    }
    for (final (i, t) in _traps.indexed) {
      if (loan.traps[t] case final before? when before.owner == player) {
        _traps[i] = before;
      }
    }
    for (final before in loan.before.toList()) {
      if (before.target != player) continue;
      loan.before.remove(before);
      _effects.removeWhere(
        (e) =>
            e.loan == loan &&
            e.source == before.source &&
            e.mark == before.mark,
      );
      if (before.until > _time) _effects.add(before);
    }
  }

  // --- Seherin -------------------------------------------------------------

  /// Die Seherin [card] nennt Karten, die [player] bekommen soll.
  void _prophesy(int player, Card card, int factor, _Step used) {
    const ability = KroneAbility.seer;
    final cards = _distinct(
      _rivals(player).expand(_exposed).where(
            (c) =>
                !_isBurden(c) &&
                !_hands[player].any((own) => kroneSameCard(own, c)),
          ),
    );
    if (cards.isEmpty) return;
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.cards,
        ability,
        on: player,
        cards: cards,
        single: cards.toSet(),
        limit: factor,
      ),
      (choices) {
        if (choices.isEmpty) return;
        used();
        _drain(player, ability, when: choices.length > 1);
        final named = [for (final i in choices) cards[i]];
        for (final c in named) {
          _prophecies.add(Prophecy(c, card, player, _stamp));
        }
        _events.add(KroneFeat(player, ability, cards: named));
      },
    );
  }

  /// [player] hat [cards] ausgespielt oder abgelegt: Vielleicht hat das jemand
  /// vorausgesagt.
  void _foresee(int player, List<Card> cards) {
    _prophecies.removeWhere((o) {
      if (o.aim != null) return false;
      bool same(Card c) => kroneSameCard(o.named, c);
      final hit = cards.where((c) => same(c) && !_isBeyond(c)).firstOrNull;
      // Wer die Karte schon hat, bekommt sie nicht noch einmal.
      if (_hands[o.owner].any(same) || o.owner == player && hit != null) {
        return true;
      }
      o.aim = hit;
      return false;
    });
  }

  /// Was vorausgesagt wurde, trifft ein. Was noch liegt oder am Ende des Stichs
  /// wirkt, kommt erst danach.
  void _fulfill() {
    for (final o in _prophecies.toList()) {
      final card = o.aim;
      if (card == null || _claims.any((c) => c.card == card)) continue;
      if (_laid.any((l) => l.card == card || l.builder == card)) continue;
      _prophecies.remove(o);
      final at = [_table, _pile, _heap]
          .where((cards) => cards.contains(card))
          .firstOrNull;
      if (at == null || !isPlaying(o.owner)) continue;
      at.remove(card);
      _necromancerLeaves([card]);
      _renew(card);
      _take(o.owner, KroneAbility.seer, [card]);
    }
  }

  // --- Tempel --------------------------------------------------------------

  static const _temples = [KroneAbility.moonTemple, KroneAbility.sunTemple];

  /// Beide Tempel wurden schon ausgespielt.
  bool get _bothSeen => _temples.every(_seen.contains);

  /// Beide Tempel sind für jemanden der aktive Ort.
  bool get _bothOpen => _temples.every(
        (a) => _laid.any((l) => l.ability == a && l.open),
      );

  /// Beide sind aktive Orte von [player].
  bool _hasBoth(int player) =>
      _temples.every((a) => _ready(player, a).isNotEmpty);

  /// Mondtempel: Zu Beginn der Runde darf [player] eine Karte ab Bube ablegen
  /// und eine Zeit ändern, ausgebaut zweimal. Welche schon geändert wurden,
  /// steht in [done].
  void _offerMoon(int player, [Set<(Card, int)> done = const {}]) {
    const ability = KroneAbility.moonTemple;
    if (!isPlaying(player) || _isResting(player) || _isHalted) return;
    final place = _ready(player, ability).firstOrNull;
    if (place == null || done.length >= place.factor) return;
    final now = situation(player);
    final price = [
      for (final c in _noble(player, _spare(player)))
        if (!now.isBanned(c)) c,
    ];
    final times = _times(player)
      ..removeWhere((_, time) {
        final key = (time.source, time.start);
        return done.contains(key) || (_tended[key] ?? 0) >= (_bothOpen ? 2 : 1);
      });
    if (price.isEmpty || times.isEmpty) return;
    final cards = sortedCards(times.keys);
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.cards,
        ability,
        on: player,
        cards: cards,
        owners: [for (final c in cards) times[c]!.owner],
        single: cards.toSet(),
      ),
      (choices) {
        if (choices.isEmpty) return;
        final time = times[cards[choices.single]]!;
        void change(int rounds) => _ask(
              KroneQuestion(
                _decider(player),
                KroneAsk.gift,
                ability,
                on: player,
                cards: price,
                count: 1,
                to: player,
                optional: false,
              ),
              (paid) {
                _discard(
                  player,
                  ability,
                  [price[paid.single]],
                  loss: false,
                );
                _first([
                  () => _use(place, () {
                        final key = (time.source, time.start);
                        _tended[key] = (_tended[key] ?? 0) + 1;
                        _prolong(time.source, rounds, only: time.only);
                        _events.add(
                          KroneCast(
                            player,
                            ability,
                            0,
                            rounds: rounds,
                            card: time.source,
                          ),
                        );
                        _loans
                            .where((l) => l.until <= _time)
                            .toList()
                            .forEach(_repay);
                      }),
                  () => _settle(player),
                  () => _offerMoon(
                        player,
                        {...done, (time.source, time.start)},
                      ),
                ]);
              },
            );
        if (time.changes.length == 1) return change(time.changes.single);
        _ask(
          KroneQuestion(
            _decider(player),
            KroneAsk.option,
            ability,
            on: player,
            cards: [time.source],
            owners: [time.owner],
            options: [
              for (final n in time.changes) [n],
            ],
            optional: false,
          ),
          (choice) => change(time.changes[choice.single]),
        );
      },
    );
  }

  /// Welche Zeiten [player] mit dem Mondtempel wie ändern kann: Was ihm nützt,
  /// länger, was ihm schadet, vielleicht kürzer, und mit beiden Tempeln jede.
  Map<Card, _Span> _times(int player) {
    final all = _timed();
    final both = _hasBoth(player);
    final result = <Card, _Span>{};
    for (final MapEntry(key: source, value: owner) in all.entries) {
      final mine = _effects.where(
        (e) =>
            e.source == source &&
            e.target == player &&
            !e.isFixed &&
            e.until > _time,
      );
      final loan = _loans.where((l) => l.source == source).firstOrNull;
      final helps = mine.any(
            (e) => e.mark.isHelpful || e.mark == KroneMark.shielded,
          ) ||
          loan?.player == player ||
          source == _treasure && owner == player ||
          source == _ghost && owner == player ||
          source == _ring?.card && owner == player && !_ring!.struck;
      final harms = mine.any((e) => e.mark.isHarmful) ||
          loan != null &&
              (loan.hosts.contains(player) || loan.items.containsValue(player));
      final changes = [
        if (helps) 1,
        if (harms && _bothSeen || both) -1,
      ];
      if (changes.isEmpty) continue;
      result[source] = (
        source: source,
        owner: owner,
        start: mine.firstOrNull?.start ?? loan?.start ?? owner,
        changes: changes,
        only: mine.isEmpty ? null : player,
      );
    }
    return result;
  }

  /// Von wem [player] in dieser Zwischenrunde mit seinem Sonnentempel noch
  /// fordern kann.
  List<int> _payers(int player, Laid temple) {
    final paid = _fed.where((f) => f.$1 == player);
    if (!_bothSeen && paid.length >= temple.factor) return const [];
    return [
      for (final p in _rivals(player))
        if (_loose(p).isNotEmpty &&
            paid.where((f) => f.$2 == p).length < temple.factor)
          p,
    ];
  }

  /// Sonnentempel: [player] fordert in der Zwischenrunde eine Karte.
  void _tithe(int player, Laid temple, _Step done) {
    const ability = KroneAbility.sunTemple;
    _askPlayer(player, ability, _payers(player, temple), (target) {
      _demandHeight(player, temple, target, () {
        done();
        _fed.add((player, target));
      });
    });
  }

  /// [player] nennt [target] eine Höhe und bekommt eine Karte davon, mit [court]
  /// stattdessen vielleicht irgendeine ab Bube. Entscheidet er sich, folgt
  /// zuerst [done].
  void _demandHeight(
    int player,
    Laid temple,
    int target,
    _Step done, {
    bool court = false,
  }) {
    const ability = KroneAbility.sunTemple;
    final options = [
      for (final r in Rank.values)
        if (r < Rank.jack) [r.index],
      if (court) [-1],
    ];
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.option,
        ability,
        on: player,
        options: options,
        to: target,
      ),
      (choices) {
        if (choices.isEmpty) return;
        done();
        final height = options[choices.single].single;
        _use(temple, () {
          _events.add(
            KroneCast(player, ability, 0, target: target, value: height),
          );
          _strike(target, ability, player, () {
            final cards = height < 0
                ? _noble(target, _loose(target))
                : _loose(target)
                    .where((c) => _rankOf(c).index == height)
                    .toList();
            if (cards.isEmpty) return;
            if (height < 0) _tolled.add(player);
            _surrender(ability, target, player, cards, 1, (given) {
              _give(given, target, player, ability);
              _first([() => _settle(target)]);
            });
          });
        });
      },
    );
  }

  /// Sind beide Tempel aktiv, fordert der Sonnentempel auch von [victim], den
  /// [player] gerade gestochen hat.
  void _toll(int player, int victim, [int turn = 1]) {
    if (!isPlaying(player) || !_bothOpen || _echoOn(player) != null) return;
    final temple = _ready(player, KroneAbility.sunTemple).firstOrNull;
    if (temple == null || _loose(victim).isEmpty) return;
    _demandHeight(
      player,
      temple,
      victim,
      court: _hasBoth(player) && !_tolled.contains(player),
      () {
        if (turn < temple.factor) {
          _first([() => _toll(player, victim, turn + 1)]);
        }
      },
    );
  }

  // --- Eroberer ------------------------------------------------------------

  /// Diese Fähigkeiten waren schon mit dem Legen vorbei oder gehören zu dem, der
  /// sie gelegt hat.
  static const _unconquerable = {
    KroneAbility.guard,
    KroneAbility.dragon,
    KroneAbility.willOWisp,
    KroneAbility.basilisk,
    KroneAbility.rebel,
    KroneAbility.tallier,
  };

  /// [played] hat [beaten] gestochen: Mit dem Eroberer nutzt man die Fähigkeit
  /// einer der gestochenen Karten selbst.
  void _conquer(KronePlayed played, KronePlayed beaten) {
    const ability = KroneAbility.conqueror;
    final player = played.player;
    final victim = beaten.player;
    if (!isPlaying(player) || _echoOn(player) != null) return;
    final item = _ready(player, ability).firstOrNull;
    final cards = [
      for (final c in beaten.cards)
        if (_deeds[c] case final deed?
            when !deed.isPurelyNegative && !_unconquerable.contains(deed))
          c,
    ];
    if (item == null || cards.isEmpty) return;
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.cards,
        ability,
        on: player,
        cards: cards,
        single: cards.toSet(),
        options: [
          for (final c in cards) [_deeds[c]!.index],
        ],
        to: victim,
      ),
      (choices) {
        if (choices.isEmpty) return;
        final card = cards[choices.single];
        final deed = _deeds[card]!;
        _useItem(item);
        _strike(victim, ability, player, () {
          _events.add(
            KroneFeat(
              player,
              ability,
              target: victim,
              cards: [card],
              other: deed,
            ),
          );
          _seize(player, victim, card, deed);
        });
      },
    );
  }

  /// Ab jetzt nutzt [player] die Fähigkeit [deed] von [card] statt [victim].
  void _seize(int player, int victim, Card card, KroneAbility deed) {
    final played = KronePlayed(player, [card]);
    var claimed = false;
    for (final (i, c) in _claims.indexed) {
      if (c.card != card) continue;
      _claims[i] = Claim(c.ability, card, played, null);
      claimed = true;
    }
    if (claimed) {
      if (deed == KroneAbility.shipRat) _swimmers.remove(victim);
      return;
    }
    final items = [
      for (final l in _laid)
        if (l.card == card && l.player == victim && l.owner == victim) l,
    ];
    if (items.isNotEmpty) {
      for (final l in items) {
        l
          ..player = player
          ..owner = player;
        _string(l);
      }
      for (final (i, e) in _effects.indexed) {
        if (e.source == card && e.mark == KroneMark.conjuring) {
          _effects[i] = e.during(e.from, e.until, by: player);
        }
      }
      _events.add(KroneLaid(player, card));
      return;
    }
    _cease(card);
    _laid.removeWhere((l) => l.card == card);
    _perform(played, card, deed);
  }

  // --- Tyrann --------------------------------------------------------------

  /// Der Tyrann fordert noch [left] Mal jemanden auf, eine Karte zu zeigen. Beim
  /// ersten Mal ist er damit genutzt ([used]).
  void _demandGifted(int player, int left, _Step? used) {
    const ability = KroneAbility.tyrant;
    if (left <= 0 || !isPlaying(player)) return;
    List<Card> pool(int p) {
      final loose = _loose(p);
      return _gifted([p]).where(loose.contains).toList();
    }

    final targets = _rivals(player).where((p) => pool(p).isNotEmpty).toList();
    void judge(int from, Card card) {
      final players = [player, ..._rivals(player)];
      _ask(
        KroneQuestion(
          _decider(player),
          KroneAsk.player,
          ability,
          on: player,
          players: players,
          cards: [card],
          owners: [from],
          to: from,
        ),
        (choices) {
          if (choices.isEmpty) return _discard(from, ability, [card]);
          final to = players[choices.single];
          if (to != from) _give([card], from, to, ability);
        },
      );
    }

    _askPlayer(player, ability, targets, (from) {
      if (used != null) {
        used();
        _drain(player, ability);
      }
      _first([
        () => _strike(from, ability, player, () {
              _surrender(
                ability,
                from,
                player,
                pool(from),
                1,
                (shown) => judge(from, shown.single),
              );
            }),
        () => _settle(player),
        () => _demandGifted(player, left - 1, null),
      ]);
    });
  }

  // --- Erzmagier -----------------------------------------------------------

  void _study(int player, Card card) {
    const ability = KroneAbility.archmage;
    if (!_canStay(card)) return;
    _layOpen(player, card, ability);
    final roll = Die.d4.roll(_random);
    _impose(KroneMark.conjuring, card, player, player, roll, from: _time + 2);
    _events.add(KroneCast(player, ability, roll, rounds: roll));
  }

  /// Der Erzmagier, der als [card] liegt.
  Laid? _magicOf(Card card) => _laid
      .where((l) => l.card == card && l.ability == KroneAbility.archmage)
      .firstOrNull;

  /// Ist verbraucht, was er nachgeahmt hat, ist auch der Erzmagier [card] fort.
  void _endMagic(Card card) {
    if (_magicOf(card) == null) return;
    _laid.removeWhere((l) => l.card == card);
    _effects.removeWhere(
      (e) => e.mark == KroneMark.conjuring && e.source == card,
    );
  }

  /// Was er nachgeahmt hat, liegt nur eine Runde.
  void _fadeMagic() => _laid.removeWhere(
        (l) => l.ability != KroneAbility.archmage && _magicOf(l.card) != null,
      );

  /// Diese Fähigkeiten kann er nachahmen: alle, die beim Ausspielen etwas
  /// bewirken, ohne dass es auf den Stich ankommt.
  static bool _isCastable(KroneAbility ability) =>
      ability.use == KroneUse.acts &&
      !ability.isPlace &&
      !ability.isPurelyNegative &&
      !_Abilities._claiming.contains(ability) &&
      !_Abilities._done.contains(ability) &&
      !const {
        KroneAbility.huntress,
        KroneAbility.masterBuilder,
        KroneAbility.blackSpot,
        KroneAbility.scholar,
        KroneAbility.basilisk,
        KroneAbility.tallier,
        KroneAbility.archmage,
      }.contains(ability);

  /// Zu Beginn jeder Runde ahmt der Erzmagier von [player] etwas nach.
  void _offerMagic(int player) {
    const ability = KroneAbility.archmage;
    if (!isPlaying(player) || _isLocked(player) || _isResting(player)) return;
    final magic = _ready(player, ability).firstOrNull;
    if (magic == null) return;
    if (!_effects.any(
      (e) =>
          e.mark == KroneMark.conjuring &&
          e.source == magic.card &&
          _applies(e, player),
    )) {
      return;
    }
    final cards = sortedCards([
      for (final a in _seen)
        if (_isCastable(a) && !magic.cast.contains(a))
          kroneDeck.firstWhere((c) => kroneAbilityOf(c) == a),
    ]);
    if (cards.isEmpty) return;
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.cards,
        ability,
        on: player,
        cards: cards,
        single: cards.toSet(),
      ),
      (choices) {
        if (choices.isEmpty) return;
        final chosen = kroneAbilityOf(cards[choices.single])!;
        magic.cast.add(chosen);
        _events.add(KroneFeat(player, ability, other: chosen));
        _first([
          () => _perform(KronePlayed(player, [magic.card]), magic.card, chosen),
          () => _spent.remove(magic.card),
          () => _settle(player),
        ]);
      },
    );
  }

  // --- Minotaurus ----------------------------------------------------------

  /// Vor dem Stich, den [leader] anspielt, sperrt der Minotaurus von [player]
  /// vielleicht jemanden. Die [hit] hat er gerade schon gesperrt.
  void _charge(int player, int leader, Set<int> hit) {
    const ability = KroneAbility.minotaur;
    if (!isPlaying(player) || _isLocked(player) || _isResting(player)) return;
    final bull = _ready(player, ability).firstOrNull;
    if (bull == null) return;
    final free = [
      for (final p in _rivals(player))
        if (!hit.contains(p) && !_isLocked(p) && !_isResting(p)) p,
    ];
    final targets = [
      for (final p in free)
        if (p != leader && (bull.strings[p] ?? 0) > 0) p,
    ];
    // Ab dem Zweiten muss noch jemand übrig bleiben.
    if (targets.isEmpty || hit.isNotEmpty && free.length < 2) return;
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.player,
        ability,
        on: player,
        players: targets,
      ),
      (choices) {
        if (choices.isEmpty) return;
        final target = targets[choices.single];
        bull.strings[target] = bull.strings[target]! - 1;
        _first([
          () => _strike(
                target,
                ability,
                player,
                lasting: true,
                () => _lock(bull.card, ability, player, target, 1, from: _time),
              ),
          () {
            final done = bull.strings.entries
                .every((e) => e.value == 0 || !isPlaying(e.key));
            if (done && _laid.contains(bull)) _clear(bull);
          },
          () => _charge(player, leader, {...hit, target}),
        ]);
      },
    );
  }

  // --- Hydra ---------------------------------------------------------------

  void _rear(int player, Card card) {
    const ability = KroneAbility.hydra;
    if (!_canStay(card)) return;
    _layOpen(player, card, ability);
    final hydra = _laid.last;
    hydra.strings.clear();
    _first([
      for (final p in _rivals(player))
        () => _strike(
              p,
              ability,
              player,
              lasting: true,
              () => hydra.strings[p] = 2,
            ),
      () {
        if (hydra.strings.isEmpty && _laid.contains(hydra)) _clear(hydra);
      },
    ]);
  }

  /// Die Hydra, wegen der [player] keine Fähigkeiten hat.
  Laid? _hydraOver(int player) =>
      _unmoved.contains(player) || _isShielded(player)
          ? null
          : _laid
              .where(
                (l) =>
                    l.ability == KroneAbility.hydra &&
                    (l.strings[player] ?? 0) > 0 &&
                    !_effects.any((e) => _hushes(e) && e.card == l.card),
              )
              .firstOrNull;

  /// [player] hat [cards] gelegt: Jede, deren Fähigkeit wegen der Hydra nicht
  /// gewirkt hat, bringt ihn seiner Freiheit näher.
  void _sacrifice(int player, List<Card> cards) {
    if (_hydraOver(player) == null) return;
    final gone = spent;
    final lost = cards
        .where(
          (c) => !gone.contains(c) && !_isBeyondHydra(_own(c)),
        )
        .length;
    if (lost == 0) return;
    for (final l in _laid.toList()) {
      if (l.ability != KroneAbility.hydra) continue;
      final left = (l.strings[player] ?? 0) - lost;
      left > 0 ? l.strings[player] = left : l.strings.remove(player);
      if (l.strings.keys.every((p) => !isPlaying(p))) _clear(l);
    }
  }

  static bool _isBeyondHydra(KroneAbility? ability) =>
      ability == null ||
      ability.isPurelyNegative ||
      ability == KroneAbility.basilisk ||
      ability == KroneAbility.rebel;

  // --- Duellant ------------------------------------------------------------

  /// Am Ende des Stichs darf mit dem Duellanten noch einmal ran, wer schon
  /// gelegt hat, auch wenn er ihn gerade gewinnt. Der Duellant kann schon
  /// liegen oder kommt dafür aus der Hand. Ob jemand gefragt wird.
  bool _offerDuel() {
    const ability = KroneAbility.duelist;
    for (final p in [..._after(_trickWinner), _trickWinner]) {
      if (!isPlaying(p) || _isSkipped(p) || _keepsDuel.contains(p)) continue;
      if (!_trick.any((e) => e.player == p)) continue;
      final duelist = _ready(p, ability).firstOrNull;
      final fresh = duelist == null ? _eventOf(p, ability) : null;
      if (duelist == null && fresh == null) continue;
      final rest = [
        for (final c in _hands[p])
          if (c != fresh) c,
      ];
      if (!situation(p).canPlay(rest)) continue;
      _ask(
        KroneQuestion(
          _decider(p),
          KroneAsk.option,
          ability,
          on: p,
          cards: [if (fresh != null) fresh],
          options: const [
            [1],
          ],
        ),
        (choices) {
          if (choices.isEmpty) {
            _keepsDuel.add(p);
            return _wrapUp();
          }
          if (duelist != null) {
            _useItem(duelist);
          } else {
            _useUp(fresh!, ability);
            _discard(p, ability, [fresh], loss: false);
          }
          _events.add(KroneFeat(p, ability));
          // Ist er jetzt die zuletzt genutzte Fähigkeit, kann der Doppelgänger
          // vielleicht nicht mehr stechen.
          _first([
            () => situation(p).canPlay(_hands[p]) ? _turnTo(p) : _wrapUp(),
          ]);
        },
      );
      return true;
    }
    return false;
  }
}

/// Eine Zeit, die [owner] mit [source] in Gang gesetzt hat, und um wie viele
/// Runden sie sich ändern lässt, mit [only] nur für diesen Spieler.
typedef _Span = ({
  Card source,
  int owner,
  int start,
  List<int> changes,
  int? only,
});
