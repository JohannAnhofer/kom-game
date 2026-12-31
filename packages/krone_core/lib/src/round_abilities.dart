part of 'round.dart';

/// Was die Fähigkeiten bewirken.
extension _Abilities on KroneRound {
  // --- Gemeinsames ---------------------------------------------------------

  /// Wer für [player] entscheidet, was seine Fähigkeiten tun.
  int _decider(int player) {
    if (_acting case Acting(player: final p, :final puller?) when p == player) {
      return puller;
    }
    return _puppetOf(player)?.owner ?? player;
  }

  bool _isKlabauter(Card card) =>
      kroneAbilityOf(card) == KroneAbility.klabauter && !_spent.contains(card);

  bool _isBurden(Card card) =>
      kronePurelyNegative(card) && !_spent.contains(card);

  /// Handkarten von [player], die er hergeben kann, wenn er muss.
  List<Card> _loose(int player) => _exposed(player)
      .where((c) => !_isKlabauter(c) && !(c == _treasure && _isGuarded(player)))
      .toList();

  /// Handkarten, von denen sich [player] freiwillig trennen darf.
  List<Card> _spare(int player) {
    final now = situation(player);
    return _hands[player]
        .where((c) => !_isBurden(c) && !_isBeyond(c) && !now.isBanned(c))
        .toList();
  }

  /// 2, wenn die Schwarzmagierin [ability] von [player] verdoppelt.
  int _factor(int player, KroneAbility ability) =>
      ability.doubles && _acting?.victim == null && _darkMageOf(player) != null
          ? 2
          : 1;

  Laid? _darkMageOf(int player) =>
      _ready(player, KroneAbility.darkMage).firstOrNull;

  /// [card] hat mit [ability] gewirkt.
  void _useUp(Card card, KroneAbility ability) {
    if (_own(card) != KroneAbility.doppelganger) _spent.add(card);
    _note(card, ability);
    final acting = _acting;
    if (acting == null || acting.card != card) return;
    acting.used = true;
    if (acting.charter case final charter? when _laid.contains(charter)) {
      _useItem(charter);
    }
  }

  /// Die Schwarzmagierin von [player] ist verbraucht, wenn sie [ability]
  /// verdoppelt hat. Bringt das Verdoppeln nichts, wartet sie weiter.
  void _drain(int player, KroneAbility ability, {bool when = true}) {
    if (!when || _factor(player, ability) == 1) return;
    final darkMage = _darkMageOf(player)!;
    _laid.remove(darkMage);
    _events.add(KroneGone(player, darkMage.card, doubled: ability));
  }

  /// Die Fähigkeit von [card] ist wieder da, wenn sie erneuert werden kann.
  void _renew(Card card) {
    _learned.remove(card);
    final ability = _own(card);
    if (ability == null || ability.once) return;
    if (ability == KroneAbility.giantPirate && _giantDone) return;
    _spent.remove(card);
    if (ability == KroneAbility.necromancer) _necromancerUses = 0;
  }

  /// [by] von [attacker] soll [victim] treffen: [hit], außer etwas schützt ihn.
  /// Was dauert ([lasting]), trifft ihn trotzdem, sobald der Schutz vorbei ist.
  void _strike(
    int victim,
    KroneAbility by,
    int attacker,
    _Step hit, {
    bool lasting = false,
    _Step? blocked,
  }) {
    if (!isPlaying(victim) && !_swimmers.contains(victim)) return;
    if (_acting case final acting?
        when acting.player == attacker && acting.isRelentless) {
      return hit();
    }
    final immune = (victim == attacker || by.isPurelyNegative) &&
        _has(victim, KroneMark.immune);
    if (immune || _isShielded(victim) && !lasting) {
      _events.add(KroneBlocked(victim, by));
      blocked?.call();
      return;
    }
    final maid = _isShielded(victim)
        ? null
        : _ready(victim, KroneAbility.figurehead).firstOrNull;
    if (maid == null) return hit();
    _ask(
      KroneQuestion(
        victim,
        KroneAsk.option,
        KroneAbility.figurehead,
        options: const [
          [1],
        ],
        to: attacker,
        cause: by,
      ),
      (choices) {
        if (choices.isEmpty) return hit();
        final roll = Die.d4.roll(_random);
        _spent.add(maid.card);
        _effects.add(
          Effect(
            KroneMark.shielded,
            source: maid.card,
            owner: victim,
            target: victim,
            start: _stamp,
            from: _time,
            until: _endOf(victim, kroneOneAsFive(roll)),
          ),
        );
        _events.add(KroneShielded(victim, by, roll));
        blocked?.call();
      },
    );
  }

  /// Zu welchem Stich gehört, was gerade geschieht. Eine Nebenrunde ist ein
  /// eigener, auch wenn dabei keine Zeit vergeht.
  int get _stamp => 2 * _time + (_side == null ? 0 : 1);

  /// Wann [target] das nächste Mal dran wäre.
  int _nextTurn(int target) => _time + (hasActed(target) ? 1 : 0);

  /// Wann [rounds] Runden ab dann um sind. In einer Nebenrunde ist der Stich
  /// dieser Runde schon vorbei und zählt nicht mehr.
  int _endOf(int target, int rounds) =>
      _later(_side == null ? _nextTurn(target) : _time + 1) + 2 * rounds;

  /// Eine Wirkung für [rounds] Runden, ab dem nächsten Mal, wo [target] dran
  /// wäre, oder ab [from].
  Effect _impose(
    KroneMark mark,
    Card source,
    int owner,
    int target,
    int rounds, {
    int? from,
    int amount = 0,
    Card? card,
    bool jailed = false,
    bool petrifies = false,
  }) {
    if (mark.isHarmful && !petrifies && !_isHalted) {
      final shorter = max(1, rounds - _placeOf(target, KroneAbility.hotSpring));
      if (shorter < rounds) {
        rounds = shorter;
        _first([
          () => _events.add(KroneFeat(target, KroneAbility.hotSpring)),
        ]);
      }
    }
    final effect = Effect(
      mark,
      source: source,
      owner: owner,
      target: target,
      start: _stamp,
      from: from ?? _nextTurn(target),
      until: from == null ? _endOf(target, rounds) : _later(from) + 2 * rounds,
      amount: amount,
      card: card,
      jailed: jailed,
      petrifies: petrifies,
    );
    _effects.add(effect);
    return effect;
  }

  /// [from] muss [to] [count] der [cards] geben und dazu alle [sure]. Mit der
  /// Schmugglerin dürfen es auch andere sein, nur keine negativen.
  void _surrender(
    KroneAbility? ability,
    int from,
    int to,
    List<Card> cards,
    int count,
    void Function(List<Card>) then, {
    List<Card> sure = const [],
  }) {
    final now = situation(from);
    final forged = (ability?.kinds.contains(KroneKind.demand) ?? false) &&
        _exposed(from).any((c) => now.abilityOf(c) == KroneAbility.smuggler);
    if (forged) {
      final asked = {...sure, ...cards};
      cards = [
        for (final c in _loose(from))
          if (asked.contains(c) ||
              _spent.contains(c) ||
              !(_own(c)?.isNegative ?? false))
            c,
      ];
      count += sure.length;
      sure = const [];
    }
    if (cards.length <= count ||
        cards.every((c) => kroneSameCard(cards[0], c))) {
      return then([...sure, ...cards.take(count)]);
    }
    _ask(
      KroneQuestion(
        from,
        KroneAsk.gift,
        ability,
        cards: cards,
        to: to,
        count: count,
        cause: forged ? KroneAbility.smuggler : null,
        optional: false,
      ),
      (choices) => then([...sure, for (final i in choices) cards[i]]),
    );
  }

  /// Ruft [then] mit den [count] höchsten der [cards] von [from] auf. Stehen
  /// gleich hohe zur Wahl, entscheidet vorher [from].
  void _highest(
    KroneAbility? ability,
    int from,
    int to,
    List<Card> cards,
    int count,
    void Function(List<Card>) then,
  ) {
    final hand = cards.toList()..sort((a, b) => _byRank(b, a));
    if (hand.length <= count) {
      return _surrender(ability, from, to, hand, hand.length, then);
    }
    final rank = _rankOf(hand[count - 1]);
    final sure = hand.where((c) => _rankOf(c) > rank).toList();
    final tied = hand.where((c) => _rankOf(c) == rank).toList();
    _surrender(
      ability,
      from,
      to,
      tied,
      count - sure.length,
      then,
      sure: sure,
    );
  }

  void _payTribute({required int from, required int to, required int count}) =>
      _highest(
        null,
        from,
        to,
        [
          for (final c in _hands[from])
            if (!kronePurelyNegative(c) && !kroneUntouchable(c)) c,
        ],
        count,
        (cards) {
          _move(cards, from, to);
          _events.add(KroneTribute(from, to, cards.length, cards));
        },
      );

  void _give(List<Card> cards, int from, int to, KroneAbility ability) {
    _move(cards, from, to);
    _events.add(KroneHanded(from, to, cards.length, cards, ability));
  }

  /// [player] legt [cards] ab. Ist es ein Verlust ([loss]), kann der
  /// Stolleneinsturz folgen.
  void _discard(
    int player,
    KroneAbility ability,
    List<Card> cards, {
    bool loss = true,
  }) {
    final cursed = cards.where(_isTreasure).toList();
    _record(cards, player, null, discarded: true);
    _hands[player].removeWhere(cards.contains);
    _unstore(cards);
    _heap.addAll(cards);
    _events.add(KroneDiscarded(player, ability, cards));
    for (final card in cursed) {
      _spent.add(card);
      _first([() => _curse(player, card)]);
    }
    _foresee(player, cards);
    if (_acting == null) _first([_fulfill]);
    if (loss) _fall(player);
  }

