part of 'round.dart';

/// Pack 7: der Piratenschatz und seine Piraten, dazu alles, was fremde
/// Fähigkeiten lenkt, umlenkt oder nicht gelten lässt.
extension _Pack7 on KroneRound {
  // --- Piratenschatz -------------------------------------------------------

  /// [card] ist der Piratenschatz und wirkt noch.
  bool _isTreasure(Card card) =>
      card == _treasure &&
      !_spent.contains(card) &&
      !_stripped.containsKey(card);

  /// Wer den Piratenschatz gerade hat.
  int? get _treasurer {
    final treasure = _treasure;
    if (treasure == null || !_isTreasure(treasure)) return null;
    final holder = _hands.indexWhere((h) => h.contains(treasure));
    return holder < 0 ? null : holder;
  }

  /// Um so viel höher sind die Karten von [player] mit dem Piratenschatz, und
  /// als so viele mehr dürfen sie zählen.
  (int, int) _boonOf(int player) {
    // Der Namenlose kann auch der Piratenschatz sein, nur eben heimlich.
    if (_treasureOf(player) case final card?
        when card == _nameless &&
            !_isSilenced(player) &&
            !_isBetrayed(player)) {
      return (1, 1);
    }
    if (_treasurer != player ||
        spent.contains(_treasure) ||
        _isSilenced(player) ||
        _isBetrayed(player)) {
      return (0, 0);
    }
    return (
      _ready(player, KroneAbility.gunner).isEmpty ? 1 : 2,
      _ready(player, KroneAbility.boatswain).isEmpty ? 1 : 2,
    );
  }

  /// Der Piratenschatz auf der Hand von [player], ob der echte oder ein
  /// anderer.
  Card? _treasureOf(int player) {
    if (_treasurer == player) return _treasure;
    if (_masks[player] != KroneAbility.pirateTreasure) return null;
    return _hands[player].contains(_nameless) ? _nameless : null;
  }

  /// Der Ausguck von [player] lässt sich den Schatz nicht nehmen. Selbst
  /// hergeben kann er ihn.
  bool _isGuarded(int player) =>
      _acting?.player != player &&
      _acting?.charter == null &&
      _ready(player, KroneAbility.lookout).isNotEmpty;

  /// Ab wann [player] den Piratenschatz weitergeben muss.
  int _dueOf(Hoard hoard) =>
      hoard.due +
      (_ready(hoard.player, KroneAbility.anchorWatch).isEmpty ? 0 : 2);

  /// Wer den Piratenschatz neu hat, behält ihn zwei Runden.
  void _watchTreasure() {
    if (_treasure == null || !_begun) return;
    final holder = _treasurer;
    if (holder == null) {
      _hoard = null;
    } else if (_hoard?.player != holder) {
      _hoard = Hoard(holder, _endOf(holder, 2));
    }
  }

  /// Zu Beginn eines Stichs geht der Piratenschatz vielleicht weiter.
  void _passTreasure() {
    final hoard = _hoard;
    if (hoard == null || _treasurer != hoard.player) return;
    if (_time < _dueOf(hoard)) return;
    final from = hoard.player;
    final to = _rivals(from).firstOrNull;
    if (to == null) return;
    final cards = [_treasure!];
    _move(cards, from, to);
    _events.add(KroneHanded(from, to, 1, cards, KroneAbility.pirateTreasure));
    _first([() => _settle(from)]);
  }

  /// [player] hat den Piratenschatz [card] ausgespielt oder abgelegt.
  void _curse(int player, Card card) {
    const ability = KroneAbility.pirateTreasure;
    _strike(player, ability, player, lasting: true, () {
      final roll = Die.d4.roll(_random);
      _impose(KroneMark.lowered, card, player, player, roll, amount: 2);
      _events.add(KroneCast(player, ability, roll, rounds: roll));
    });
  }

