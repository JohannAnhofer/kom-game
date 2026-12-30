part of 'round.dart';

/// So lange dauert es, wenn es nie endet. Mehr als 31 Stellen kann man im Browser
/// nicht verschieben.
const _never = 1 << 30;

/// Pack 9: was die Zeit, die Reihenfolge und die Orte der anderen betrifft, und
/// zwei Karten, die von Hand zu Hand gehen.
extension _Pack9 on KroneRound {
  /// Ein Schritt nach dem anderen für jeden der [players].
  void _each(Iterable<int> players, void Function(int) step) =>
      _first([for (final p in players) () => step(p)]);

  // --- Mitternacht ---------------------------------------------------------

  /// Gerade vergeht keine Zeit.
  bool get _isHalted => _time < (_halt?.$2 ?? 0);

  /// Was bei [from] beginnt, wird erst gezählt, wenn wieder Zeit vergeht.
  int _later(int from) => max(from, _halt?.$2 ?? 0);

  /// Mitternacht: In den nächsten [rounds] Runden vergeht keine Zeit.
  void _haltTime(int player, int rounds) {
    for (final source in _timed().keys.toList()) {
      _prolong(source, rounds);
    }
    for (final loan in _loans) {
      for (final (i, e) in loan.before.indexed) {
        if (e.isFixed) continue;
        loan.before[i] = e.during(e.from, e.until + 2 * rounds);
      }
    }
    for (final l in _laid) {
      if (l.ability.isPlace && l.due > _time) l.due += 2 * rounds;
    }
    _halt = (player, _time + 2 * rounds + 1);
    _events.add(KroneCast(player, KroneAbility.midnight, 0, rounds: rounds));
  }

  // --- Beim Ausspielen -----------------------------------------------------

