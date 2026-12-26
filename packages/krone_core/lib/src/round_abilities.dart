part of 'round.dart';

/// Was die Fähigkeiten bewirken.
extension _Abilities on KroneRound {
  // --- Gemeinsames ---------------------------------------------------------

  /// Wer für [player] entscheidet, was seine Fähigkeiten tun.
  int _decider(int player) =>
      _puppet?.target == player ? _puppet!.owner : player;

  bool _isKlabauter(Card card) => kroneLiesOpen(card) && !_spent.contains(card);

  bool _isBurden(Card card) =>
      kronePurelyNegative(card) && !_spent.contains(card);

  /// Handkarten von [player], die er hergeben kann, wenn er muss.
  List<Card> _loose(int player) =>
      _hands[player].where((c) => !_isKlabauter(c)).toList();

  /// Handkarten, von denen sich [player] freiwillig trennen darf.
  List<Card> _spare(int player) {
    final now = situation(player);
    return _loose(player)
        .where((c) => !_isBurden(c) && !now.isBanned(c))
        .toList();
  }

  /// 2, wenn die Schwarzmagierin [ability] von [player] verdoppelt.
  int _factor(int player, KroneAbility ability) =>
      ability.doubles && _darkMageOf(player) != null ? 2 : 1;

  Laid? _darkMageOf(int player) => _has(player, KroneMark.silenced)
      ? null
      : _laid
          .where(
            (l) => l.player == player && l.ability == KroneAbility.darkMage,
          )
          .firstOrNull;

