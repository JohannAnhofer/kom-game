part of 'round.dart';

/// Pack 6: die Orte und was sonst noch neu ist.
extension _Pack6 on KroneRound {
  // --- Orte ----------------------------------------------------------------

  /// Der aktive Ort von [player].
  Laid? _openPlaceOf(int player) => _laid
      .where((l) => l.player == player && l.ability.isPlace && l.open)
      .firstOrNull;

  /// [card] liegt ab jetzt als Ort vor [player]: offen, wenn er noch keinen
  /// aktiven hat, sonst verdeckt daneben.
  void _found(int player, Card card, KroneAbility ability) {
    _table.remove(card);
    _useUp(card, ability);
    _laid.add(
      Laid(player, card, ability, _stamp)..open = _openPlaceOf(player) == null,
    );
    _events.add(KroneLaid(player, card));
  }

  /// [laid] verschwindet, ein Ort mitsamt dem Baumeister. Was in der
  /// Schatzkammer lag, ist wieder auf der Hand.
  void _clear(Laid laid) {
    _laid.remove(laid);
    _events.add(KroneGone(laid.player, laid.card));
    if (laid.builder case final builder?) {
      _events.add(KroneGone(laid.player, builder));
    }
  }

  /// Wer fertig ist, braucht keine Orte mehr.
  void _abandon() {
    for (final l in _laid.toList()) {
      if (isPlaying(l.player)) continue;
      if (l.ability.isPlace || l.ability == KroneAbility.scholar) _clear(l);
    }
  }

  void _unstore(Iterable<Card> cards) {
    for (final l in _laid) {
      l.stored.removeAll(cards);
    }
  }

  /// Was [player] in der Zwischenrunde mit seinen Orten tun kann: einmal
  /// wechseln und einmal an die Schatzkammer gehen. Die Sirene darf nicht
  /// hineinsehen.
  List<(Card, KroneAbility)> _places(int player) => [
        if (!_stowed.contains(player) && _puppet?.target != player)
          for (final l in _ready(player, KroneAbility.treasury))
            if (_storable(player, l).isNotEmpty) (l.card, l.ability),
        if (!_switched.contains(player))
          for (final l in _laid)
            if (l.player == player && !l.open) (l.card, l.ability),
      ];

  /// [player] nutzt zwischen zwei Stichen seinen Ort [card] oder öffnet ihn.
  void _visitBetween(
    int player,
    Card card,
    _Step done, {
    required bool chosen,
  }) {
    final place = _laid.firstWhere((l) => l.card == card);
    if (place.open) return _store(player, place, done);
    void move() {
      done();
      _switched.add(player);
      _moveTo(player, place);
    }

    if (chosen) return move();
    _askOption(
      player,
      place.ability,
      const [
        [1],
      ],
      (_) => move(),
      optional: true,
    );
  }

  /// [player] wechselt zum Ort [next]. Der alte bleibt nur, wenn er gleich hoch
  /// ist.
  void _moveTo(int player, Laid next) {
    final old = _openPlaceOf(player);
    if (old != null && _rankOf(old.card) == _rankOf(next.card)) {
      old.open = false;
      old.stored.clear();
    } else if (old != null) {
      _clear(old);
    }
    next.open = true;
    _events.add(KroneMoved(player, next.card));
  }

  /// Karten, die [player] in die Schatzkammer legen oder herausnehmen kann. Ist
  /// sie voll, sind es nur die darin.
  List<Card> _storable(int player, Laid treasury) {
    final stored = storedBy(player);
    final full = stored.length >= 2 * treasury.factor;
    return [
      for (final c in _hands[player])
        if (stored.contains(c) ||
            !full && !kronePurelyNegative(c) && !kroneUntouchable(c))
          c,
    ];
  }