  /// Ein Pirat stiehlt den Schatz, egal wo er ist, und bleibt dann liegen. Der
  /// Kapitänin folgt dafür ein Pirat, der vor jemand anderem liegt.
  void _plunder(int player, Card card, KroneAbility ability, _Step used) {
    final treasure = _treasure;
    if (treasure == null || _stripped.containsKey(treasure)) return;
    void stay() {
      if (!ability.isPirate) return _recruit(player, ability);
      if (!_canStay(card)) return;
      _spent.remove(card);
      _layOpen(player, card, ability);
    }

    // Mehrere Piraten zugleich haben ihn gemeinsam gestohlen.
    if (_plundered == _moves && _hands[player].contains(treasure)) {
      return stay();
    }
    final holder = _hands.indexWhere((h) => h.contains(treasure));
    if (holder == player || holder >= 0 && _isGuarded(holder)) return;
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.option,
        ability,
        on: player,
        options: const [
          [1],
        ],
        to: holder < 0 ? null : holder,
      ),
      (choices) {
        if (choices.isEmpty) return;
        used();
        if (holder < 0) {
          for (final cards in [_trick.table, _pile, _heap]) {
            cards.remove(treasure);
          }
          _spent.remove(treasure);
          _take(player, ability, [treasure]);
          _plundered = _moves;
          return stay();
        }
        _strike(holder, ability, player, () {
          _spent.remove(treasure);
          _give([treasure], holder, player, ability);
          _plundered = _moves;
          stay();
        });
      },
    );
  }

  /// Zur Kapitänin von [player] wechselt ein Pirat, der vor jemand anderem
  /// liegt. Sind es mehrere, sucht er einen aus.
  void _recruit(int player, KroneAbility ability) {
    final pirates = [
      for (final p in _after(player))
        for (final l in _laid)
          if (l.player == p &&
              l.ability.isPirate &&
              !_learned.containsKey(l.card))
            l,
    ];
    if (pirates.isEmpty) return;
    void hire(Laid pirate) {
      final from = pirate.player;
      _strike(from, ability, player, () {
        pirate
          ..player = player
          ..owner = player;
        _events
          ..add(
            KroneFeat(
              player,
              ability,
              target: from,
              cards: [pirate.card],
              other: pirate.ability,
            ),
          )
          ..add(KroneLaid(player, pirate.card));
      });
    }

    if (pirates.length == 1) return hire(pirates.single);
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.cards,
        ability,
        on: player,
        cards: [for (final l in pirates) l.card],
        owners: [for (final l in pirates) l.player],
        single: {for (final l in pirates) l.card},
        optional: false,
      ),
      (choices) => hire(pirates[choices.single]),
    );
  }

  // --- Schiffsratte und Schwarzer Fleck ------------------------------------

  /// Die Schiffsratte kommt beim ersten Mal zurück, vor allen, die sich etwas
  /// aus dem Stich nehmen. War sie die letzte Karte, spielt [owner] weiter.
  void _swimBack(int owner, Card card) {
    const ability = KroneAbility.shipRat;
    _first([
      () {
        if (_swimmers.remove(owner)) _settle(owner);
      },
    ]);
    if (!_trick.table.contains(card)) return;
    _spent.add(card);
    _strike(owner, ability, owner, () {
      _trick.table.remove(card);
      _take(owner, ability, [card]);
    });
  }

  void _mark(int player, Card card, _Step used) {
    const ability = KroneAbility.blackSpot;
    _askPlayer(player, ability, _rivals(player), (target) {
      used();
      _strike(target, ability, player, lasting: true, () {
        if (!_canStay(card)) return;
        _trick.table.remove(card);
        _laid.add(Laid(target, card, ability, _stamp, owner: player));
        _events.add(KroneLaid(target, card));
      });
    });
  }

  /// [winner] hat den Stich gewonnen. Liegt der Schwarze Fleck vor ihm, ist er
  /// im nächsten gesperrt, und ein anderer spielt an.
  void _doom(int winner) {
    const ability = KroneAbility.blackSpot;
    final spot = _laid
        .where((l) => l.player == winner && l.ability == ability)
        .firstOrNull;
    if (spot == null || _lap.unmoved.contains(winner)) return;
    _laid.remove(spot);
    _events.add(KroneGone(winner, spot.card));
    _strike(winner, ability, spot.owner, lasting: true, () {
      _lock(
        spot.card,
        ability,
        spot.owner,
        winner,
        1,
        from: _time + 2,
      );
      _usurper = spot.owner;
    });
  }

  // --- Navigatorin ---------------------------------------------------------

  /// Karten, die gerade für eine Zeit wirken, und wer sie genutzt hat.
  Map<Card, int> _timed() => {
        for (final e in _effects)
          if (!e.isFixed && e.until > _time)
            e.source: e.loan?.player ?? e.owner,
        for (final l in _loans) l.source: l.player,
        if (_ring case final ring?
            when !_spent.contains(ring.card) &&
                _hands[ring.player].contains(ring.card))
          ring.card: ring.player,
        if (_hoard case final hoard? when _treasurer == hoard.player)
          _treasure!: hoard.player,
        if (_haunt case final haunt? when haunt.due < _never)
          _ghost!: haunt.player,
      };

  void _steer(int player, Card card, int factor, _Step used) {
    const ability = KroneAbility.navigator;
    final timed = _timed();
    final cards = sortedCards(timed.keys);
    if (cards.isEmpty) return;
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.cards,
        ability,
        on: player,
        cards: cards,
        owners: [for (final c in cards) timed[c]!],
        single: cards.toSet(),
      ),
      (choices) {
        if (choices.isEmpty) return;
        used();
        _drain(player, ability);
        _discard(player, ability, [card], loss: false);
        final source = cards[choices.single];
        final options = [
          [2 * factor],
          [-2 * factor],
        ];
        _first([() => _settle(player)]);
        _ask(
          KroneQuestion(
            _decider(player),
            KroneAsk.option,
            ability,
            on: player,
            cards: [source],
            owners: [timed[source]!],
            options: options,
            optional: false,
          ),
          (choice) {
            final rounds = options[choice.single].single;
            _prolong(source, rounds);
            _events.add(
              KroneCast(player, ability, 0, rounds: rounds, card: source),
            );
          },
        );
      },
    );
  }

  /// Was [source] bewirkt, dauert [rounds] Runden länger, unter 0 kürzer. Was
  /// darauf erst noch folgt, verschiebt sich. Mit [only] gilt das nur für
  /// diesen Spieler.
  void _prolong(Card source, int rounds, {int? only}) {
    final by = 2 * rounds;
    for (final target in {
      for (final e in _effects)
        if (e.source == source && e.target == (only ?? e.target)) e.target,
    }) {
      final running = [
        for (final (i, e) in _effects.indexed)
          if (e.source == source && e.target == target && !e.isFixed) i,
      ]..sort((a, b) => _effects[a].from.compareTo(_effects[b].from));
      if (running.isEmpty) continue;
      final first = _effects[running.first];
      // Kürzer als gar nicht geht nicht.
      final shift = max(by, max(first.from, _time) - first.until);
      for (final i in running) {
        final e = _effects[i];
        final until = e.until + shift;
        _effects[i] = e.during(
          e.from == first.from ? e.from : e.from + shift,
          until,
        );
        for (final f in _frosts) {
          if (f.source == source && f.until == e.until) f.until = until;
        }
        if (e.mark == KroneMark.resting && _rising[source] == e.until) {
          _rising[source] = until;
        }
      }
    }
    int moved(int at) => max(_time, at + by);
    if (_ring case final ring? when ring.card == source) {
      if (ring.struck) {
        ring.until = moved(ring.until);
      } else {
        ring.free = moved(ring.free);
        ring.until = ring.free + 2 * ring.rounds;
      }
    }
    if (source == _treasure) _hoard?.due = moved(_hoard!.due);
    if (_haunt case final haunt? when source == _ghost && haunt.due < _never) {
      haunt.due = moved(haunt.due);
    }
    for (final loan in _loans) {
      if (loan.source == source) loan.until = moved(loan.until);
    }
  }

  // --- Kaperbrief ----------------------------------------------------------

  /// Hier gibt es nichts, was jemand verhindern könnte.
  static const _harmlessToKeep = {
    KroneAbility.figurehead,
    KroneAbility.wingedShoes,
    KroneAbility.magicMirror,
    KroneAbility.strengthBelt,
    KroneAbility.snakeDagger,
    KroneAbility.worldKey,
    KroneAbility.stringPuller,
    KroneAbility.scholar,
    KroneAbility.dinghy,
    KroneAbility.letterOfMarque,
    KroneAbility.ricochet,
    KroneAbility.seaDog,
    KroneAbility.mindReader,
    KroneAbility.conqueror,
    KroneAbility.duelist,
    KroneAbility.seventhSense,
    KroneAbility.minotaur,
    KroneAbility.archmage,
    KroneAbility.rebel,
  };

  /// Der Kaperbrief von [player], wenn er für [ability] gilt.
  Laid? _charterFor(int player, KroneAbility ability) => ability.isPlace ||
          ability.isPurelyNegative ||
          _harmlessToKeep.contains(ability)
      ? null
      : _ready(player, KroneAbility.letterOfMarque).firstOrNull;

  // --- Meuterer ------------------------------------------------------------

  /// Das kann er lenken. Sirene und Drahtzieher sind stärker als er.
  static bool _isSteerable(KroneAbility ability) =>
      (_Abilities._asksFirst.contains(ability) ||
          _Abilities._alsoSteerable.contains(ability)) &&
      ability != KroneAbility.siren &&
      ability != KroneAbility.stringPuller;

  void _incite(int player, Card card, _Step used) {
    const ability = KroneAbility.mutineer;
    final cards = [
      for (final c in _gifted(_rivals(player)))
        if (_isSteerable(_own(c)!)) c,
    ];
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
        if (choices.isEmpty || !_canStay(card)) return;
        used();
        _spent.remove(card);
        _layOpen(player, card, ability);
        final aim = cards[choices.single];
        _laid.last.aim = aim;
        _events.add(KroneFeat(player, ability, cards: [aim]));
      },
    );
  }

  /// Wartet ein Meuterer auf eine der Karten, die [player] gerade gelegt hat,
  /// bestimmt er, was sie tut.
  void _mutiny(int player, List<(Card, KroneAbility)> effects) {
    if (_isShielded(player) || _lap.unmoved.contains(player)) return;
    for (final owner in _rivals(player)) {
      for (final laid in _ready(owner, KroneAbility.mutineer).toList()) {
        final hit = effects
            .where((e) => e.$1 == laid.aim && _isSteerable(e.$2))
            .firstOrNull;
        if (hit == null || _pulled.containsKey(hit.$1)) continue;
        final (card, ability) = hit;
        _useItem(laid);
        _strike(player, KroneAbility.mutineer, owner, () {
          _pulled[card] = owner;
          _mutinied.add(card);
          _events.add(
            KroneFeat(
              owner,
              KroneAbility.mutineer,
              target: player,
              other: ability,
            ),
          );
        });
        return;
      }
    }
  }

  // --- Seebär --------------------------------------------------------------

  /// Die Höhe, die dem zu stechenden Zug auf seinen Karten steht. Höher als
  /// jetzt ist sie nie, und für die eigenen Karten von [player] bleibt sie.
  Rank? _bareRank(int player) {
    final beat = toBeat;
    if (beat == null || beat.player == player) return null;
    final counts = <Rank, int>{};
    for (final c in beat.cards) {
      counts[c.rank] = (counts[c.rank] ?? 0) + 1;
    }
    final printed = counts.entries.reduce((a, b) {
      final byCount = a.value.compareTo(b.value);
      return byCount > 0 || byCount == 0 && a.key < b.key ? a : b;
    }).key;
    return printed < beat.rank ? printed : beat.rank;
  }

  /// [player] käme an die Reihe und kann vorher den Seebären ablegen. Bis der
  /// nächste Stich beginnt, stört ihn dann nichts, was die anderen gerade
  /// bewirken. Will er nicht, folgt [then]. Ob er gefragt wird.
  bool _offerDog(int player, _Step then) {
    const ability = KroneAbility.seaDog;
    if (!isPlaying(player) || _lap.dogAsked.contains(player)) return false;
    final dog = _laid
        .where(
          (l) =>
              l.player == player &&
              l.ability == ability &&
              !spent.contains(l.card),
        )
        .firstOrNull;
    if (dog == null) return false;
    final hampered = _isHampered(player);
    final now = situation(player);
    _lap.unmoved.add(player);
    final plays = _isSilenced(player) || _isResting(player)
        ? const <KronePlay>[]
        : situation(player).plays(_hands[player]);
    _lap.unmoved.remove(player);
    // Kann er auch mit ihm nichts legen, ist er nicht dran.
    if (plays.isEmpty) return false;
    final helps = hampered || plays.any((p) => now.readings(p.cards).isEmpty);
    _lap.dogAsked.add(player);
    _ask(
      KroneQuestion(
        player,
        KroneAsk.option,
        ability,
        // Ob ihn gerade etwas stört.
        options: [
          [helps ? 1 : 0],
        ],
      ),
      (choices) {
        if (choices.isEmpty) return then();
        _useItem(dog);
        _lap.unmoved.add(player);
        _events.add(KroneFeat(player, ability));
        _turnTo(player);
      },
    );
    return true;
  }

  /// Ob [player] gerade etwas schadet, was die anderen bewirkt haben.
  bool _isHampered(int player) =>
      _puppetOf(player) != null ||
      _hydraOver(player) != null ||
      _passageOver(player) != null ||
      _leadOn(player) > 0 ||
      _effects.any(
        (e) =>
            e.mark.isHarmful &&
            e.owner != player &&
            !e.isFixed &&
            _applies(e, player),
      ) ||
      _lifts.any(
        (l) =>
            l.owner != player &&
            l.amount < 0 &&
            _hands[player].contains(l.card),
      );

  // --- Riesenpirat ---------------------------------------------------------

  /// Der Riese wurde genutzt: Der Riesenpirat kann ab jetzt nichts mehr.
  void _retireGiant() {
    _giantDone = true;
    _spent.addAll([
      for (final c in kroneDeck)
        if (_own(c) == KroneAbility.giantPirate) c,
    ]);
  }

  // --- Querschläger und Bergecho -------------------------------------------

  /// Diese Fähigkeiten schaden anderen und lassen sich gegen den wenden, der
  /// sie nutzt.
  static const _turnable = {
    KroneAbility.huntress,
    KroneAbility.judge,
    KroneAbility.collector,
    KroneAbility.jailer,
    KroneAbility.fishmonger,
    KroneAbility.breakwater,
    KroneAbility.messageBottle,
    KroneAbility.kraken,
    KroneAbility.maelstrom,
    KroneAbility.siren,
    KroneAbility.curseWeaver,
    KroneAbility.poltergeist,
    KroneAbility.necromancer,
    KroneAbility.ward,
    KroneAbility.reaper,
    KroneAbility.gambler,
    KroneAbility.trapper,
    KroneAbility.coiner,
    KroneAbility.cornucopia,
    KroneAbility.shackle,
    KroneAbility.lodestone,
    KroneAbility.banSeal,
    KroneAbility.twinBlade,
    KroneAbility.schemer,
    KroneAbility.blackSpot,
    KroneAbility.caveIn,
    KroneAbility.echo,
    KroneAbility.leadDwarf,
    KroneAbility.pitLord,
    KroneAbility.blackCat,
    KroneAbility.abyss,
    KroneAbility.tyrant,
  };

  /// Wer [player] mit dem Bergecho getroffen hat; `null`, wenn es niemand mehr
  /// nutzen kann.
  int? _echoOn(int player) => _effects
      .where(
        (e) =>
            e.mark == KroneMark.echoing &&
            _applies(e, player) &&
            isPlaying(e.owner),
      )
      .firstOrNull
      ?.owner;

  /// Schadet [acting] anderen, trifft es mit Bergecho oder Querschläger
  /// vielleicht den, der es nutzt. Sonst folgt [then].
  void _deflect(Acting acting, _Step then) {
    final player = acting.player;
    if (acting.victim != null ||
        acting.harmless ||
        !isPlaying(player) ||
        !_turnable.contains(acting.ability)) {
      return then();
    }
    if (_echoOn(player) case final by? when !_isShielded(player)) {
      return _turnAround(acting, by, KroneAbility.echo);
    }
    if (_lap.unmoved.contains(player)) return then();
    for (final by in _rivals(player)) {
      final item = _ready(by, KroneAbility.ricochet)
          .where((l) => (l.strings[player] ?? 0) > 0)
          .firstOrNull;
      if (item == null) continue;
      _ask(
        KroneQuestion(
          by,
          KroneAsk.option,
          KroneAbility.ricochet,
          options: const [
            [1],
          ],
          to: player,
          cause: acting.ability,
        ),
        (choices) {
          item.strings[player] = 0;
          if (choices.isNotEmpty) {
            _useItem(item);
            return _turnAround(acting, by, KroneAbility.ricochet);
          }
          if (item.strings.values.every((n) => n == 0)) _clear(item);
          // Vielleicht hat noch jemand einen.
          _deflect(acting, then);
        },
      );
      return;
    }
    then();
  }

  /// Statt [acting] nutzt jetzt [by] dieselbe Fähigkeit, und nur gegen den, von
  /// dem sie kam.
  void _turnAround(Acting acting, int by, KroneAbility means) {
    final Acting(:player, :card, :ability) = acting;
    acting.stopped = true;
    _events.add(KroneFeat(by, means, target: player, other: ability));
    if (acting.prevented case final prevented?) {
      prevented();
    } else {
      _useUp(card, ability);
    }
    _acting = Acting(by, card, ability, victim: player)..announced = true;
    void lock(int rounds, {int? from}) => _strike(
          player,
          ability,
          by,
          lasting: true,
          () => _lock(card, ability, by, player, rounds, from: from),
        );
    _first([
      () {
        switch (ability) {
          case KroneAbility.huntress:
            _jumped.clear();
            lock(1, from: _time + 2);
          case KroneAbility.gambler:
            final roll = Die.d6.roll(_random);
            final rounds = roll.isOdd ? 1 : 2;
            _events.add(KroneCast(by, ability, roll, rounds: rounds));
            lock(rounds);
          case KroneAbility.trapper:
            lock(2);
          case KroneAbility.collector:
            _strike(player, ability, by, () {
              final cards = _loose(player).where((c) => c != card).toList();
              if (cards.isEmpty) return;
              _highest(ability, player, by, cards, 1, (best) {
                _give(best, player, by, ability);
                best.forEach(_renew);
              });
            });
          case KroneAbility.necromancer:
            _demandBack(by, card, player);
          case KroneAbility.caveIn:
            _strike(player, ability, by, () => _loseBest(player, by, 1));
          default:
            _act(KronePlayed(by, [card]), card, ability);
        }
      },
      () => _settle(player),
      () => _acting = acting,
    ]);
  }

  /// Der Totenbeschwörer fordert jetzt für [player] von [victim].
  void _demandBack(int player, Card card, int victim) {
    const ability = KroneAbility.necromancer;
    final cards = _distinct([
      for (final p in _after(player)) ..._loose(p).where((c) => c != card),
    ]);
    if (cards.isEmpty) return;
    _ask(
      KroneQuestion(
        player,
        KroneAsk.cards,
        ability,
        cards: cards,
        single: cards.toSet(),
        to: victim,
      ),
      (choices) {
        if (choices.isEmpty) return;
        final named = cards[choices.single];
        _strike(victim, ability, player, () {
          final match = _loose(victim)
              .where((c) => c != card && kroneSameCard(named, c))
              .take(1)
              .toList();
          _events.add(
            KroneClaimed(player, victim, named, hit: match.isNotEmpty),
          );
          if (match.isEmpty) return;
          _surrender(ability, victim, player, match, 1, (given) {
            _give(given, victim, player, ability);
            given.forEach(_renew);
          });
        });
      },
    );
  }
}