  /// Eine Frage nach einem der Mitspieler von [player].
  void _askPlayer(
    int player,
    KroneAbility ability,
    List<int> players,
    void Function(int target) then, {
    int factor = 1,
  }) {
    if (players.isEmpty) return;
    // Umgelenkt kann sie nur einen treffen.
    if (_acting?.victim != null) return then(players.single);
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.player,
        ability,
        on: player,
        players: players,
        limit: factor,
        optional: !ability.isForced,
      ),
      (choices) {
        if (choices.isNotEmpty) then(players[choices.single]);
      },
    );
  }

  /// Eine Frage mit [options], eine davon ist zu wählen.
  void _askOption(
    int player,
    KroneAbility ability,
    List<List<int>> options,
    void Function(int choice) then, {
    bool optional = false,
  }) =>
      _ask(
        KroneQuestion(
          _decider(player),
          KroneAsk.option,
          ability,
          on: player,
          options: options,
          optional: optional,
        ),
        (choices) {
          if (choices.isNotEmpty) then(choices.single);
        },
      );

  /// Alle verschiedenen der [cards], ohne zu verraten, aus welchem Pack die
  /// Zahlen sind.
  List<Card> _distinct(Iterable<Card> cards) {
    final result = <Card>[];
    for (final c in sortedCards(cards)) {
      if (!result.any((other) => kroneSameCard(other, c))) {
        result.add(kroneDeck.firstWhere((other) => kroneSameCard(other, c)));
      }
    }
    return result;
  }

  /// Alle Karten auf den Händen von [players], die noch eine Fähigkeit haben,
  /// die sich beeinflussen lässt.
  List<Card> _gifted(Iterable<int> players) {
    final gone = spent;
    return sortedCards([
      for (final p in players)
        for (final c in _exposed(p))
          if (_own(c) != null && !gone.contains(c) && !kronePurelyNegative(c))
            c,
    ]);
  }

  void _take(int player, KroneAbility ability, List<Card> cards) {
    _record(cards, null, player);
    // Kommt er auf eine Hand zurück, würfelt niemand mehr um ihn.
    if (cards.contains(_nameless)) _onStage = null;
    _hands[player] = [..._hands[player], ...cards]..sort(_byRank);
    _events.add(KroneTaken(player, ability, cards));
  }

  /// [card] bleibt mit [ability] vor [player] liegen.
  void _layOpen(int player, Card card, KroneAbility ability) {
    _trick.table.remove(card);
    _note(card, ability);
    final laid = Laid(player, card, ability, _stamp);
    _string(laid);
    final lies = _isLaid(card);
    _laid.add(laid);
    if (!lies) _events.add(KroneLaid(player, card));
  }

  /// Bei diesen zählt [laid] für jeden Mitspieler einzeln.
  void _string(Laid laid) {
    final times = switch (laid.ability) {
      KroneAbility.stringPuller ||
      KroneAbility.minotaur ||
      KroneAbility.hydra =>
        2,
      KroneAbility.ricochet => 1,
      _ => 0,
    };
    if (times == 0) return;
    laid.strings
      ..clear()
      ..addAll({for (final p in _rivals(laid.player)) p: times});
  }

  bool _isLaid(Card card) => _laid.any((l) => l.card == card);

  /// [card] ist noch im Stich oder liegt mit einer anderen Fähigkeit schon vor
  /// ihrem Besitzer.
  bool _canStay(Card card) =>
      _trick.table.contains(card) ||
      _isLaid(card) ||
      card == _nameless && _onStage != null;

  void _useItem(Laid item, [int times = 1]) {
    item.uses -= times;
    if (item.uses <= 0) {
      _laid.remove(item);
      _endMagic(item.card);
    }
    _events.add(KroneItemUsed(item.player, item.card, item.uses));
  }

  // --- Eingreifen ----------------------------------------------------------

  /// Hier beginnt die Fähigkeit mit einer Frage an den, der sie nutzt. Erst
  /// seine Antwort lässt sie wirken.
  static const _asksFirst = {
    KroneAbility.huntress,
    KroneAbility.jailer,
    KroneAbility.judge,
    KroneAbility.fishmonger,
    KroneAbility.breakwater,
    KroneAbility.loadmaster,
    KroneAbility.messageBottle,
    KroneAbility.siren,
    KroneAbility.curseWeaver,
    KroneAbility.poltergeist,
    KroneAbility.ward,
    KroneAbility.shellGamer,
    KroneAbility.coiner,
    KroneAbility.graveRobber,
    KroneAbility.shackle,
    KroneAbility.goldenScepter,
    KroneAbility.banSeal,
    KroneAbility.twinBlade,
    KroneAbility.schemer,
    KroneAbility.masterBuilder,
    KroneAbility.lookout,
    KroneAbility.boatswain,
    KroneAbility.gunner,
    KroneAbility.anchorWatch,
    KroneAbility.captain,
    KroneAbility.mutineer,
    KroneAbility.blackSpot,
    KroneAbility.echo,
    KroneAbility.blackCat,
    KroneAbility.secretSociety,
    KroneAbility.tallier,
    KroneAbility.seer,
    KroneAbility.tyrant,
  };

  /// Sie wirken erst am Ende des Stichs, ebenso alle Orte.
  static const _claiming = {
    KroneAbility.thief,
    KroneAbility.revenant,
    KroneAbility.darkMage,
    KroneAbility.fence,
    KroneAbility.shipRat,
    KroneAbility.seaDog,
  };

  /// Sie haben schon beim Legen gewirkt.
  static const _done = {
    KroneAbility.guard,
    KroneAbility.dragon,
    KroneAbility.willOWisp,
  };

  static bool _isLate(KroneAbility ability) =>
      _claiming.contains(ability) || ability.isPlace;

  /// Außer den [_asksFirst] gibt es auch bei ihnen etwas zu bestimmen.
  static const _alsoSteerable = {
    KroneAbility.thief,
    KroneAbility.revenant,
    KroneAbility.fence,
    KroneAbility.willOWisp,
    KroneAbility.gambler,
    KroneAbility.kraken,
    KroneAbility.maelstrom,
    KroneAbility.warlock,
    KroneAbility.reaper,
    KroneAbility.cornucopia,
    KroneAbility.lodestone,
    KroneAbility.cook,
    KroneAbility.goldDwarf,
    KroneAbility.leadDwarf,
    KroneAbility.silverDwarf,
    KroneAbility.ironDwarf,
  };

  /// Ohne Karten auf der Hand bringen sie nichts mehr.
  static const _needsHand = {
    KroneAbility.figurehead,
    KroneAbility.wingedShoes,
    KroneAbility.magicMirror,
    KroneAbility.strengthBelt,
    KroneAbility.snakeDagger,
    KroneAbility.worldKey,
    KroneAbility.stringPuller,
    KroneAbility.warlock,
    KroneAbility.warBanner,
    KroneAbility.berserkerAxe,
    KroneAbility.kraken,
    KroneAbility.maelstrom,
    KroneAbility.cornucopia,
    KroneAbility.lodestone,
    KroneAbility.graveRobber,
    KroneAbility.goldenScepter,
    KroneAbility.spy,
    KroneAbility.scholar,
    KroneAbility.cook,
    KroneAbility.lookout,
    KroneAbility.boatswain,
    KroneAbility.gunner,
    KroneAbility.anchorWatch,
    KroneAbility.captain,
    KroneAbility.dinghy,
    KroneAbility.letterOfMarque,
    KroneAbility.mutineer,
    KroneAbility.ricochet,
    KroneAbility.goldDwarf,
    KroneAbility.silverDwarf,
    KroneAbility.pitLord,
    KroneAbility.rockfall,
    KroneAbility.mindReader,
    KroneAbility.secretSociety,
    KroneAbility.secretPassage,
    KroneAbility.privyCouncil,
    KroneAbility.seventhSense,
    KroneAbility.tallier,
    KroneAbility.rebel,
    KroneAbility.seer,
    KroneAbility.conqueror,
    KroneAbility.duelist,
    KroneAbility.archmage,
    KroneAbility.minotaur,
  };

  /// Lässt [ability] wirken, wenn der Runenschild sie nicht verhindert.
  void _perform(KronePlayed played, Card card, KroneAbility ability) {
    final player = played.player;
    if (_needsHand.contains(ability) && !isPlaying(player)) return;
    final acting = _acting = Acting(
      player,
      card,
      ability,
      puller: _pulled[card],
      charter: _charterFor(player, ability),
    );
    void act() => _act(played, card, ability);
    _first([
      () {
        if (_done.contains(ability) ||
            _isLate(ability) ||
            ability.isStatue ||
            ability == KroneAbility.basilisk) {
          acting.announced = true;
          act();
        } else if (_asksFirst.contains(ability) &&
            (ability != KroneAbility.huntress || _jumped.isEmpty)) {
          act();
        } else {
          _announce(acting, act);
        }
      },
      () => _offerEncore(played, acting),
      () => _acting = null,
    ]);
  }

  /// Hat jemand den Runenschild, sehen alle, was gleich geschieht. Nur ihn
  /// selbst fragt der Tisch, ob er es verhindert, sonst folgt [then].
  void _announce(Acting acting, _Step then, [int? target]) {
    acting.announced = true;
    if (acting.ability.isStatue && acting.charter == null) {
      final next = then;
      then = () => _counterStatue(acting, next, [..._rivals(acting.player)]);
    }
    if (acting.isRelentless) return then();
    final next = then;
    then = () => _deflect(acting, next);
    final gone = spent;
    final (holder, shield) = [
          for (final (p, hand) in _hands.indexed)
            for (final c in hand)
              if (_own(c) == KroneAbility.runeShield && !gone.contains(c))
                (p, c),
        ].firstOrNull ??
        (null, null);
    if (holder == null || shield == null) return then();
    _events.add(KroneAnnounced(acting.player, acting.ability, target));
    // Sich selbst hilft man damit nur gegen Negatives.
    if (_isLocked(holder) ||
        situation(holder).abilityOf(shield) == null ||
        holder == acting.player && !acting.ability.isNegative) {
      return then();
    }
    _ask(
      KroneQuestion(
        holder,
        KroneAsk.option,
        KroneAbility.runeShield,
        options: const [
          [1],
        ],
        players: [if (target != null) target],
        to: acting.player,
        cause: acting.ability,
      ),
      (choices) {
        if (choices.isEmpty) return then();
        _spent.add(shield);
        _discard(holder, KroneAbility.runeShield, [shield], loss: false);
        acting.stopped = true;
        _events.add(
          KroneFeat(
            holder,
            KroneAbility.runeShield,
            target: acting.player,
            other: acting.ability,
          ),
        );
        if (acting.prevented case final prevented?) {
          prevented();
        } else {
          _useUp(acting.card, acting.ability);
        }
        _first([() => _settle(holder)]);
      },
    );
  }

  /// Wer den Drahtzieher vor sich hat, darf eine der [effects] lenken, die
  /// [player] gerade ausgespielt hat.
  void _pull(int player, List<(Card, KroneAbility)> effects) {
    _pulled.clear();
    _mutinied.clear();
    if (!isPlaying(player) ||
        _isShielded(player) ||
        _lap.unmoved.contains(player)) {
      return;
    }
    final some = [
      for (final e in effects)
        if (_asksFirst.contains(e.$2) || _alsoSteerable.contains(e.$2)) e,
    ];
    if (some.isEmpty) return;
    for (final owner in _rivals(player)) {
      final laid = _ready(owner, KroneAbility.stringPuller)
          .where((l) => (l.strings[player] ?? 0) > 0)
          .firstOrNull;
      if (laid == null) continue;
      _ask(
        KroneQuestion(
          owner,
          KroneAsk.cards,
          KroneAbility.stringPuller,
          to: player,
          cards: [for (final (c, _) in some) c],
          single: {for (final (c, _) in some) c},
          options: [
            for (final (_, ability) in some) [ability.index],
          ],
        ),
        (choices) {
          laid.strings[player] =
              choices.isEmpty ? laid.strings[player]! - 1 : 0;
          if (laid.strings.values.every((n) => n == 0)) _clear(laid);
          if (choices.isEmpty) return;
          final (card, ability) = some[choices.single];
          _strike(player, KroneAbility.stringPuller, owner, () {
            _pulled[card] = owner;
            _events.add(
              KroneFeat(
                owner,
                KroneAbility.stringPuller,
                target: player,
                other: ability,
              ),
            );
          });
        },
      );
      return;
    }
  }

  /// [player] hat [owner] gestochen und tappt vielleicht in dessen Falle.
  void _spring(int owner, int player) {
    if (_lap.unmoved.contains(player)) return;
    final trap = _traps.where((t) => t.owner == owner).firstOrNull;
    if (trap == null) return;
    _traps.remove(trap);
    _strike(
      player,
      KroneAbility.trapper,
      owner,
      lasting: true,
      () => _lock(
        trap.source,
        KroneAbility.trapper,
        owner,
        player,
        trap.rounds,
      ),
    );
  }

  /// [player] hat [victim] gestochen und kann den Schlangendolch nutzen.
  void _stab(int player, int victim) {
    if (!isPlaying(player) || !isPlaying(victim)) return;
    if (_lap.unmoved.contains(victim)) return;
    final target = _echoOn(player) == null ? victim : player;
    final dagger = _ready(player, KroneAbility.snakeDagger).firstOrNull;
    if (dagger == null) return;
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.option,
        KroneAbility.snakeDagger,
        on: player,
        to: victim,
        options: [
          for (var n = 1; n <= dagger.uses; n++) [n],
        ],
      ),
      (choices) {
        if (choices.isEmpty) return;
        final times = choices.single + 1;
        _useItem(dagger, times);
        _strike(
          target,
          KroneAbility.snakeDagger,
          player,
          lasting: true,
          () => _lock(
            dagger.card,
            KroneAbility.snakeDagger,
            player,
            target,
            times,
          ),
        );
      },
    );
  }

  /// [target] ist ab dem nächsten Mal oder ab [from] [rounds] Runden gesperrt.
  void _lock(
    Card card,
    KroneAbility ability,
    int owner,
    int target,
    int rounds, {
    int? from,
  }) {
    _impose(KroneMark.locked, card, owner, target, rounds, from: from);
    _events.add(
      KroneJailed(owner, target, 0, ability: ability, rounds: rounds),
    );
  }

  // --- Beim Ausspielen -----------------------------------------------------

  /// [ability] von [card] wirkt, die gerade mit [played] gelegt wurde.
  void _act(KronePlayed played, Card card, KroneAbility ability) {
    final player = played.player;
    final factor = _factor(player, ability);
    void used() => _useUp(card, ability);
    void drain() => _drain(player, ability);
    switch (ability) {
      case KroneAbility.guard || KroneAbility.dragon:
        used();
      case _ when _isLate(ability):
        _claims.add(Claim(ability, card, played, _pulled[card]));
      case KroneAbility.huntress:
        _hunt(player, card, factor, used);
      case KroneAbility.jailer:
        // Ohne Karten auf der Hand endet die Wirkung sofort.
        if (!isPlaying(player)) return;
        _askPlayer(player, ability, _rivals(player), (target) {
          used();
          _strike(target, ability, player, lasting: true, () {
            drain();
            final roll = Die.d6.roll(_random);
            _impose(
              KroneMark.locked,
              card,
              player,
              target,
              roll * factor,
              jailed: true,
            );
            _events.add(
              KroneJailed(player, target, roll, rounds: roll * factor),
            );
          });
        });
      case KroneAbility.judge:
        _judge(player, card, factor, used);
      case KroneAbility.fishmonger:
        _barter(player, card, factor, used);
      case KroneAbility.figurehead ||
            KroneAbility.wingedShoes ||
            KroneAbility.magicMirror ||
            KroneAbility.strengthBelt ||
            KroneAbility.snakeDagger ||
            KroneAbility.worldKey ||
            KroneAbility.stringPuller ||
            KroneAbility.dinghy ||
            KroneAbility.letterOfMarque ||
            KroneAbility.ricochet ||
            KroneAbility.mindReader ||
            KroneAbility.conqueror ||
            KroneAbility.duelist ||
            KroneAbility.seventhSense ||
            KroneAbility.minotaur:
        if (_canStay(card)) _layOpen(player, card, ability);
      case KroneAbility.blackCat:
        _askPlayer(player, ability, _rivals(player), (target) {
          used();
          _strike(target, ability, player, lasting: true, () {
            drain();
            final roll = Die.d4.roll(_random);
            final rounds = kroneOneAsFive(roll) * factor;
            _impose(KroneMark.fewer, card, player, target, rounds, amount: 2);
            _events.add(
              KroneCast(player, ability, roll, rounds: rounds, target: target),
            );
          });
        });
      case KroneAbility.secretSociety:
        _rally(player, card, factor, used);
      case KroneAbility.secretPassage:
        _infiltrate(player, card, factor, used);
      case KroneAbility.privyCouncil:
        used();
        drain();
        final roll = Die.d4.roll(_random);
        final rounds = roll * factor;
        _impose(KroneMark.presiding, card, player, player, rounds);
        _events.add(KroneCast(player, ability, roll, rounds: rounds));
      case KroneAbility.abyss:
        _swallow(player, factor, used);
      case KroneAbility.tallier:
        _payOut(player, card, factor, used);
      case KroneAbility.rebel:
        used();
        _revolt(player);
      case KroneAbility.seer:
        _prophesy(player, card, factor, used);
      case KroneAbility.tyrant:
        _demandGifted(player, 4 * factor, used);
      case KroneAbility.archmage:
        _study(player, card);
      case KroneAbility.hydra:
        _rear(player, card);
      case KroneAbility.lookout ||
            KroneAbility.boatswain ||
            KroneAbility.gunner ||
            KroneAbility.anchorWatch ||
            KroneAbility.captain:
        _plunder(player, card, ability, used);
      case KroneAbility.mutineer:
        _incite(player, card, used);
      case KroneAbility.blackSpot:
        _mark(player, card, used);
      case KroneAbility.echo:
        _askPlayer(player, ability, _rivals(player), (target) {
          used();
          _strike(target, ability, player, lasting: true, () {
            drain();
            final roll = Die.d4.roll(_random);
            final rounds = kroneOneAsFive(roll) * factor;
            _impose(KroneMark.echoing, card, player, target, rounds);
            _events.add(
              KroneCast(player, ability, roll, rounds: rounds, target: target),
            );
          });
        });
      case KroneAbility.goldDwarf ||
            KroneAbility.leadDwarf ||
            KroneAbility.silverDwarf ||
            KroneAbility.ironDwarf:
        _statue(player, card, ability, factor);
      case KroneAbility.pitLord:
        _usurp(player, card, factor, used);
      case KroneAbility.rockfall:
        used();
        drain();
        final roll = Die.d4.roll(_random);
        final rounds = roll * factor;
        _impose(KroneMark.raging, card, player, player, rounds);
        _events.add(KroneCast(player, ability, roll, rounds: rounds));
      case KroneAbility.scholar:
        _layOpen(player, card, ability);
        _laid.last.doubled = factor > 1;
        drain();
      case KroneAbility.breakwater:
        _break(player, card, factor, used);
      case KroneAbility.loadmaster:
        _bury(player, card, used, between: false);
      case KroneAbility.messageBottle:
        _bestow(player, card, factor, used);
      case KroneAbility.kraken:
        _rob(player, factor, used);
      case KroneAbility.maelstrom:
        _whirl(player, factor, used);
      case KroneAbility.siren:
        if (!isPlaying(player)) return;
        _askPlayer(player, ability, _rivals(player), (target) {
          used();
          _strike(target, ability, player, () {
            drain();
            _puppet = Puppet(card, player, target, _stamp, factor);
            _events.add(
              KronePuppet(player, target, _exposed(target), tricks: factor),
            );
          });
        }, factor: factor);
      case KroneAbility.apprentice:
        used();
        void sleep() {
          final roll = Die.d4.roll(_random);
          _impose(KroneMark.locked, card, player, player, roll);
          _events.add(KroneJailed(player, player, roll, ability: ability));
        }
        // Auch ohne Karten muss man die Sperre noch abwarten.
        isPlaying(player)
            ? _strike(player, ability, player, sleep, lasting: true)
            : sleep();
      case KroneAbility.curseWeaver:
        _askPlayer(player, ability, _rivals(player), (target) {
          used();
          _strike(
            target,
            ability,
            player,
            lasting: true,
            () {
              drain();
              _throwTwo(player, ability, factor, (amount, rounds) {
                _impose(
                  KroneMark.lowered,
                  card,
                  player,
                  target,
                  rounds,
                  amount: amount,
                );
                _events.add(KroneShifted(player, target, -amount, rounds));
              });
            },
          );
        });
      case KroneAbility.warlock:
        used();
        drain();
        _throwTwo(player, ability, factor, (amount, rounds) {
          _impose(
            KroneMark.raised,
            card,
            player,
            player,
            rounds,
            from: _time + 2,
            amount: amount,
          );
          _events.add(KroneShifted(player, player, amount, rounds));
        });
      case KroneAbility.poltergeist:
        // Auch sich selbst kann man als Ersten bestimmen.
        final turned = _acting?.victim != null;
        final all = [
          ..._rivals(player),
          if (isPlaying(player) && !turned) player,
        ];
        _askPlayer(player, ability, all, (target) {
          used();
          drain();
          final after = [target, if (!turned) ..._after(target)];
          _freeze(Frost(card, player, _stamp, after, factor));
        });
      case KroneAbility.willOWisp:
        used();
        final ranks = [
          for (final r in Rank.values)
            if (r < Rank.two) [r.index],
        ];
        _askOption(player, ability, ranks, (choice) {
          _trick.forced = (player, _stamp);
          _events.add(KroneHeight(player, Rank.values[ranks[choice].single]));
        });
      case KroneAbility.ward:
        _ward(player, card, factor, used);
      case KroneAbility.reaper:
        _devour(player, factor, used);
      case KroneAbility.spy:
        _spyOut(player, used);
      case KroneAbility.gambler:
        _gamble(player, card, factor, used);
      case KroneAbility.trapper:
        used();
        drain();
        _traps.add(Trap(card, player, _stamp, 2 * factor));
        _events.add(KroneFeat(player, ability));
      case KroneAbility.shellGamer:
        _swap(player, used);
      case KroneAbility.coiner:
        _askOption(
          player,
          ability,
          [
            for (final s in Suit.values)
              if (s != Suit.none) [s.index],
          ],
          (choice) {
            used();
            drain();
            final roll = Die.d4.roll(_random);
            _hamper(KroneMark.muted, card, player, roll * factor, choice);
            _events.add(
              KroneCast(
                player,
                ability,
                roll,
                rounds: roll * factor,
                value: choice,
              ),
            );
          },
          optional: true,
        );
      case KroneAbility.banSeal:
        _askOption(
          player,
          ability,
          [
            for (final r in Rank.values) [r.index],
          ],
          (choice) {
            used();
            drain();
            final roll = Die.d4.roll(_random);
            final rounds = kroneOneAsFive(roll) * factor;
            _hamper(KroneMark.sealed, card, player, rounds, choice);
            _events.add(
              KroneCast(player, ability, roll, rounds: rounds, value: choice),
            );
          },
          optional: true,
        );
      case KroneAbility.graveRobber:
        _dig(player, factor, used);
      case KroneAbility.cornucopia:
        _collectGifts(player, factor, used);
      case KroneAbility.shackle:
        _shackle(player, card, factor, used);
      case KroneAbility.goldenScepter || KroneAbility.schemer:
        _alter(player, card, ability, factor, used);
      case KroneAbility.cook:
        _serve(player, factor, used);
      case KroneAbility.masterBuilder:
        _build(played, card, factor, used);
      case KroneAbility.basilisk:
        _petrify(player, card, used);
      case KroneAbility.lodestone:
        _attract(player, factor, used);
      case KroneAbility.warBanner || KroneAbility.berserkerAxe:
        used();
        drain();
        final roll = Die.d4.roll(_random);
        final rounds = roll * factor;
        final (better, much, worse, less) = ability == KroneAbility.warBanner
            ? (KroneMark.more, 2, KroneMark.fewer, 1)
            : (KroneMark.raised, 4, KroneMark.lowered, 2);
        final first =
            _impose(better, card, player, player, rounds, amount: much);
        if (rounds > 1) {
          _impose(
            worse,
            card,
            player,
            player,
            rounds ~/ 2,
            from: first.until,
            amount: less,
          );
        }
        _events.add(KroneCast(player, ability, roll, rounds: rounds));
      case KroneAbility.twinBlade:
        _slash(player, factor, used);
      default:
        throw ArgumentError.value(ability);
    }
  }

  /// Falschmünzer und Bannsiegel treffen alle außer [player] und dem, der ihn
  /// dabei lenkt.
  void _hamper(KroneMark mark, Card card, int player, int rounds, int amount) {
    for (final p in _rivals(player)) {
      if (p == _acting?.puller) continue;
      _impose(mark, card, player, p, rounds, amount: amount);
    }
  }

  void _spyOut(int player, _Step used) {
    used();
    _events.add(KroneFeat(player, KroneAbility.spy));
    final cards = <Card>[];
    final owners = <int>[];
    _first([
      for (final p in _rivals(player))
        () => _strike(p, KroneAbility.spy, player, () {
              final shown = _exposed(p);
              cards.addAll(shown);
              owners.addAll(List.filled(shown.length, p));
            }),
      () {
        if (cards.isEmpty) return;
        _ask(
          KroneQuestion(
            player,
            KroneAsk.look,
            KroneAbility.spy,
            cards: cards,
            owners: owners,
          ),
          (_) {},
        );
      },
    ]);
  }

  void _gamble(int player, Card card, int factor, _Step used) {
    used();
    const ability = KroneAbility.gambler;
    final roll = Die.d6.roll(_random);
    // Was einem selbst schadet, verdoppelt die Schwarzmagierin nicht.
    final self = roll <= 2;
    if (!self) _drain(player, ability);
    final rounds = (roll.isOdd ? 1 : 2) * (self ? 1 : factor);
    _events.add(KroneCast(player, ability, roll, rounds: rounds));
    void lock(int target) => _lock(card, ability, player, target, rounds);
    void strike(int target) =>
        _strike(target, ability, player, lasting: true, () => lock(target));
    if (self) {
      // Auch ohne Karten muss man die Sperre noch abwarten.
      isPlaying(player) ? strike(player) : lock(player);
    } else if (roll <= 4) {
      _askPlayer(player, ability, _rivals(player), strike);
    } else {
      _first([for (final p in _rivals(player)) () => strike(p)]);
    }
  }

  void _swap(int player, _Step used) {
    final all = _gifted([for (var p = 0; p < playerCount; p++) p])
      ..removeWhere((c) => _learned.containsKey(c) || c == _treasure);
    final cards = [
      for (final c in all)
        if (all.where((o) => o.rank == c.rank).length > 1) c,
    ];
    if (cards.isEmpty) return;
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.pair,
        KroneAbility.shellGamer,
        on: player,
        cards: cards,
        limit: 2,
      ),
      (choices) {
        if (choices.isEmpty) return;
        used();
        final [one, two] = [for (final i in choices) cards[i]];
        final (first, second) = (_own(one)!, _own(two)!);
        _swaps[one] = (second, player, _stamp);
        _swaps[two] = (first, player, _stamp);
        _events.add(
          KroneFeat(player, KroneAbility.shellGamer, cards: [one, two]),
        );
      },
    );
  }

  /// Der Grabräuber holt Karten aus früheren Stichen.
  void _dig(int player, int factor, _Step used) {
    final cards = <Card>[];
    for (final c in sortedCards(_pile)) {
      if (!cards.any((o) => kroneSameCard(o, c))) cards.add(c);
    }
    if (cards.isEmpty) return;
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.cards,
        KroneAbility.graveRobber,
        on: player,
        cards: cards,
        single: cards.toSet(),
        limit: factor,
      ),
      (choices) {
        if (choices.isEmpty) return;
        used();
        final chosen = [for (final i in choices) cards[i]];
        _drain(player, KroneAbility.graveRobber, when: chosen.length > 1);
        _pile.removeWhere(chosen.contains);
        _necromancerLeaves(chosen);
        chosen.forEach(_renew);
        _take(player, KroneAbility.graveRobber, chosen);
      },
    );
  }

  /// Füllhorn: Jeder Mitspieler schenkt so viele Karten ab Bube, wie er würfelt.
  void _collectGifts(int player, int factor, _Step used) {
    const ability = KroneAbility.cornucopia;
    final rivals = _rivals(player);
    used();
    _drain(player, ability);
    final rolls = {for (final p in rivals) p: Die.d4.roll(_random)};
    _events.add(KroneGiftsRolled(player, rolls));
    final cards = <Card>[];
    final owners = <int>[];
    _first([
      for (final p in rivals)
        () => _strike(p, ability, player, () {
              final gone = spent;
              final pool = [
                for (final c in _court(p))
                  if (gone.contains(c) || !(_own(c)?.isNegative ?? false)) c,
              ];
              _surrender(ability, p, player, pool, rolls[p]! * factor, (some) {
                cards.addAll(some);
                owners.addAll(List.filled(some.length, p));
              });
            }),
      () {
        if (cards.isEmpty) return;
        _ask(
          KroneQuestion(
            _decider(player),
            KroneAsk.loot,
            ability,
            on: player,
            cards: cards,
            owners: owners,
            limit: cards.length,
          ),
          (choices) {
            for (final p in rivals) {
              final some = [
                for (final i in choices)
                  if (owners[i] == p) cards[i],
              ];
              if (some.isNotEmpty) _give(some, p, player, ability);
            }
          },
        );
      },
    ]);
  }

  void _shackle(int player, Card card, int factor, _Step used) {
    const ability = KroneAbility.shackle;
    final cards = _gifted(_rivals(player));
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
        used();
        final chosen = cards[choices.single];
        final target = _hands.indexWhere((h) => h.contains(chosen));
        _strike(target, ability, player, lasting: true, () {
          _drain(player, ability);
          final roll = Die.d4.roll(_random);
          final rounds = roll * factor;
          _impose(
            KroneMark.shackled,
            card,
            player,
            target,
            rounds,
            card: chosen,
          );
          _events.add(
            KroneCast(
              player,
              ability,
              roll,
              rounds: rounds,
              target: target,
              card: chosen,
            ),
          );
        });
      },
    );
  }

  /// Magnetstein: Alle zeigen eine Karte, auf Wunsch einmal eine andere. Auch
  /// eine verbrauchte, wenn er sie erneuern kann.
  void _attract(int player, int factor, _Step used) {
    const ability = KroneAbility.lodestone;
    used();
    final shown = <int, Card>{};
    List<Card> pool(int p) {
      final gone = spent;
      bool fits(Card c, KroneAbility ability) =>
          c.rank != Rank.jack &&
          !ability.isNegative &&
          c != shown[p] &&
          (!gone.contains(c) || _spent.contains(c) && !ability.once);
      return sortedCards([
        for (final c in _exposed(p))
          if (_own(c) case final ability? when fits(c, ability)) c,
      ]);
    }

    void show(int p) {
      final cards = pool(p);
      if (cards.isEmpty) return;
      _surrender(
        ability,
        p,
        player,
        cards,
        1,
        (some) => shown[p] = some.single,
      );
    }

    /// Fragt [player] nach den gezeigten Karten der [players].
    void ask(
      List<int> players,
      void Function(List<int> chosen) then, {
      int? limit,
    }) {
      if (players.isEmpty) return;
      final cards = [for (final p in players) shown[p]!];
      _ask(
        KroneQuestion(
          _decider(player),
          KroneAsk.cards,
          ability,
          on: player,
          cards: cards,
          owners: players,
          single: limit == null ? const {} : cards.toSet(),
          limit: limit ?? cards.length,
        ),
        (choices) => then([for (final i in choices) players[i]]),
      );
    }

    _first([
      for (final p in _rivals(player))
        () => _strike(p, ability, player, () => show(p)),
      () => ask(
            [
              for (final p in shown.keys)
                if (pool(p).isNotEmpty) p,
            ],
            (chosen) => _first([for (final p in chosen) () => show(p)]),
          ),
      () => ask(
            shown.keys.toList(),
            limit: 2 * factor,
            (chosen) {
              _drain(player, ability, when: chosen.length > 2);
              for (final p in chosen) {
                _give([shown[p]!], p, player, ability);
                _renew(shown[p]!);
              }
            },
          ),
    ]);
  }

  void _slash(int player, int factor, _Step used) {
    const ability = KroneAbility.twinBlade;
    final cards = _distinct(
      _rivals(player).expand(_loose).where((c) => !_isBurden(c)),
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
        limit: 3 * factor,
      ),
      (choices) {
        if (choices.isEmpty) return;
        used();
        _drain(player, ability, when: choices.length > 3);
        final lost = <int, int>{};
        for (final p in _rivals(player)) {
          final hit = [
            for (final c in _loose(p))
              if (choices.any((i) => kroneSameCard(cards[i], c))) c,
          ];
          lost[p] = 0;
          if (hit.isEmpty) continue;
          if (_isShielded(p)) {
            _events.add(KroneBlocked(p, ability));
            continue;
          }
          _discard(p, ability, hit);
          lost[p] = hit.length;
        }
        final order = lost.keys.toList();
        final place = {for (final (i, p) in order.indexed) p: i};
        order.sort((a, b) {
          final byLoss = lost[b]!.compareTo(lost[a]!);
          return byLoss != 0 ? byLoss : place[a]!.compareTo(place[b]!);
        });
        _first([() => _settle(player), () => _revenge(player, order)]);
      },
    );
  }

  /// Nach der Doppelklinge nennen die [others] der Reihe nach eine Karte, bis
  /// [player] eine davon hat. Sonst verliert er seine höchste.
  void _revenge(int player, List<int> others) {
    const ability = KroneAbility.twinBlade;
    final mine = _loose(player);
    if (mine.isEmpty) return;
    void highest() => _highest(
          ability,
          player,
          player,
          mine,
          1,
          (cards) => _discard(player, ability, cards),
        );
    final next = others.where(isPlaying).firstOrNull;
    if (next == null) return highest();
    final cards = _distinct(_rivals(next).expand(_loose));
    _ask(
      KroneQuestion(
        next,
        KroneAsk.cards,
        ability,
        cards: cards,
        single: cards.toSet(),
        to: player,
      ),
      (choices) {
        if (choices.isEmpty) return highest();
        final named = cards[choices.single];
        final hit = mine.where((c) => kroneSameCard(named, c)).firstOrNull;
        _events.add(
          KroneClaimed(next, player, named, hit: hit != null, ability: ability),
        );
        if (hit != null) return _discard(player, ability, [hit]);
        _first([
          () => _revenge(
              player, others.skipWhile((p) => p != next).skip(1).toList()),
        ]);
      },
    );
  }

  /// Zwei Vierer-Würfel: Der eine ist die Stärke, der andere die Dauer.
  void _throwTwo(
    int player,
    KroneAbility ability,
    int factor,
    void Function(int amount, int rounds) then,
  ) {
    final a = Die.d4.roll(_random);
    final b = Die.d4.roll(_random);
    _events.add(KroneThrown(player, ability, [a, b]));
    if (a == b) return then(a, kroneOneAsFive(b) * factor);
    final options = [
      [a, kroneOneAsFive(b) * factor],
      [b, kroneOneAsFive(a) * factor],
    ];
    _askOption(
      player,
      ability,
      options,
      (choice) => then(options[choice][0], options[choice][1]),
    );
  }

  /// Der Drache von [player] beendet, was die anderen in diesem Stich bewirkt
  /// haben. Auf Orte und was sie bewirken hat er keinen Zugriff.
  void _shatter(int player) {
    final any = _trick.skipped.isNotEmpty;
    _trick.skipped.clear();
    _swimmers.clear();
    final (hit, laid) = _undo(
      (owner, start) => owner != player && start == _stamp,
      keeps: (e) => e.mark == KroneMark.locked && !_isBreakable(e, player),
    );
    if (any || hit) _events.add(KroneShattered(player));
    laid.forEach(_clear);
  }

  /// Ob der Drache von [player] die Sperre [e] beendet: Die sperrende Karte
  /// muss im selben Stich gelegt worden sein.
  bool _isBreakable(Effect e, int player) =>
      e.owner != player &&
      e.start == _stamp &&
      !e.isFixed &&
      !_isPlace(e.source) &&
      _trick.plays.any((play) => play.cards.contains(e.source));

  /// Macht rückgängig, was mit [when] zusammenpasst: von wem es kommt und
  /// wann es begonnen hat. Ob etwas dabei war und welche Karten nicht mehr
  /// liegen bleiben dürfen. Orte zählen nur mit [places]. Was [keeps] nennt,
  /// bleibt.
  (bool, List<Laid>) _undo(
    bool Function(int owner, int start) when, {
    bool places = false,
    bool Function(Effect e)? keeps,
  }) {
    var any = false;
    bool fresh(int owner, int start) {
      final hit = when(owner, start);
      any |= hit;
      return hit;
    }

    _loans.where((l) => fresh(l.player, l.start)).toList().forEach(_repay);
    _effects.removeWhere(
      (e) =>
          !e.isFixed &&
          !(keeps?.call(e) ?? false) &&
          (places || !_isPlace(e.source)) &&
          fresh(e.owner, e.start),
    );
    _frosts.removeWhere((f) => fresh(f.owner, f.start));
    _claims.removeWhere(
      (c) => (places || !c.ability.isPlace) && fresh(c.owner, _stamp),
    );
    _stripped.removeWhere((_, by) => fresh(by.$1, by.$2));
    _swaps.removeWhere((_, by) => fresh(by.$2, by.$3));
    _lifts.removeWhere((l) => fresh(l.owner, l.start));
    _traps.removeWhere((t) => fresh(t.owner, t.start));
    _weights.removeWhere((w) => fresh(w.owner, w.start));
    _crowds.removeWhere((c) => fresh(c.owner, c.start));
    _prophecies.removeWhere((o) => fresh(o.owner, o.start));
    if (_puppet case final p? when fresh(p.owner, p.start)) _puppet = null;
    if (_trick.forced case final f? when fresh(f.$1, f.$2)) {
      _trick.forced = null;
    }
    final laid = _laid
        .where(
          (l) => (places || !l.ability.isPlace) && fresh(l.owner, l.start),
        )
        .toList();
    return (any, laid);
  }

  /// Wer sich vordrängt, überspringt alle, die vorher dran gewesen wären, und
  /// sonst niemanden mehr.
  void _hunt(int player, Card card, int factor, _Step used) {
    final jumped = _jumped.toList();
    _jumped.clear();
    if (jumped.isNotEmpty) return _skip(player, card, factor, used, jumped);
    final next = _rivals(player)
        .where((p) => !hasActed(p) && !_trick.skipped.contains(p))
        .toList();
    _askPlayer(player, KroneAbility.huntress, next, (last) {
      _skip(
        player,
        card,
        factor,
        used,
        next.sublist(0, next.indexOf(last) + 1),
      );
    });
  }

  void _skip(
    int player,
    Card card,
    int factor,
    _Step used,
    List<int> players,
  ) {
    used();
    final hit = <int>[];
    _first([
      for (final p in players.where((p) => !_lap.unmoved.contains(p)))
        () => _strike(p, KroneAbility.huntress, player, () => hit.add(p)),
      () {
        if (hit.isEmpty) return;
        _drain(player, KroneAbility.huntress);
        _trick.skipped.addAll(hit);
        for (final p in hit) {
          _impose(
            KroneMark.locked,
            card,
            player,
            p,
            factor,
            from: _time + 2,
          );
        }
        _events.add(KroneSkipped(player, hit));
      },
    ]);
  }

  void _judge(int player, Card card, int factor, _Step used) {
    final cards = _distinct(
      [
        for (var p = 0; p < playerCount; p++) ..._exposed(p),
      ].where((c) => !_isBurden(c)),
    );
    if (cards.isEmpty) return;
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.cards,
        KroneAbility.judge,
        on: player,
        cards: cards,
        single: cards.toSet(),
      ),
      (choices) {
        if (choices.isEmpty) return;
        used();
        _drain(player, KroneAbility.judge);
        final banned = cards[choices.single];
        final roll = Die.d8.roll(_random);
        for (var p = 0; p < playerCount; p++) {
          // Der Meuterer bleibt dabei selbst verschont.
          if (p == _acting?.puller && _mutinied.contains(card)) continue;
          // Umgelenkt trifft es nur einen.
          if (p != (_acting?.victim ?? p)) continue;
          _impose(
            KroneMark.banned,
            card,
            player,
            p,
            roll * factor,
            card: banned,
          );
        }
        _events.add(KroneBanned(player, banned, roll, rounds: roll * factor));
      },
    );
  }

  void _barter(int player, Card card, int times, _Step used) {
    if (_spare(player).isEmpty && _loose(player).isEmpty) return;
    final partners = _rivals(player).where((p) => _loose(p).isNotEmpty);
    _askPlayer(player, KroneAbility.fishmonger, partners.toList(), (target) {
      used();
      _strike(target, KroneAbility.fishmonger, player, () {
        final now = situation(player);
        final mine = _loose(player).where((c) => !now.isBanned(c)).toList();
        if (mine.isEmpty) return;
        void swap(Card given) {
          final better = [
            for (final c in _loose(target))
              if (_rankOf(c) > _rankOf(given)) c,
          ];
          void finish(List<Card> back) {
            _give([given], player, target, KroneAbility.fishmonger);
            _give(back, target, player, KroneAbility.fishmonger);
            back.forEach(_renew);
          }

          better.isNotEmpty
              ? _surrender(
                  KroneAbility.fishmonger,
                  target,
                  player,
                  better,
                  1,
                  finish,
                )
              : _highest(
                  KroneAbility.fishmonger,
                  target,
                  player,
                  _loose(target),
                  1,
                  finish,
                );
        }

        if (mine.length == 1) return swap(mine.single);
        _ask(
          KroneQuestion(
            _decider(player),
            KroneAsk.gift,
            KroneAbility.fishmonger,
            on: player,
            cards: mine,
            to: target,
            count: 1,
            optional: false,
          ),
          (choices) => swap(mine[choices.single]),
        );
      });
      if (times > 1) {
        // Erst der zweite Tausch braucht die Schwarzmagierin auf.
        void again() => _drain(player, KroneAbility.fishmonger);
        _steps.insert(0, () => _barter(player, card, times - 1, again));
      }
    });
  }

  void _break(int player, Card card, int factor, _Step used) {
    final gone = spent;
    final victim = _acting?.victim;
    bool foe(int p) => p != player && (victim == null || p == victim);
    final targets = {
      for (var p = 0; p < playerCount; p++)
        if (foe(p))
          for (final c in _exposed(p))
            if (!gone.contains(c)) c,
      for (final l in _laid)
        if (foe(l.owner)) ...[
          l.card,
          if (l.builder case final builder?) builder,
        ],
      for (final w in _weights)
        if (foe(w.owner)) w.source,
      for (final l in _loans)
        if (foe(l.player)) l.source,
      for (final e in _effects)
        if (foe(e.owner) && !e.isFixed) e.source,
      for (final f in _frosts)
        if (foe(f.owner)) f.source,
      for (final t in _traps)
        if (foe(t.owner)) t.source,
      for (final l in _lifts)
        if (foe(l.owner)) l.source,
      for (final c in _crowds)
        if (foe(c.owner)) c.source,
      for (final o in _prophecies)
        if (foe(o.owner)) o.source,
      if (_puppet case final p? when foe(p.owner)) p.source,
    }.where(
      (c) =>
          !const {null, KroneAbility.pilot, KroneAbility.breakwater}
              .contains(_own(c)) &&
          !_isPlace(c) &&
          !kronePurelyNegative(c) &&
          !_stripped.containsKey(c),
    );
    final cards = sortedCards(targets);
    if (cards.isEmpty) return;
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.cards,
        KroneAbility.breakwater,
        on: player,
        cards: cards,
        single: cards.toSet(),
        limit: 2 * factor,
      ),
      (choices) {
        if (choices.isEmpty) return;
        used();
        _drain(player, KroneAbility.breakwater, when: choices.length > 2);
        final chosen = [for (final i in choices) cards[i]];
        final hit = <Card>[];
        _first([
          for (final c in chosen) () => _strip(player, c, hit),
          () {
            if (hit.isNotEmpty) _events.add(KroneStripped(player, hit));
          },
        ]);
      },
    );
  }

  /// [card] verliert ihre Fähigkeit, außer ihr Besitzer kann sie schützen.
  void _strip(int player, Card card, List<Card> hit) {
    void strip() {
      hit.add(card);
      // Beim Nächsten kann der Namenlose wieder etwas.
      if (card != _nameless) _stripped[card] = (player, _stamp);
      _cease(card);
      final laid = _laid.where((l) => l.card == card).toList();
      if (laid.isNotEmpty) {
        _laid.removeWhere(laid.contains);
        _clear(laid.first);
        return;
      }
      final built = _laid.where((l) => l.builder == card).firstOrNull;
      if (built == null) return;
      built.builder = null;
      _events.add(KroneGone(built.player, card));
    }

    bool lies(Laid l) => l.card == card || l.builder == card;
    final holder = [
      for (final l in _laid)
        if (lies(l)) l.player,
      for (var p = 0; p < playerCount; p++)
        if (_hands[p].contains(card)) p,
    ].firstOrNull;
    if (holder != null && (_isShielded(holder) || _laid.any(lies))) {
      _strike(holder, KroneAbility.breakwater, player, strip);
    } else {
      strip();
    }
  }

  /// Was [card] bewirkt hat und noch läuft, ist vorbei.
  void _cease(Card card) {
    _effects.removeWhere((e) => e.source == card);
    _frosts.removeWhere((f) => f.source == card);
    _traps.removeWhere((t) => t.source == card);
    _lifts.removeWhere((l) => l.source == card);
    _weights.removeWhere((w) => w.source == card);
    _crowds.removeWhere((c) => c.source == card);
    _prophecies.removeWhere((o) => o.source == card);
    _loans.where((l) => l.source == card).toList().forEach(_repay);
    _rising.remove(card);
    if (_puppet?.source == card) _puppet = null;
  }

  void _bury(
    int player,
    Card card,
    _Step used, {
    required bool between,
  }) {
    final own = [if (between) card];
    final cards = _spare(player).where((c) => c != card).toList();
    void bury(List<Card> chosen) {
      used();
      _discard(
        player,
        KroneAbility.loadmaster,
        [...own, ...chosen],
        loss: chosen.isNotEmpty,
      );
    }

    if (cards.isEmpty) {
      if (between) {
        _askOption(
          player,
          KroneAbility.loadmaster,
          const [
            [1],
          ],
          (_) => bury(const []),
          optional: true,
        );
      }
      return;
    }
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.discard,
        KroneAbility.loadmaster,
        on: player,
        cards: cards,
        limit: 2,
      ),
      (choices) {
        if (choices.isNotEmpty) bury([for (final i in choices) cards[i]]);
      },
    );
  }

  /// Verteilt [cards] nach der Antwort [choices] neu.
  Map<(int, int), List<Card>> _dealt(
    List<Card> cards,
    List<int> owners,
    List<int> players,
    List<int> choices,
  ) {
    final moves = <(int, int), List<Card>>{};
    for (final (i, choice) in choices.indexed) {
      if (players[choice] == owners[i]) continue;
      (moves[(owners[i], players[choice])] ??= []).add(cards[i]);
    }
    return moves;
  }

  void _bestow(int player, Card card, int factor, _Step used) {
    final cards = _spare(player)
        .where((c) => !(situation(player).abilityOf(c)?.isNegative ?? false))
        .toList();
    final rivals = _rivals(player);
    if (cards.isEmpty || rivals.isEmpty) return;
    final owners = List.filled(cards.length, player);
    final players = [player, ...rivals];
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.deal,
        KroneAbility.messageBottle,
        on: player,
        players: players,
        cards: cards,
        owners: owners,
        limit: 3 * factor,
      ),
      (choices) {
        if (choices.isEmpty) return;
        final moves = _dealt(cards, owners, players, choices);
        if (moves.isEmpty) return;
        used();
        final given = moves.values.fold(0, (n, some) => n + some.length);
        _drain(player, KroneAbility.messageBottle, when: given > 3);
        _first([
          for (final MapEntry(key: (_, to), value: gift) in moves.entries)
            () => _strike(
                  to,
                  KroneAbility.messageBottle,
                  player,
                  () => _give(gift, player, to, KroneAbility.messageBottle),
                ),
        ]);
      },
    );
  }

  List<Card> _court(int player) =>
      _loose(player).where((c) => !(_rankOf(c) < Rank.jack)).toList();

  void _rob(int player, int factor, _Step used) {
    if (!isPlaying(player)) return;
    final cards = <Card>[];
    final owners = <int>[];
    var many = false;
    _first([
      for (final p in _rivals(player))
        if (_court(p).isNotEmpty)
          () => _strike(p, KroneAbility.kraken, player, () {
                final drawn = shuffled(_court(p), _random).take(2 * factor);
                many |= drawn.length > 2;
                for (final c in sortedCards(drawn)) {
                  cards.add(c);
                  owners.add(p);
                }
              }),
      () {
        used();
        _drain(player, KroneAbility.kraken, when: many);
        if (cards.isEmpty) return;
        _ask(
          KroneQuestion(
            _decider(player),
            KroneAsk.loot,
            KroneAbility.kraken,
            on: player,
            cards: cards,
            owners: owners,
            limit: factor,
          ),
          (choices) => _first([
            for (final i in choices)
              () => _surrender(
                    KroneAbility.kraken,
                    owners[i],
                    player,
                    [cards[i]],
                    1,
                    (given) =>
                        _give(given, owners[i], player, KroneAbility.kraken),
                  ),
          ]),
        );
      },
    ]);
  }

  void _whirl(int player, int factor, _Step used) {
    final share = 3 * factor;
    final rivals = _rivals(player);
    if (rivals.isEmpty) return;
    used();
    final players = <int>[];
    final cards = <Card>[];
    final owners = <int>[];
    void put(int from, List<Card> some) {
      cards.addAll(some);
      owners.addAll(List.filled(some.length, from));
    }

    void choose(int from, List<Card> pool, Set<Card> need) {
      _drain(player, KroneAbility.maelstrom, when: pool.length > 3);
      if (pool.length <= share) return put(from, pool);
      _ask(
        KroneQuestion(
          from,
          KroneAsk.gift,
          KroneAbility.maelstrom,
          cards: pool,
          need: need,
          to: player,
          count: share,
          optional: false,
        ),
        (choices) => put(from, [for (final i in choices) pool[i]]),
      );
    }

    _first([
      for (final p in rivals)
        () => _strike(p, KroneAbility.maelstrom, player, () {
              players.add(p);
              final gone = spent;
              choose(p, _court(p), {
                for (final c in _court(p))
                  if (!gone.contains(c) &&
                      _own(c) != null &&
                      c.rank != Rank.jack &&
                      !kronePurelyNegative(c))
                    c,
              });
            }),
      () {
        if (players.isEmpty || !isPlaying(player)) return;
        players.insert(0, player);
        choose(player, _loose(player), const {});
      },
      () {
        if (cards.isEmpty || players.length < 2) return;
        _ask(
          KroneQuestion(
            _decider(player),
            KroneAsk.deal,
            KroneAbility.maelstrom,
            on: player,
            players: players,
            cards: cards,
            owners: owners,
            limit: 0,
          ),
          (choices) {
            final moves = _dealt(cards, owners, players, choices);
            for (final MapEntry(key: (from, to), value: some)
                in moves.entries) {
              _give(some, from, to, KroneAbility.maelstrom);
            }
          },
        );
      },
      () {
        final others = _rivals(player);
        if (others.length < 2) return;
        _ask(
          KroneQuestion(
            _decider(player),
            KroneAsk.order,
            KroneAbility.maelstrom,
            on: player,
            players: others,
          ),
          (choices) {
            if (choices.isEmpty) return;
            final chosen = [for (final i in choices) others[i]];
            final rest = _after(player).where((p) => !others.contains(p));
            final seating = [player, ...chosen, ...rest];
            _seating.setAll(0, seating);
            _events.add(KroneReseated(player, List.of(seating)));
          },
        );
      },
    ]);
  }

  /// Sperrt den Nächsten, den der Poltergeist noch treffen muss.
  void _freeze(Frost frost) {
    _frosts.remove(frost);
    while (frost.left.isNotEmpty) {
      final target = frost.left.removeAt(0);
      if (!isPlaying(target)) continue;
      _strike(
        target,
        KroneAbility.poltergeist,
        frost.owner,
        lasting: true,
        () {
          final rounds = (target == frost.owner ? 1 : 2) * frost.factor;
          frost.until = _impose(
            KroneMark.locked,
            frost.source,
            frost.owner,
            target,
            rounds,
          ).until;
          if (frost.left.isNotEmpty) _frosts.add(frost);
          _events.add(
            KroneJailed(
              frost.owner,
              target,
              0,
              ability: KroneAbility.poltergeist,
              rounds: rounds,
            ),
          );
        },
        blocked: () => _first([() => _freeze(frost)]),
      );
      return;
    }
  }

  void _ward(int player, Card card, int factor, _Step used) {
    void ward(int choice) {
      used();
      _drain(player, KroneAbility.ward);
      final attack = choice == 0;
      final roll = Die.d4.roll(_random);
      final rounds = roll * factor;
      _events.add(KroneWard(player, roll, attack: attack, rounds: rounds));
      if (!attack) {
        _impose(KroneMark.immune, card, player, player, rounds);
        return;
      }
      _first([
        for (final p in _rivals(player))
          () => _strike(
                p,
                KroneAbility.ward,
                player,
                lasting: true,
                () => _impose(KroneMark.silenced, card, player, p, rounds),
              ),
      ]);
    }

    // Umgelenkt trifft er den, von dem er kam.
    if (_acting?.victim != null) return ward(0);
    _askOption(
      player,
      KroneAbility.ward,
      const [
        [0],
        [1],
      ],
      ward,
      optional: true,
    );
  }

  void _devour(int player, int factor, _Step used) {
    final cards = <Card>[];
    final owners = <int>[];
    void eat(Iterable<int> chosen) {
      final eaten = <int, List<Card>>{};
      for (final i in chosen) {
        (eaten[owners[i]] ??= []).add(cards[i]);
      }
      eaten.forEach((p, some) => _discard(p, KroneAbility.reaper, some));
    }

    _first([
      for (final p in _rivals(player))
        () => _strike(
              p,
              KroneAbility.reaper,
              player,
              () => _highest(
                KroneAbility.reaper,
                p,
                player,
                _loose(p),
                2,
                (shown) {
                  cards.addAll(shown);
                  owners.addAll(List.filled(shown.length, p));
                },
              ),
            ),
      () {
        if (cards.isEmpty) return;
        if (factor > 1) {
          used();
          _drain(
            player,
            KroneAbility.reaper,
            when: cards.length > owners.toSet().length,
          );
          return eat([for (var i = 0; i < cards.length; i++) i]);
        }
        _ask(
          KroneQuestion(
            _decider(player),
            KroneAsk.oneEach,
            KroneAbility.reaper,
            on: player,
            cards: cards,
            owners: owners,
          ),
          (choices) {
            if (choices.isEmpty) return;
            used();
            eat(choices);
          },
        );
      },
    ]);
  }

  // --- Am Ende des Stichs --------------------------------------------------

  /// Diebin und Wiedergänger holen Karten zurück, die Schwarzmagierin bleibt,
  /// und der Hehler verteilt den Rest.
  void _redeem(Claim claim) {
    final Claim(:owner, :ability, :card) = claim;
    if (!isPlaying(owner) && !_swimmers.contains(owner)) return;
    final acting = _acting = Acting(
      owner,
      card,
      ability,
      puller: claim.puller,
      charter: _charterFor(owner, ability),
    );
    _first([
      () {
        if (ability == KroneAbility.darkMage) {
          if (!_canStay(card)) return;
          _announce(acting, () {
            _layOpen(owner, card, ability);
            _useUp(card, ability);
          });
        } else if (ability == KroneAbility.seaDog) {
          if (_canStay(card)) _layOpen(owner, card, ability);
        } else if (ability == KroneAbility.shipRat) {
          _swimBack(owner, card);
        } else if (ability.isPlace) {
          if (!_canStay(card)) return;
          _found(owner, card, ability);
        } else if (ability == KroneAbility.masterBuilder) {
          _extend(owner, card);
        } else if (ability == KroneAbility.fence) {
          _handOut(owner, card);
        } else {
          _takeBack(claim);
        }
      },
      () => _acting = null,
    ]);
  }

  /// Der Hehler von [owner] verteilt Karten aus dem Stich.
  void _handOut(int owner, Card card) {
    const ability = KroneAbility.fence;
    final cards = List.of(_trick.table);
    if (cards.isEmpty) return;
    // Was bei ihm selbst steht, bleibt liegen.
    final players = [owner, ..._rivals(owner)];
    final owners = List.filled(cards.length, owner);
    _ask(
      KroneQuestion(
        _decider(owner),
        KroneAsk.deal,
        ability,
        on: owner,
        players: players,
        cards: cards,
        owners: owners,
        limit: 0,
      ),
      (choices) {
        if (choices.isEmpty) return;
        final moves = _dealt(cards, owners, players, choices);
        if (moves.isEmpty) return;
        _useUp(card, ability);
        _first([
          for (final MapEntry(key: (_, to), value: some) in moves.entries)
            () => _strike(to, ability, owner, () {
                  _trick.table.removeWhere(some.contains);
                  _necromancerLeaves(some);
                  some.forEach(_renew);
                  _take(to, ability, some);
                }),
        ]);
      },
    );
  }

  void _takeBack(Claim claim) {
    final Claim(:owner, :ability, :card, :play) = claim;
    final factor = _factor(owner, ability);
    final beaten = play.player != _trick.winner;
    final own = [
      for (final e in _trick.plays)
        if (e.player == owner) ...e.cards,
    ];
    final List<Card> cards;
    final Set<Card> single;
    if (ability == KroneAbility.thief) {
      cards = [
        for (final c in _trick.table)
          if (c != card || beaten) c,
      ];
      single = cards.toSet();
    } else {
      cards = [
        for (final c in _trick.table)
          if (c == card || !beaten && (c.rank == Rank.king || !own.contains(c)))
            c,
      ];
      single = {
        for (final c in cards)
          if (!own.contains(c)) c,
      };
    }
    if (cards.isEmpty) return;
    _ask(
      KroneQuestion(
        _decider(owner),
        KroneAsk.cards,
        ability,
        on: owner,
        cards: cards,
        single: single,
        limit: factor,
      ),
      (choices) {
        if (choices.isEmpty) return;
        final chosen = [for (final i in choices) cards[i]];
        _trick.table.removeWhere(chosen.contains);
        _necromancerLeaves(chosen.where((c) => !own.contains(c)));
        _useUp(card, ability);
        _drain(owner, ability, when: chosen.where(single.contains).length > 1);
        // Der Wiedergänger erneuert sich selbst.
        if (ability == KroneAbility.revenant) _spent.remove(card);
        _take(owner, ability, chosen);
      },
    );
  }

  // --- In der Zwischenrunde ------------------------------------------------

  /// Karten, die [player] in der Zwischenrunde nutzen kann.
  List<(Card, KroneAbility)> _interludeCards(
    int player, {
    required bool first,
  }) {
    final now = situation(player);
    bool works(Card c, KroneAbility? ability) => switch (ability) {
          KroneAbility.collector => first,
          KroneAbility.necromancer =>
            first && (_own(c) != ability || _necromancerClaims),
          KroneAbility.loadmaster => true,
          KroneAbility.courier => !_isHalted,
          KroneAbility.navigator => !_isHalted && _timed().isNotEmpty,
          KroneAbility.midnight => !_isHalted,
          KroneAbility.vampire =>
            !_risen.contains(c) && !_rising.containsKey(c),
          _ => false,
        };
    return [
      for (final c in _hands[player])
        if (!now.isBanned(c))
          if (now.abilityOf(c) case final ability?)
            if (ability == KroneAbility.doppelganger)
              for (final last in _lastUsed)
                if (kroneAbilityOf(last) case final borrowed?
                    when borrowed != KroneAbility.vampire && works(c, borrowed))
                  (c, borrowed)
                else
                  ...[]
            else if (works(c, ability))
              (c, ability),
      ..._places(player),
    ];
  }

  /// [player] nutzt [card] zwischen zwei Stichen. Ruft [done] auf, wenn er es
  /// sich nicht anders überlegt. [chosen] hat er sie schon aus mehreren.
  void _actBetween(
    int player,
    Card card,
    KroneAbility ability,
    _Step done, {
    bool chosen = false,
  }) {
    if (ability.isPlace) {
      return _visitBetween(player, card, done, chosen: chosen);
    }
    final factor = _factor(player, ability);
    void used() {
      done();
      _useUp(card, ability);
    }

    _acting = Acting(
      player,
      card,
      ability,
      charter: _charterFor(player, ability),
      prevented: ability == KroneAbility.necromancer
          ? () {
              done();
              _useNecromancer(card);
            }
          : used,
    );
    final partners =
        _rivals(player).where((p) => _loose(p).isNotEmpty).toList();
    switch (ability) {
      case KroneAbility.collector:
        _askPlayer(player, ability, partners, (victim) {
          used();
          _strike(victim, ability, player, () {
            _highest(ability, victim, player, _loose(victim), factor, (best) {
              _move(best, victim, player);
              _move([card], player, victim);
              best.forEach(_renew);
              _drain(player, ability, when: best.length > 1);
              _events.add(
                KroneDemanded(victim, player, best.length, best, card),
              );
            });
          });
        }, factor: factor);
      case KroneAbility.necromancer:
        _askPlayer(
          player,
          ability,
          partners,
          (victim) => _claim(player, card, victim, factor, done),
        );
      case KroneAbility.loadmaster:
        _first([
          () => _bury(player, card, used, between: true),
          () => _settle(player),
        ]);
      case KroneAbility.vampire:
        _askOption(
          player,
          ability,
          const [
            [1],
          ],
          (_) {
            used();
            _rising[card] = _impose(
              KroneMark.resting,
              card,
              player,
              player,
              2,
              from: _time + 1,
            ).until;
            _events.add(KroneRetreat(player, card));
          },
          optional: true,
        );
      case KroneAbility.courier:
        _askOption(
          player,
          ability,
          const [
            [1],
          ],
          (_) {
            used();
            _discard(player, ability, [card], loss: false);
            _hurry();
            _first([() => _settle(player)]);
          },
          optional: true,
        );
      case KroneAbility.navigator:
        _steer(player, card, factor, used);
      case KroneAbility.midnight:
        _askOption(
          player,
          ability,
          [
            [2 * factor],
          ],
          (_) {
            used();
            _drain(player, ability);
            _discard(player, ability, [card], loss: false);
            _haltTime(player, 2 * factor);
            _first([() => _settle(player)]);
          },
          optional: true,
        );
      default:
        throw ArgumentError.value(ability);
    }
  }

  void _useNecromancer(Card card) {
    _note(card, KroneAbility.necromancer);
    final own = _own(card) == KroneAbility.necromancer;
    if (own && _forNecromancer()) _spent.add(card);
  }

  /// Der Totenbeschwörer fordert von [victim] höchstens [count] Karten.
  void _claim(int player, Card card, int victim, int count, _Step done) {
    final cards = _distinct(_rivals(player).expand(_loose));
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.cards,
        KroneAbility.necromancer,
        on: player,
        cards: cards,
        single: cards.toSet(),
        limit: count,
        to: victim,
      ),
      (choices) {
        if (choices.isEmpty) return;
        done();
        _useNecromancer(card);
        _strike(victim, KroneAbility.necromancer, player, () {
          final match = <Card>[];
          for (final i in choices) {
            final found = _loose(victim)
                .where((c) => kroneSameCard(cards[i], c))
                .firstOrNull;
            if (found != null) match.add(found);
            _events.add(
              KroneClaimed(player, victim, cards[i], hit: found != null),
            );
          }
          if (match.isEmpty) return;
          _drain(player, KroneAbility.necromancer, when: choices.length > 1);
          _surrender(
              KroneAbility.necromancer, victim, player, match, match.length,
              (given) {
            _give(given, victim, player, KroneAbility.necromancer);
            _give([card], player, victim, KroneAbility.necromancer);
            given.forEach(_renew);
          });
        });
      },
    );
  }

  // --- Sirene --------------------------------------------------------------

  /// Die Sirene ist für ihren Mitspieler am Zug.
  void _playFor(Puppet puppet) {
    final target = puppet.target;
    final hand = _exposed(target);
    final now = situation(target);
    final sets = [
      for (var i = 0; i < hand.length; i++) ...[
        if (now.readings([hand[i]]).isNotEmpty) [i],
        for (var j = i + 1; j < hand.length; j++)
          if (now.readings([hand[i], hand[j]]).isNotEmpty) [i, j],
      ],
    ];
    if (sets.isEmpty) {
      if (_trick.plays.isNotEmpty) return _pass(target);
      _toMove = target;
      return;
    }
    _ask(
      KroneQuestion(
        puppet.owner,
        KroneAsk.play,
        KroneAbility.siren,
        on: target,
        cards: List.of(hand),
        sets: sets,
        optional: _trick.plays.isNotEmpty && !now.mustBeat,
      ),
      (choices) {
        if (choices.isEmpty) return _passFor(puppet);
        final readings = now.readings([for (final i in choices) hand[i]]);
        if (readings.length == 1) return _put(target, readings.single);
        _ask(
          KroneQuestion(
            puppet.owner,
            KroneAsk.option,
            KroneAbility.siren,
            on: target,
            options: [
              for (final r in readings)
                [
                  r.rank.index,
                  r.size,
                  r.copied?.id ?? -1,
                  r.mimicked?.id ?? -1,
                ],
            ],
            optional: false,
          ),
          (choice) => _put(target, readings[choice.single]),
        );
      },
    );
  }

  /// Sie setzt für ihn aus und kann ihn den Klabautermann weitergeben lassen.
  void _passFor(Puppet puppet) {
    final target = puppet.target;
    _pass(target);
    if (!_hands[target].any(_isKlabauter) || _klabauterHeirs(target).isEmpty) {
      return;
    }
    _first([
      () => _askOption(
            target,
            KroneAbility.klabauter,
            const [
              [1],
            ],
            (_) => _handsOn = target,
            optional: true,
          ),
    ]);
  }
}