  /// Geheimbund: Hinter einer Handkarte von [player], verdoppelt auch zweien,
  /// stehen jetzt mehr.
  void _rally(int player, Card card, int factor, _Step used) {
    const ability = KroneAbility.secretSociety;
    final cards = [
      for (final c in _hands[player])
        if (!_isBeyond(c) && !_isBurden(c)) c,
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
        limit: factor,
      ),
      (choices) {
        if (choices.isEmpty) return;
        used();
        _drain(player, ability, when: choices.length > 1);
        for (final i in choices) {
          final roll = Die.d4.roll(_random);
          _crowds.add(
            Crowd(cards[i], card, player, _stamp, kroneOneAsFive(roll)),
          );
          _events.add(
            KroneCast(player, ability, roll, target: player, card: cards[i]),
          );
        }
      },
    );
  }

  /// Geheimgang: Die Orte aller Mitspieler gehören für eine Weile [player], von
  /// jedem nutzt er einen.
  void _infiltrate(int player, Card card, int factor, _Step used) {
    const ability = KroneAbility.secretPassage;
    used();
    _drain(player, ability);
    final roll = Die.d4.roll(_random);
    final rounds = kroneOneAsFive(roll) * factor;
    final loan = Loan(card, player, _stamp, _endOf(player, rounds));
    _loans.add(loan);
    _events.add(KroneCast(player, ability, roll, rounds: rounds));
    void open(Laid place) {
      place.open = true;
      _events.add(KroneMoved(player, place.card));
    }

    void enter(int host) {
      loan.hosts.add(host);
      final places = [
        for (final l in _laid)
          if (l.player == host && l.ability.isPlace && l.host == null) l,
      ];
      for (final l in places) {
        if (l.open) loan.opened.add(l);
        loan.items[l] = host;
        l
          ..player = player
          ..host = host
          ..open = false
          ..stored.clear();
        _events.add(KroneLaid(player, l.card));
      }
      if (places.isEmpty) return;
      if (places.length == 1) return open(places.single);
      _ask(
        KroneQuestion(
          _decider(player),
          KroneAsk.cards,
          ability,
          on: player,
          cards: [for (final l in places) l.card],
          single: {for (final l in places) l.card},
          to: host,
          optional: false,
        ),
        (choices) => open(places[choices.single]),
      );
    }

    _each(
      _rivals(player),
      (p) => _strike(p, ability, player, () => enter(p)),
    );
  }

  /// Der Geheimgang, durch den [player] gerade keine Orte nutzen kann.
  Loan? _passageOver(int player) => _unmoved.contains(player)
      ? null
      : _loans.where((l) => l.hosts.contains(player)).firstOrNull;

  /// Abgrund: Jeder Mitspieler legt je Pack im Spiel eine Karte ab Bube ab.
  void _swallow(int player, int factor, _Step used) {
    const ability = KroneAbility.abyss;
    used();
    _drain(player, ability);
    _each(_rivals(player), (p) {
      _strike(p, ability, player, () {
        final cards = _noble(p, _loose(p));
        if (cards.isEmpty) return;
        _surrender(
          ability,
          p,
          player,
          cards,
          _packs * factor,
          (some) => _discard(p, ability, some),
        );
      });
    });
  }

  /// Welche der [cards] von [player] ab Bube und nicht negativ sind.
  List<Card> _noble(int player, List<Card> cards) {
    final gone = spent;
    return [
      for (final c in cards)
        if (!(_rankOf(c) < Rank.jack) &&
            !kronePurelyNegative(c) &&
            (gone.contains(c) || !(_own(c)?.isNegative ?? false)))
          c,
    ];
  }

  // --- Beim Stechen --------------------------------------------------------

  /// [player] hat [victim] gestochen und kann die Gedankenleserin nutzen. Mit
  /// dem Bergecho sieht man stattdessen seine Karten.
  void _readMind(int player, int victim) {
    const ability = KroneAbility.mindReader;
    if (!isPlaying(player) || _unmoved.contains(victim)) return;
    final item = _ready(player, ability).firstOrNull;
    final (from, to) = switch (_echoOn(player)) {
      null => (victim, player),
      final by => (player, by),
    };
    if (item == null || _loose(from).isEmpty) return;
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.option,
        ability,
        on: player,
        to: victim,
        options: const [
          [1],
        ],
      ),
      (choices) {
        if (choices.isEmpty) return;
        _useItem(item);
        _strike(from, ability, to, () {
          _highest(ability, from, to, _loose(from), 2, (shown) {
            _ask(
              KroneQuestion(
                _decider(to),
                KroneAsk.cards,
                ability,
                on: to,
                cards: shown,
                owners: List.filled(shown.length, from),
                single: shown.toSet(),
              ),
              (choices) {
                if (choices.isEmpty) return;
                _give([shown[choices.single]], from, to, ability);
                _first([() => _settle(from)]);
              },
            );
          });
        });
      },
    );
  }

  /// Beim zweiten Mal sperrt der Siebte Sinn [card] die letzten zwei, die
  /// [player] gestochen hat.
  void _trample(int player, Card card) {
    const ability = KroneAbility.seventhSense;
    final targets = _echoOn(player) == null
        ? (_victims[player] ?? const <int>[]).where(isPlaying).take(2)
        : [player];
    _each(
      targets.toList(),
      (p) => _strike(
        p,
        ability,
        player,
        lasting: true,
        () => _lock(card, ability, player, p, 1),
      ),
    );
  }

  // --- Sphinx --------------------------------------------------------------

  /// Zu Beginn der Runde würfelt, wer die Sphinx hat.
  void _askSphinx() {
    const ability = KroneAbility.sphinx;
    bool isSphinx(Card c) =>
        kroneAbilityOf(c) == ability && !_spent.contains(c);
    final p = _hands.indexWhere((h) => h.any(isSphinx));
    if (p < 0) return;
    final card = _hands[p].firstWhere(isSphinx);
    // Um Mitternacht bleibt es bei dem, was gerade gilt.
    if (_effects.any(
      (e) => e.source == card && e.target == p && e.until > _time,
    )) {
      return;
    }
    final last = _riddle?.$1 == p ? _riddle!.$2 : 0;
    _strike(p, ability, p, lasting: true, () {
      int roll;
      do {
        roll = Die.d4.roll(_random);
      } while (roll == last);
      void suffer(int what) {
        _riddle = (p, what);
        _events.add(KroneCast(p, ability, roll, rounds: 1, value: what));
        final amount = switch (what) {
          1 => Die.d4.roll(_random),
          2 => 2,
          _ => 0,
        };
        _impose(
          switch (what) {
            1 => KroneMark.lowered,
            2 => KroneMark.fewer,
            _ => KroneMark.silenced,
          },
          card,
          p,
          p,
          1,
          from: _time,
          amount: amount,
        );
        if (what == 1) _events.add(KroneShifted(p, p, -amount, 1));
      }

      if (roll < 4) return suffer(roll);
      final options = [
        for (var what = 1; what <= 3; what++)
          if (what != last) [what],
      ];
      _askOption(p, ability, options, (i) => suffer(options[i].single));
    });
  }

  // --- Geheimrat -----------------------------------------------------------

  /// Wer gerade die Reihenfolge bestimmt, und seine Karte.
  Effect? get _council => _effects
      .where(
        (e) =>
            e.mark == KroneMark.presiding &&
            _applies(e, e.target) &&
            isPlaying(e.target) &&
            !_isSilenced(e.target),
      )
      .firstOrNull;

  /// [leader] spielt an. Wie es danach reihum geht, bestimmt der Geheimrat.
  void _arrange(int leader) {
    final council = _council;
    if (council == null) return;
    final others = _after(leader).where(isPlaying).toList();
    if (others.length < 2) return;
    _ask(
      KroneQuestion(
        _decider(council.target),
        KroneAsk.order,
        KroneAbility.privyCouncil,
        on: council.target,
        players: others,
        to: leader,
      ),
      (choices) {
        if (choices.isEmpty) return;
        final order = [
          leader,
          for (final i in choices) others[i],
          ..._after(leader).where((p) => !others.contains(p)),
        ];
        _order = order;
        _events.add(
          KroneReseated(
            council.target,
            List.of(order),
            ability: KroneAbility.privyCouncil,
          ),
        );
      },
    );
  }

  /// [player] will [play] legen. Der Geheimrat kann ihn zwingen, die Karten
  /// zurückzunehmen, und ist dann fort. Sonst folgt [then].
  void _offerRecall(int player, KronePlay play, _Step then) {
    const ability = KroneAbility.privyCouncil;
    final council = _council;
    final now = situation(player);
    if (council == null ||
        council.target == player ||
        _unmoved.contains(player) ||
        _side != null && _trick.isEmpty ||
        // Gegen den Basilisken hilft nichts.
        play.cards.any((c) => now.abilityOf(c) == KroneAbility.basilisk)) {
      return then();
    }
    final by = council.target;
    _ask(
      KroneQuestion(
        _decider(by),
        KroneAsk.option,
        ability,
        on: by,
        cards: play.cards,
        options: [
          [play.rank.index, play.size],
        ],
        to: player,
      ),
      (choices) {
        if (choices.isEmpty) return then();
        _effects.remove(council);
        _events.add(
          KroneFeat(by, ability, target: player, cards: List.of(play.cards)),
        );
        _strike(player, ability, by, blocked: then, () {
          _acted.add(player);
          _quaking = null;
          // Wer sich vorgedrängt hat, war gar nicht an der Reihe.
          if (_jumped.isNotEmpty) return _jumped.clear();
          _first([() => _advance(player)]);
        });
      },
    );
  }

  // --- Phantom -------------------------------------------------------------

  /// Wer das Phantom bekommen hat, darf es gleich weitergeben.
  void _watchGhost() {
    final ghost = _ghost;
    if (ghost == null || !_begun || _acting != null) return;
    final holder = _hands.indexWhere((h) => h.contains(ghost));
    if (holder < 0) {
      _haunt = null;
    } else if (_haunt?.player != holder) {
      _haunt = Hoard(holder, _never);
      _first([
        () => _welcome(holder, {holder})
      ]);
    }
  }

  /// [player] hat das Phantom gerade bekommen. Die [asked] wurden schon gefragt.
  void _welcome(int player, Set<int> asked) {
    const ability = KroneAbility.phantom;
    if (!_hands[player].contains(_ghost)) return;
    _askOption(
      player,
      ability,
      // 0 behält es, 1 gibt es weiter.
      const [
        [0],
        [1],
      ],
      (choice) {
        if (choice == 1) return _handGhost(player, asked);
        final roll = Die.d6.roll(_random);
        _haunt = Hoard(player, _endOf(player, roll));
        _events.add(KroneCast(player, ability, roll, rounds: roll));
      },
    );
  }

  /// Das Phantom geht von [from] an den vor ihm, der noch nicht unter den
  /// [asked] ist. Gibt es keinen, ist es fort.
  void _handGhost(int from, Set<int> asked) {
    const ability = KroneAbility.phantom;
    final ghost = _ghost!;
    final to = KroneRound._round(from, _seating)
        .reversed
        .where((p) => isPlaying(p) && !asked.contains(p))
        .firstOrNull;
    final inHand = _hands[from].contains(ghost);
    if (to == null) {
      _hands[from].remove(ghost);
      _unstore([ghost]);
      _haunt = null;
      _events.add(
        inHand
            ? KroneDiscarded(from, ability, [ghost])
            : KroneGone(from, ghost),
      );
      return _settle(from);
    }
    _haunt = Hoard(to, _never);
    _renew(ghost);
    inHand ? _give([ghost], from, to, ability) : _take(to, ability, [ghost]);
    _first([
      () => _settle(from),
      () => _welcome(to, {...asked, to}),
    ]);
  }

  /// Zu Beginn einer Runde muss das Phantom vielleicht weiter.
  void _passGhost() {
    final haunt = _haunt;
    if (haunt == null || haunt.due > _time) return;
    _handGhost(haunt.player, {haunt.player});
  }

  /// Nach dem Stich, in dem es gelegt wurde, geht das Phantom weiter.
  void _loseGhost() {
    final ghost = _ghost;
    if (ghost == null || !_table.remove(ghost)) return;
    final by = _trick.lastWhere((e) => e.cards.contains(ghost)).player;
    _handGhost(by, {by});
  }

  // --- Namenloser ----------------------------------------------------------

  /// Wer den Namenlosen gerade hat oder zuletzt gespielt hat.
  int? get _bearer {
    final holder = _hands.indexWhere((h) => h.contains(_nameless));
    return holder < 0 ? _onStage : holder;
  }

  /// Jeder zieht, was der Namenlose bei ihm kann, und darf einmal neu ziehen.
  void _drawMasks() {
    final masks = [...kroneMasks]..shuffle(_random);
    for (var p = 0; p < playerCount; p++) {
      _masks[p] = masks.removeLast();
    }
    _each([for (var p = 0; p < playerCount; p++) p], (p) {
      _ask(
        KroneQuestion(
          p,
          KroneAsk.option,
          KroneAbility.nameless,
          options: [
            [_masks[p]!.index],
          ],
        ),
        (choices) {
          if (choices.isNotEmpty) _masks[p] = masks.removeLast();
        },
      );
    });
  }

  /// Liegt der Namenlose nicht mehr, würfeln alle um ihn, die ihn noch nicht
  /// gespielt haben.
  void _passMask() {
    final card = _nameless;
    if (card == null || _onStage == null) return;
    if (_laid.any((l) => l.card == card || l.builder == card)) return;
    _onStage = null;
    _swaps.remove(card);
    _learned.remove(card);
    var rolling = [
      for (var p = 0; p < playerCount; p++)
        if (isPlaying(p) && !_unveiled.contains(p)) p,
    ];
    if (rolling.isEmpty) return;
    while (rolling.length > 1) {
      final rolls = KroneRolled({
        for (final p in rolling) p: Die.d20.roll(_random),
      });
      _events.add(KroneContest(rolls.rolls));
      rolling = rolls.best;
    }
    final heir = rolling.single;
    _spent.remove(card);
    if (_giantDone && _masks[heir] == KroneAbility.giantPirate) {
      _spent.add(card);
    }
    _take(heir, KroneAbility.nameless, [card]);
  }
}