  /// [card] hat mit [ability] gewirkt.
  void _useUp(Card card, KroneAbility ability) {
    if (kroneAbilityOf(card) != KroneAbility.doppelganger) _spent.add(card);
    _note(card, ability);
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
    final ability = kroneAbilityOf(card);
    if (ability == null || ability.once) return;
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
    if (!isPlaying(victim)) return;
    final immune = (victim == attacker || by.isPurelyNegative) &&
        _has(victim, KroneMark.immune);
    if (immune || _isShielded(victim) && !lasting) {
      _events.add(KroneBlocked(victim, by));
      blocked?.call();
      return;
    }
    final maid = _has(victim, KroneMark.silenced) || _isShielded(victim)
        ? null
        : _laid
            .where(
              (l) => l.player == victim && l.ability == KroneAbility.figurehead,
            )
            .firstOrNull;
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
            start: _time,
            from: _time,
            until:
                _time + (hasActed(victim) ? 1 : 0) + 2 * kroneOneAsFive(roll),
          ),
        );
        _events.add(KroneShielded(victim, by, roll));
        blocked?.call();
      },
    );
  }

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
  }) {
    final begin = from ?? _time + (hasActed(target) ? 1 : 0);
    final effect = Effect(
      mark,
      source: source,
      owner: owner,
      target: target,
      start: _time,
      from: begin,
      until: begin + 2 * rounds,
      amount: amount,
      card: card,
      jailed: jailed,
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
        _hands[from].any((c) => now.abilityOf(c) == KroneAbility.smuggler);
    if (forged) {
      final asked = {...sure, ...cards};
      cards = [
        for (final c in _loose(from))
          if (asked.contains(c) ||
              _spent.contains(c) ||
              !(kroneAbilityOf(c)?.isNegative ?? false))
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
        _hands[from].where((c) => !kronePurelyNegative(c)).toList(),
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

  void _discard(int player, KroneAbility ability, List<Card> cards) {
    _hands[player].removeWhere(cards.contains);
    _events.add(KroneDiscarded(player, ability, cards));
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
      case KroneAbility.thief || KroneAbility.revenant || KroneAbility.darkMage:
        _claims.add(Claim(ability, card, played));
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
      case KroneAbility.figurehead:
        if (!isPlaying(player)) return;
        _table.remove(card);
        _note(card, ability);
        _laid.add(Laid(player, card, ability, _time));
        _events.add(KroneLaid(player, card));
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
            _puppet = Puppet(card, player, target, _time, factor);
            _events.add(
              KronePuppet(player, target, hand(target), tricks: factor),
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
        if (!isPlaying(player)) return;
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
        _askPlayer(player, ability, _rivals(player), (target) {
          used();
          drain();
          final after = [target, ..._after(target)];
          _freeze(Frost(card, player, _time, after, factor));
        });
      case KroneAbility.willOWisp:
        used();
        final ranks = [
          for (final r in Rank.values)
            if (r < Rank.two) [r.index],
        ];
        _askOption(player, ability, ranks, (choice) {
          _forced = (player, _time);
          _events.add(KroneHeight(player, Rank.values[ranks[choice].single]));
        });
      case KroneAbility.ward:
        _ward(player, card, factor, used);
      case KroneAbility.reaper:
        _devour(player, factor, used);
      default:
        throw ArgumentError.value(ability);
    }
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
  /// haben.
  void _shatter(int player) {
    var any = _skipped.isNotEmpty;
    bool fresh(int owner, int start) {
      final hit = owner != player && start == _time;
      any |= hit;
      return hit;
    }

    _effects.removeWhere((e) => fresh(e.owner, e.start));
    _frosts.removeWhere((f) => fresh(f.owner, f.start));
    _claims.removeWhere((c) => fresh(c.owner, _time));
    _stripped.removeWhere((_, by) => fresh(by.$1, by.$2));
    if (_puppet case final p? when fresh(p.owner, p.start)) _puppet = null;
    if (_forced case final f? when fresh(f.$1, f.$2)) _forced = null;
    final laid = _laid.where((l) => fresh(l.player, l.start)).toList();
    _skipped.clear();
    if (any) _events.add(KroneShattered(player));
    for (final l in laid) {
      _laid.remove(l);
      _events.add(KroneGone(l.player, l.card));
    }
  }

  void _hunt(int player, Card card, int factor, _Step used) {
    final next = _rivals(player)
        .where((p) => !hasActed(p) && !_skipped.contains(p))
        .toList();
    _askPlayer(player, KroneAbility.huntress, next, (last) {
      used();
      final hit = <int>[];
      _first([
        for (final p in next.take(next.indexOf(last) + 1))
          () => _strike(p, KroneAbility.huntress, player, () => hit.add(p)),
        () {
          if (hit.isEmpty) return;
          _drain(player, KroneAbility.huntress);
          _skipped.addAll(hit);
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
    });
  }

  void _judge(int player, Card card, int factor, _Step used) {
    final cards = _distinct(
      _hands.expand((h) => h).where((c) => !_isBurden(c)),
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
    final targets = {
      for (var p = 0; p < playerCount; p++)
        if (p != player)
          for (final c in _hands[p])
            if (!gone.contains(c)) c,
      for (final l in _laid)
        if (l.player != player) l.card,
      for (final e in _effects)
        if (e.owner != player) e.source,
      for (final f in _frosts)
        if (f.owner != player) f.source,
      if (_puppet case final p?) p.source,
    }.where(
      (c) =>
          !const {null, KroneAbility.pilot, KroneAbility.breakwater}
              .contains(kroneAbilityOf(c)) &&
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
      _stripped[card] = (player, _time);
      _effects.removeWhere((e) => e.source == card);
      _frosts.removeWhere((f) => f.source == card);
      _rising.remove(card);
      if (_puppet?.source == card) _puppet = null;
      final laid = _laid.where((l) => l.card == card).firstOrNull;
      if (laid == null) return;
      _laid.remove(laid);
      _events.add(KroneGone(laid.player, card));
    }

    final holder = [
      for (final l in _laid)
        if (l.card == card) l.player,
      for (var p = 0; p < playerCount; p++)
        if (_hands[p].contains(card)) p,
    ].firstOrNull;
    if (holder != null &&
        (_isShielded(holder) || _laid.any((l) => l.card == card))) {
      _strike(holder, KroneAbility.breakwater, player, strip);
    } else {
      strip();
    }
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
      _discard(player, KroneAbility.loadmaster, [...own, ...chosen]);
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
                      kroneAbilityOf(c) != null &&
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

  void _ward(int player, Card card, int factor, _Step used) => _askOption(
        player,
        KroneAbility.ward,
        const [
          [0],
          [1],
        ],
        (choice) {
          used();
          _drain(player, KroneAbility.ward);
          final attack = choice == 0;
          final roll = Die.d4.roll(_random);
          final rounds = roll * factor;
          _events.add(
            KroneWard(player, roll, attack: attack, rounds: rounds),
          );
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
        },
        optional: true,
      );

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

  /// Diebin und Wiedergänger holen Karten zurück, die Schwarzmagierin bleibt.
  void _redeem(Claim claim) {
    final Claim(:owner, :ability, :card, :play) = claim;
    if (!isPlaying(owner)) return;
    if (ability == KroneAbility.darkMage) {
      if (!_table.remove(card)) return;
      _useUp(card, ability);
      _laid.add(Laid(owner, card, ability, _time));
      _events.add(KroneLaid(owner, card));
      return;
    }
    final factor = _factor(owner, ability);
    final beaten = play != _trick.last;
    final own = [
      for (final e in _trick)
        if (e.player == owner) ...e.cards,
    ];
    final List<Card> cards;
    final Set<Card> single;
    if (ability == KroneAbility.thief) {
      cards = [
        for (final c in _table)
          if (c != card || beaten) c,
      ];
      single = cards.toSet();
    } else {
      cards = [
        for (final c in _table)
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
        _table.removeWhere(chosen.contains);
        _hands[owner] = [..._hands[owner], ...chosen]..sort(_byRank);
        _necromancerLeaves(chosen.where((c) => !own.contains(c)));
        _useUp(card, ability);
        _drain(owner, ability, when: chosen.where(single.contains).length > 1);
        // Der Wiedergänger erneuert sich selbst.
        if (ability == KroneAbility.revenant) _spent.remove(card);
        _events.add(KroneTaken(owner, ability, chosen));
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
            first && (kroneAbilityOf(c) != ability || _necromancerClaims),
          KroneAbility.loadmaster => true,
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
    ];
  }

  /// [player] nutzt [card] zwischen zwei Stichen. Ruft [done] auf, wenn er es
  /// sich nicht anders überlegt.
  void _actBetween(
    int player,
    Card card,
    KroneAbility ability,
    _Step done,
  ) {
    final factor = _factor(player, ability);
    void used() {
      done();
      _useUp(card, ability);
    }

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
            _impose(
              KroneMark.resting,
              card,
              player,
              player,
              2,
              from: _time + 1,
            );
            _rising[card] = _time + 5;
            _events.add(KroneRetreat(player, card));
          },
          optional: true,
        );
      default:
        throw ArgumentError.value(ability);
    }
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
        _note(card, KroneAbility.necromancer);
        final own = kroneAbilityOf(card) == KroneAbility.necromancer;
        if (own && _forNecromancer()) _spent.add(card);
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
    final hand = _hands[target];
    final now = situation(target);
    final sets = [
      for (var i = 0; i < hand.length; i++) ...[
        if (now.readings([hand[i]]).isNotEmpty) [i],
        for (var j = i + 1; j < hand.length; j++)
          if (now.readings([hand[i], hand[j]]).isNotEmpty) [i, j],
      ],
    ];
    if (sets.isEmpty) {
      if (_trick.isNotEmpty) return _pass(target);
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
        optional: _trick.isNotEmpty && !now.mustBeat,
      ),
      (choices) {
        if (choices.isEmpty) return _passFor(puppet);
        final readings = now.readings([for (final i in choices) hand[i]]);
        if (readings.length == 1) return _lay(target, readings.single);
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
          (choice) => _lay(target, readings[choice.single]),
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