  void _store(int player, Laid treasury, _Step done) {
    final cards = _storable(player, treasury);
    _ask(
      KroneQuestion(
        player,
        KroneAsk.cards,
        KroneAbility.treasury,
        cards: cards,
        single: cards.toSet(),
        limit: treasury.factor,
      ),
      (choices) {
        if (choices.isEmpty) return;
        done();
        _stowed.add(player);
        for (final i in choices) {
          if (treasury.stored.remove(cards[i])) continue;
          if (storedBy(player).length >= 2 * treasury.factor) continue;
          treasury.stored.add(cards[i]);
        }
        _events.add(KroneFeat(player, KroneAbility.treasury));
      },
    );
  }

  /// Zu Beginn einer Runde wirken Kloster, Wirtshaus und Verlies von [player],
  /// jedes nur in jeder zweiten. Den letzten Stich hat [winner] gewonnen.
  void _visit(int player, int winner) {
    if (!isPlaying(player) || _isLocked(player) || _isResting(player)) return;
    for (final ability in const [
      KroneAbility.monastery,
      KroneAbility.tavern,
      KroneAbility.dungeon,
    ]) {
      final place = _ready(player, ability).firstOrNull;
      if (place == null || place.due > _time) continue;
      place.due = _time + 4;
      switch (ability) {
        case KroneAbility.monastery:
          _hush(player, place);
        case KroneAbility.tavern:
          _carouse(player, place, again: _seen.contains(KroneAbility.cook));
        default:
          _incarcerate(player, place, winner);
      }
      return;
    }
  }

  /// Kloster: Eine Karte hat in dieser Runde keine Fähigkeit.
  void _hush(int player, Laid place) {
    const ability = KroneAbility.monastery;
    final cards = [
      ..._gifted([player, ..._rivals(player)]),
      for (final l in _laid)
        if (l.player != player) l.card,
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
        limit: place.factor,
      ),
      (choices) => _first([
        for (final i in choices)
          () {
            final card = cards[i];
            final lies = _laid.where((l) => l.card == card).firstOrNull;
            final holder =
                lies?.player ?? _hands.indexWhere((h) => h.contains(card));
            void hush() {
              _impose(
                KroneMark.hushed,
                place.card,
                player,
                holder,
                1,
                from: _time,
                card: card,
              );
              _events.add(KroneFeat(player, ability, cards: [card]));
            }

            lies != null || _isShielded(holder)
                ? _strike(holder, ability, player, hush)
                : hush();
          },
      ]),
    );
  }

  /// Wirtshaus: Der Würfel sagt, was in dieser Runde stärker ist. Mit [again]
  /// darf man einmal neu würfeln.
  void _carouse(int player, Laid place, {required bool again}) {
    const ability = KroneAbility.tavern;
    final roll = Die.d4.roll(_random);
    // 1 macht höher, 2 zählt mehr, 3 ist beides zusammen.
    void enjoy(int what) {
      for (final (bit, mark) in const [
        (1, KroneMark.raised),
        (2, KroneMark.more),
      ]) {
        if (what & bit == 0) continue;
        _impose(
          mark,
          place.card,
          player,
          player,
          1,
          from: _time,
          amount: place.factor,
        );
      }
      _events.add(KroneCast(player, ability, roll, rounds: 1, value: what));
    }

    void choose() {
      if (roll < 3) return enjoy(roll);
      if (roll == 4) return enjoy(3);
      _askOption(
        player,
        ability,
        const [
          [1],
          [2],
        ],
        (choice) => enjoy(choice + 1),
      );
    }

    if (!again) return choose();
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.option,
        ability,
        on: player,
        options: [
          [0, roll],
        ],
      ),
      (choices) =>
          choices.isEmpty ? choose() : _carouse(player, place, again: false),
    );
  }

  /// Verlies: Der Würfel sagt, wer im Stich gesperrt ist, der jetzt beginnt.
  void _incarcerate(int player, Laid place, int winner) {
    const ability = KroneAbility.dungeon;
    final die = kroneDungeonDie(playerCount);
    final leader = _leader(winner);
    final order = [player, ..._after(player)];
    int roll;
    int target;
    do {
      roll = die.roll(_random);
      target = order[roll % playerCount];
    } while (target == player || target == leader);
    _events.add(
      KroneCast(player, ability, roll, rounds: place.factor, target: target),
    );
    _strike(target, ability, player, lasting: true, () {
      _impose(
        KroneMark.locked,
        place.card,
        player,
        target,
        place.factor,
        from: _time,
      );
    });
  }

  /// Wer die Poststation hat, darf sich am Ende des Stichs etwas nehmen. Ob
  /// jemand gefragt wird.
  bool _offerMail() {
    const ability = KroneAbility.postStation;
    final asked = _collected ??= {};
    for (final p in [_trickWinner, ..._after(_trickWinner)]) {
      final most = _placeOf(p, ability);
      if (most == 0 || !isPlaying(p) || _isLocked(p) || !asked.add(p)) continue;
      final jacks = _seen.contains(KroneAbility.courier);
      final cards = [
        for (final c in _table)
          if (c.rank < Rank.jack || jacks && c.rank == Rank.jack) c,
      ];
      if (cards.isEmpty) continue;
      _ask(
        KroneQuestion(
          _decider(p),
          KroneAsk.cards,
          ability,
          on: p,
          cards: cards,
          single: cards.toSet(),
          limit: most,
        ),
        (choices) {
          if (choices.isNotEmpty) {
            final chosen = [for (final i in choices) cards[i]];
            _table.removeWhere(chosen.contains);
            _take(p, ability, chosen);
          }
          _endTrick();
        },
      );
      return true;
    }
    return false;
  }

  // --- Beim Ausspielen -----------------------------------------------------

  /// Goldzepter und Intrigant: Eine Karte ist höher oder niedriger.
  void _alter(int player, Card card, KroneAbility ability, _Step used) {
    final raises = ability == KroneAbility.goldenScepter;
    // Zuerst die eigenen, danach was die anderen haben. Gleiche Zahlen stehen
    // dort nur einmal, sonst wüsste man, wie viele es sind.
    final cards = [
      for (final c in _hands[player])
        if (!kroneUntouchable(c)) c,
    ];
    final own = cards.length;
    for (final c in sortedCards(_rivals(player).expand(_exposed))) {
      if (!cards.skip(own).any((o) => kroneSameCard(o, c))) cards.add(c);
    }
    // Rein negative kann man nur erhöhen.
    if (!raises) cards.removeWhere(kronePurelyNegative);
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
        void change() {
          final roll = Die.d4.roll(_random);
          final amount = kroneOneAsFive(roll);
          _lifts.add(
            Lift(chosen, card, player, _stamp, raises ? amount : -amount),
          );
          _events.add(
            KroneCast(player, ability, roll, target: target, card: chosen),
          );
        }

        raises || target == player
            ? change()
            : _strike(target, ability, player, change);
      },
    );
  }

  /// Die Köchin: Jeder Mitspieler bekommt eine Karte. Nach dem Wirtshaus darf
  /// es jede sein, muss aber nicht.
  void _serve(int player, _Step used) {
    const ability = KroneAbility.cook;
    final free = _seen.contains(KroneAbility.tavern);
    // Dann ist sie nicht mehr negativ, und der Verräter hält sie auf.
    if (free && _isBetrayed(player)) return;
    used();
    void serve(int guest) {
      final gone = spent;
      final cards = [
        for (final c in _hands[player])
          if (!kroneUntouchable(c) &&
              (free || !(_rankOf(c) < Rank.jack)) &&
              (gone.contains(c) || !(_own(c)?.isNegative ?? false)))
            c,
      ];
      if (cards.isEmpty) return;
      void give(int i) => _give([cards[i]], player, guest, ability);
      if (!free && cards.length == 1) return give(0);
      _ask(
        KroneQuestion(
          _decider(player),
          free ? KroneAsk.cards : KroneAsk.gift,
          ability,
          on: player,
          cards: cards,
          single: free ? cards.toSet() : const {},
          to: guest,
          count: free ? 0 : 1,
          optional: free,
        ),
        (choices) => choices.forEach(give),
      );
    }

    _first([
      for (final p in _rivals(player))
        () => _strike(p, ability, player, () => serve(p)),
    ]);
  }

  /// Der Baumeister reißt einen Ort ab oder baut am Ende des Stichs den eigenen
  /// aus.
  void _build(KronePlayed played, Card card, _Step used) {
    const ability = KroneAbility.masterBuilder;
    final player = played.player;
    final own = _openPlaceOf(player);
    final builds = isPlaying(player) &&
        (own == null
            ? _claims.any((c) => c.owner == player && c.ability.isPlace)
            : own.builder == null);
    final places = [
      for (final l in _laid)
        if (l.ability.isPlace && l.open) l,
    ];
    final options = [
      if (builds) [0],
      if (places.isNotEmpty) [1],
    ];
    if (options.isEmpty) return;
    void raze(Laid place) {
      used();
      void clear() {
        _events.add(
          KroneFeat(
            player,
            ability,
            target: place.player,
            other: place.ability,
          ),
        );
        _clear(place);
      }

      place.player == player
          ? clear()
          : _strike(place.player, ability, player, clear);
    }

    _askOption(
      player,
      ability,
      options,
      (choice) {
        if (options[choice].single == 0) {
          _claims.add(Claim(ability, card, played, _pulled[card]));
          return;
        }
        if (places.length == 1) return raze(places.single);
        _ask(
          KroneQuestion(
            _decider(player),
            KroneAsk.cards,
            ability,
            on: player,
            cards: [for (final l in places) l.card],
            owners: [for (final l in places) l.player],
            single: {for (final l in places) l.card},
            optional: false,
          ),
          (choices) => raze(places[choices.single]),
        );
      },
      optional: true,
    );
  }

  /// Der Baumeister [card] legt sich neben den aktiven Ort von [player].
  void _extend(int player, Card card) {
    final place = _openPlaceOf(player);
    if (place == null || place.builder != null || !_table.contains(card)) {
      return;
    }
    _table.remove(card);
    _useUp(card, KroneAbility.masterBuilder);
    place.builder = card;
    _events.add(
      KroneFeat(player, KroneAbility.masterBuilder, other: place.ability),
    );
  }

  /// Der Basilisk: Die anderen sind zwei Runden gesperrt, und [player] nutzt
  /// bis dahin keine Fähigkeiten. Dagegen hilft nichts, also fragt es niemanden.
  void _petrify(int player, Card card, _Step used) {
    used();
    for (final p in _rivals(player)) {
      _impose(KroneMark.locked, card, player, p, 2, from: _time + 2);
    }
    _impose(KroneMark.silenced, card, player, player, 3, from: _time);
    _events.add(KroneFeat(player, KroneAbility.basilisk));
  }

  // --- Eilbotin ------------------------------------------------------------

  /// So viele Stiche beginnen ab jetzt von [from] bis vor [until].
  int _tricksIn(int from, int until) {
    var n = 0;
    for (var t = max(from, _time); t < until; t++) {
      if (t.isEven) n++;
    }
    return n;
  }

  /// Ob gerade etwas für eine Zeit wirkt.
  bool get _canHurry =>
      _effects.any((e) => !e.isFixed && _tricksIn(e.from, e.until) > 0) ||
      (_ring != null && uses.containsKey(_ring!.card));

  /// Alle Zeiten sind nur noch halb so lang, nach der Poststation noch eine
  /// Runde kürzer.
  void _hurry() {
    _seen.add(KroneAbility.courier);
    final less = _seen.contains(KroneAbility.postStation) ? 1 : 0;
    int half(int rounds) => max(0, rounds ~/ 2 - less);
    for (final (i, e) in _effects.indexed) {
      if (e.isFixed) continue;
      final wait = _tricksIn(_time, e.from);
      final from = e.from - 2 * (wait - half(wait));
      final until = max(from, _time) + 2 * half(_tricksIn(e.from, e.until));
      _effects[i] = e.during(from, until);
      // Was auf das Ende gewartet hat, kommt auch früher.
      for (final f in _frosts) {
        if (f.source == e.source && f.until == e.until) f.until = until;
      }
      if (e.mark == KroneMark.resting && _rising[e.source] == e.until) {
        _rising[e.source] = until;
      }
    }
    if (_ring case final ring?) {
      int sooner(int at) => _time + 1 + 2 * half(_tricksIn(_time, at));
      if (ring.struck) {
        ring.until = sooner(ring.until);
      } else {
        ring.free = sooner(ring.free);
        ring.until = ring.free + 2 * ring.rounds;
      }
    }
  }

  // --- Gelehrter -----------------------------------------------------------

  /// Diese Fähigkeiten kann er lernen: alle, die beim Ausspielen etwas bewirken
  /// und sich danach nicht vor den Spieler legen, außer dem Wiedergänger. Was
  /// nur Buben oder Damen stärkt, hülfe einem König nicht.
  static bool _isTeachable(KroneAbility ability) => switch (ability.use) {
        KroneUse.counts => const {
            KroneAbility.juggler,
            KroneAbility.giant,
            KroneAbility.impostor,
          }.contains(ability),
        KroneUse.acts => ability.uses == 0 &&
            !ability.isPlace &&
            !ability.isPurelyNegative &&
            !const {
              KroneAbility.revenant,
              KroneAbility.darkMage,
              KroneAbility.scholar,
              KroneAbility.masterBuilder,
              KroneAbility.basilisk,
            }.contains(ability),
        _ => false,
      };

  /// [player] hat [card] mit [ability] gelegt. Liegt der Gelehrte vor ihm, darf
  /// er sie ihm beibringen: einmal, nachdem er sie genutzt hat, sonst statt sie
  /// zu nutzen. [used] ist sie, wenn schon das Legen sie gebraucht hat. [use]
  /// lässt sie wirken.
  void _offerLesson(
    int player,
    Card card,
    KroneAbility ability, {
    required bool used,
    _Step? use,
  }) {
    final scholar = isPlaying(player) && _isTeachable(ability)
        ? _ready(player, KroneAbility.scholar).firstOrNull
        : null;
    final options = [
      if (scholar != null) ...[
        if (!scholar.practised && (used || use != null)) [0],
        if (!used) [1],
      ],
    ];
    if (options.isEmpty) return use?.call();
    _ask(
      KroneQuestion(
        _decider(player),
        KroneAsk.option,
        KroneAbility.scholar,
        on: player,
        cards: [card],
        options: options,
        cause: ability,
      ),
      (choices) {
        if (choices.isEmpty) return use?.call();
        final both = options[choices.single].single == 0;
        if (both) scholar!.practised = true;
        _first([
          if (both && use != null) use,
          () => _teach(scholar!, card, ability),
        ]);
      },
    );
  }

  void _teach(Laid scholar, Card card, KroneAbility ability) {
    if (_own(card) != KroneAbility.doppelganger) _spent.add(card);
    if (!_laid.contains(scholar) || !isPlaying(scholar.player)) return;
    scholar.lessons.add(ability);
    _events.add(
      KroneFeat(scholar.player, KroneAbility.scholar, other: ability),
    );
    if (scholar.lessons.length < 2) return;
    _laid.remove(scholar);
    _spent.remove(scholar.card);
    _swaps.remove(scholar.card);
    _learned[scholar.card] = scholar.lessons;
    _take(scholar.player, KroneAbility.scholar, [scholar.card]);
  }
}
