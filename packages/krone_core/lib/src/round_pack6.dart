part of 'round.dart';

/// Pack 6: die Orte und was sonst noch neu ist.
extension _Pack6 on KroneRound {
  // --- Orte ----------------------------------------------------------------

  /// Die eigenen aktiven Orte von [player].
  List<Laid> _openPlacesOf(int player) => [
        for (final l in _allPlacesOf(player))
          if (l.host == null) l,
      ];

  /// Alle Orte, die [player] gerade nutzt, auch die aus dem Geheimgang.
  List<Laid> _allPlacesOf(int player) => [
        for (final l in _laid)
          if (l.player == player && l.ability.isPlace && l.open) l,
      ];

  /// So viele darf er haben: mit der Schaluppe zwei.
  int _placesFor(int player) => _dinghyOf(player) == null ? 1 : 2;

  Laid? _dinghyOf(int player) => _laid
      .where((l) => l.player == player && l.ability == KroneAbility.dinghy)
      .firstOrNull;

  /// Ob [laid] offen liegt und wirken kann. Hat die Schaluppe gerade keine
  /// Fähigkeit, wirkt nur der erste Ort.
  bool _isActive(Laid laid) {
    if (!laid.open || !laid.ability.isPlace || laid.host != null) {
      return laid.open;
    }
    final dinghy = _dinghyOf(laid.player);
    return dinghy == null ||
        !_effects.any((e) => _hushes(e) && e.card == dinghy.card) ||
        _openPlacesOf(laid.player).first == laid;
  }

  bool _isPlace(Card card) => _own(card)?.isPlace ?? false;

  /// Der Ort [place] wirkt gleich, wenn der Runenschild es nicht dieses eine Mal
  /// verhindert.
  void _use(Laid place, _Step then, {_Step? prevented}) => _announce(
        Acting(
          place.player,
          place.card,
          place.ability,
          prevented: prevented ?? () {},
        ),
        then,
      );

  /// Hinter der Stadtmauer von [player] liegen jetzt Karten, die andere noch
  /// stechen könnten.
  void _wallUp(int player) {
    final wall = _ready(player, KroneAbility.cityWall).firstOrNull;
    if (wall == null || toBeat?.player != player) return;
    if (_rivals(player).every(hasActed)) return;
    _use(wall, () {}, prevented: () => _trick.quelled.add(wall.card));
  }

  /// [card] liegt ab jetzt als Ort vor [player]: offen, wenn er noch keinen
  /// aktiven hat, sonst verdeckt daneben.
  void _found(int player, Card card, KroneAbility ability) {
    _trick.table.remove(card);
    _useUp(card, ability);
    _laid.add(
      Laid(player, card, ability, _stamp)..open = !hasPlace(player),
    );
    _events.add(KroneLaid(player, card));
  }

  /// [laid] verschwindet, ein Ort mitsamt dem Baumeister. Was in der
  /// Schatzkammer lag, ist wieder auf der Hand.
  void _clear(Laid laid) {
    _laid.remove(laid);
    _endMagic(laid.card);
    _events.add(KroneGone(laid.player, laid.card));
    if (laid.builder case final builder?) {
      _events.add(KroneGone(laid.player, builder));
    }
    // Ohne die Schaluppe bleibt nur ein Ort offen.
    final owner = laid.host ?? laid.player;
    _openPlacesOf(owner).skip(_placesFor(owner)).forEach(_close);
  }

  void _close(Laid place) {
    place.open = false;
    place.stored.clear();
  }

  /// Wer fertig ist, braucht keine Orte mehr.
  void _abandon() {
    for (final l in _laid.toList()) {
      if (isPlaying(l.player)) continue;
      if (l.ability.isPlace ||
          l.ability.isPirate ||
          const {
            KroneAbility.scholar,
            KroneAbility.dinghy,
            KroneAbility.blackSpot,
            KroneAbility.minotaur,
            KroneAbility.archmage,
          }.contains(l.ability)) {
        _clear(l);
      }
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
        if (!_stowed.contains(player) && _puppetOf(player) == null)
          for (final l in _ready(player, KroneAbility.treasury))
            if (_storable(player, l).isNotEmpty) (l.card, l.ability),
        for (final l in _ready(player, KroneAbility.sunTemple))
          if (_payers(player, l).isNotEmpty) (l.card, l.ability),
        if (!_switched.contains(player) && _passageOver(player) == null)
          for (final l in _laid)
            if (l.player == player && !l.open && l.host == null)
              (l.card, l.ability),
      ];

  /// [player] nutzt zwischen zwei Stichen seinen Ort [card] oder öffnet ihn.
  void _visitBetween(
    int player,
    Card card,
    _Step done, {
    required bool chosen,
  }) {
    final place = _laid.firstWhere((l) => l.card == card);
    if (place.open) {
      return place.ability == KroneAbility.sunTemple
          ? _tithe(player, place, done)
          : _store(player, place, done);
    }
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
  /// ist. Mit der Schaluppe hat vielleicht noch einer Platz, oder er sucht aus,
  /// welchem der neue folgt.
  void _moveTo(int player, Laid next) {
    void open([Laid? old]) {
      if (old != null) {
        _rankOf(old.card) == _rankOf(next.card) ? _close(old) : _clear(old);
      }
      next.open = true;
      _events.add(KroneMoved(player, next.card));
    }

    if (!hasPlace(player)) return open();
    final all = _openPlacesOf(player);
    if (all.length == 1) return open(all.single);
    _ask(
      KroneQuestion(
        player,
        KroneAsk.cards,
        KroneAbility.dinghy,
        cards: [for (final l in all) l.card],
        single: {for (final l in all) l.card},
        cause: next.ability,
        optional: false,
      ),
      (choices) => open(all[choices.single]),
    );
  }

  /// Karten, die [player] in die Schatzkammer legen oder herausnehmen kann. Ist
  /// sie voll, sind es nur die darin.
  List<Card> _storable(int player, Laid treasury) {
    final stored = storedBy(player);
    final full = _roomIn(treasury) == 0;
    return [
      for (final c in _hands[player])
        if (stored.contains(c) ||
            !full &&
                !kronePurelyNegative(c) &&
                !kroneUntouchable(c) &&
                !_isTreasure(c))
          c,
    ];
  }

  /// So viele Karten passen noch in die Schatzkammer.
  int _roomIn(Laid treasury) =>
      max(0, 2 * treasury.factor - storedBy(treasury.player).length);

  void _store(int player, Laid treasury, _Step done) {
    final cards = _storable(player, treasury);
    final stored = storedBy(player);
    _ask(
      KroneQuestion(
        player,
        KroneAsk.cards,
        KroneAbility.treasury,
        cards: cards,
        single: {
          for (final c in cards)
            if (!stored.contains(c)) c,
        },
        limit: _roomIn(treasury),
      ),
      (choices) {
        if (choices.isEmpty) return;
        done();
        _stowed.add(player);
        final chosen = {for (final i in choices) cards[i]};
        final fresh = chosen.difference(stored);
        void store() {
          treasury.stored
            ..removeAll(chosen)
            ..addAll(fresh);
          _events.add(KroneFeat(player, KroneAbility.treasury));
        }

        // Etwas herausnehmen kann niemand verhindern.
        fresh.isEmpty ? store() : _use(treasury, store);
      },
    );
  }

  /// Zu Beginn einer Runde wirken Kloster, Wirtshaus und Verlies von [player],
  /// jedes nur in jeder zweiten. Den letzten Stich hat [winner] gewonnen.
  void _visit(int player, int winner) {
    if (!isPlaying(player) || _isResting(player)) return;
    for (final ability in const [
      KroneAbility.monastery,
      KroneAbility.tavern,
      KroneAbility.dungeon,
    ]) {
      final place =
          _ready(player, ability).where((l) => l.due <= _time).firstOrNull;
      if (place == null) continue;
      // Ausgebaut wirkt er in jeder Runde.
      place.due = _later(_time) + (place.factor > 1 ? 2 : 4);
      // Wer mehrere Orte hat, nutzt danach den nächsten.
      _first([() => _visit(player, winner)]);
      switch (ability) {
        case KroneAbility.monastery:
          _hush(player, place);
        case KroneAbility.tavern:
          final again = _seen.contains(KroneAbility.cook);
          _use(place, () => _carouse(player, place, again: again));
        default:
          _use(place, () => _incarcerate(player, place, winner));
      }
      return;
    }
  }

  /// Kloster: Eine Karte hat in dieser Runde keine Fähigkeit.
  void _hush(int player, Laid place) {
    const ability = KroneAbility.monastery;
    final cards = [
      ..._gifted([player, ..._rivals(player)]),
      ...{
        for (final l in _laid)
          if (l.player != player) l.card,
      },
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
        if (choices.isEmpty) return;
        _use(place, () {
          final card = cards[choices.single];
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
        });
      },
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
          amount: 1,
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
    if (_echoOn(player) != null) target = player;
    _events.add(
      KroneCast(player, ability, roll, rounds: 1, target: target),
    );
    _strike(target, ability, player, lasting: true, () {
      _impose(
        KroneMark.locked,
        place.card,
        player,
        target,
        1,
        from: _time,
      );
    });
  }

  /// Wer die Poststation hat, darf sich am Ende des Stichs etwas nehmen. Ob
  /// jemand gefragt wird.
  bool _offerMail() {
    const ability = KroneAbility.postStation;
    final asked = _collected ??= {};
    for (final p in [_trick.winner, ..._after(_trick.winner)]) {
      final place = _ready(p, ability).firstOrNull;
      // Sie wirkt erst ab dem Stich, nachdem sie gelegt wurde.
      if (place == null || place.start == _stamp) continue;
      if (!isPlaying(p) || !asked.add(p)) continue;
      final jacks = _seen.contains(KroneAbility.courier);
      final cards = [
        for (final c in _trick.table)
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
          limit: place.factor,
        ),
        (choices) {
          if (choices.isEmpty) return _endTrick();
          _use(place, prevented: _endTrick, () {
            final chosen = [for (final i in choices) cards[i]];
            _trick.table.removeWhere(chosen.contains);
            _take(p, ability, chosen);
            _endTrick();
          });
        },
      );
      return true;
    }
    return false;
  }

  // --- Beim Ausspielen -----------------------------------------------------

  /// Goldzepter und Intrigant: Eine Karte ist höher oder niedriger, beim
  /// verdoppelten Intriganten auch zwei. Für jede wird gewürfelt.
  void _alter(
    int player,
    Card card,
    KroneAbility ability,
    int factor,
    _Step used,
  ) {
    final raises = ability == KroneAbility.goldenScepter;
    // Zuerst die eigenen, danach was die anderen haben. Gleiche Zahlen stehen
    // dort nur einmal, sonst wüsste man, wie viele es sind.
    final cards = [
      if (_acting?.victim == null)
        for (final c in _hands[player])
          if (!_isBeyond(c)) c,
    ];
    final own = cards.length;
    for (final c in sortedCards(_rivals(player).expand(_exposed))) {
      if (!cards.skip(own).any((o) => kroneSameCard(o, c))) cards.add(c);
    }
    // Rein negative kann man nur erhöhen.
    if (!raises) cards.removeWhere(kronePurelyNegative);
    if (cards.isEmpty) return;
    _askForCards(player, ability, cards, factor, used, (chosen) {
      void alter(Card aim) {
        final target = _hands.indexWhere((h) => h.contains(aim));
        void change() {
          final roll = Die.d4.roll(_random);
          final amount = kroneOneAsFive(roll);
          _lifts.add(
            Lift(aim, card, player, _stamp, raises ? amount : -amount),
          );
          _events.add(
            KroneCast(player, ability, roll, target: target, card: aim),
          );
        }

        raises || target == player
            ? change()
            : _strike(target, ability, player, change);
      }

      _first([for (final c in chosen) () => alter(c)]);
    });
  }

  /// Fragt [player], welche von [cards] seine Fähigkeit [ability] treffen soll,
  /// höchstens [limit]. Nimmt er welche, ist sie mit [used] genutzt; mehr als
  /// eine geht nur verdoppelt.
  void _askForCards(
    int player,
    KroneAbility ability,
    List<Card> cards,
    int limit,
    _Step used,
    void Function(List<Card> chosen) act,
  ) =>
      _ask(
        KroneQuestion(
          _decider(player),
          KroneAsk.cards,
          ability,
          on: player,
          cards: cards,
          single: cards.toSet(),
          limit: limit,
        ),
        (choices) {
          if (choices.isEmpty) return;
          used();
          _drain(player, ability, when: choices.length > 1);
          act([for (final i in choices) cards[i]]);
        },
      );

  /// Die Köchin: Jeder Mitspieler bekommt eine Karte. Nach dem Wirtshaus darf
  /// es jede sein, muss aber nicht. Nur dann lässt sie sich verdoppeln.
  void _serve(int player, int factor, _Step used) {
    const ability = KroneAbility.cook;
    final free = _seen.contains(KroneAbility.tavern);
    // Dann ist sie nicht mehr negativ, und der Verräter hält sie auf.
    if (free && _isBetrayed(player)) return;
    used();
    void serve(int guest) {
      final gone = spent;
      final cards = [
        for (final c in _hands[player])
          if (!_isBeyond(c) &&
              (free || !(_rankOf(c) < Rank.jack)) &&
              (gone.contains(c) || !(_own(c)?.isNegative ?? false)))
            c,
      ];
      if (cards.isEmpty) return;
      void give(List<int> choices) =>
          _give([for (final i in choices) cards[i]], player, guest, ability);
      if (!free && cards.length == 1) return give(const [0]);
      _ask(
        KroneQuestion(
          _decider(player),
          free ? KroneAsk.cards : KroneAsk.gift,
          ability,
          on: player,
          cards: cards,
          single: free ? cards.toSet() : const {},
          limit: free ? factor : 1,
          to: guest,
          count: free ? 0 : 1,
          optional: free,
        ),
        (choices) {
          if (choices.isEmpty) return;
          _drain(player, ability, when: free && choices.length > 1);
          give(choices);
        },
      );
    }

    _first([
      for (final p in _rivals(player))
        () => _strike(p, ability, player, () => serve(p)),
    ]);
  }

  /// Der Baumeister reißt einen Ort ab, verdoppelt auch zwei, oder baut am Ende
  /// des Stichs den eigenen aus.
  void _build(KronePlayed played, Card card, int factor, _Step used) {
    const ability = KroneAbility.masterBuilder;
    final player = played.player;
    final builds = isPlaying(player) &&
        (_openPlacesOf(player).any((l) => l.builder == null) ||
            !hasPlace(player) &&
                _claims.any((c) => c.owner == player && c.ability.isPlace));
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
        if (places.length == 1) {
          used();
          return raze(places.single);
        }
        _ask(
          KroneQuestion(
            _decider(player),
            KroneAsk.cards,
            ability,
            on: player,
            cards: [for (final l in places) l.card],
            owners: [for (final l in places) l.player],
            single: {for (final l in places) l.card},
            limit: factor,
            optional: false,
          ),
          (choices) {
            used();
            _drain(player, ability, when: choices.length > 1);
            _first([for (final i in choices) () => raze(places[i])]);
          },
        );
      },
      optional: true,
    );
  }

  /// Der Baumeister [card] legt sich neben den aktiven Ort von [player].
  void _extend(int player, Card card) {
    final place =
        _openPlacesOf(player).where((l) => l.builder == null).lastOrNull;
    if (place == null || !_canStay(card)) return;
    _trick.table.remove(card);
    _useUp(card, KroneAbility.masterBuilder);
    place.builder = card;
    // Ab jetzt wirkt er in jeder Runde, also auch gleich in der nächsten.
    place.due = 0;
    _events.add(
      KroneFeat(player, KroneAbility.masterBuilder, other: place.ability),
    );
  }

  /// Der Basilisk: Die anderen sind zwei Runden gesperrt, und [player] nutzt
  /// bis dahin keine Fähigkeiten. Im laufenden Stich sticht ohnehin niemand
  /// mehr. Dagegen hilft nichts, also fragt es niemanden.
  void _petrify(int player, Card card, _Step used) {
    used();
    for (final p in _rivals(player)) {
      _impose(
        KroneMark.locked,
        card,
        player,
        p,
        2,
        from: _time + 2,
        petrifies: true,
      );
    }
    _impose(
      KroneMark.silenced,
      card,
      player,
      player,
      3,
      from: _time,
      petrifies: true,
    );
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
    if (_hoard case final hoard?) {
      hoard.due = _time + 1 + 2 * half(_tricksIn(_time, hoard.due));
    }
    if (_haunt case final haunt? when haunt.due < _never) {
      haunt.due = _time + 1 + 2 * half(_tricksIn(_time, haunt.due));
    }
    for (final loan in _loans) {
      loan.until = _time + 1 + 2 * half(_tricksIn(_time, loan.until));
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

  /// Diese Fähigkeiten kann er lernen: alle, die beim Ausspielen etwas
  /// bewirken, auch wenn sie dafür liegen bleiben, nur keine Orte und nicht den
  /// Wiedergänger. Was nur Buben stärkt, hülfe einem König nicht.
  static bool _isTeachable(KroneAbility ability) => switch (ability.use) {
        KroneUse.counts => const {
            KroneAbility.juggler,
            KroneAbility.giant,
            KroneAbility.giantPirate,
            KroneAbility.impostor,
            KroneAbility.gangBoss,
            KroneAbility.phantom,
          }.contains(ability),
        KroneUse.acts => !ability.isPlace &&
            !ability.isPurelyNegative &&
            !const {
              KroneAbility.revenant,
              KroneAbility.scholar,
              KroneAbility.basilisk,
              KroneAbility.archmage,
            }.contains(ability),
        _ => false,
      };

  /// [player] hat [card] mit [ability] gelegt. Liegt der Gelehrte vor ihm, darf
  /// er sie ihm beibringen: einmal, nachdem er sie genutzt hat, sonst statt sie
  /// zu nutzen, verdoppelt beides zweimal. [used] ist sie, wenn schon das Legen
  /// sie gebraucht hat. [use] lässt sie wirken.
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
        if (scholar.practised < scholar.factor && (used || use != null)) [0],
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
        limit: scholar!.factor,
        cause: ability,
      ),
      (choices) {
        if (choices.isEmpty) return use?.call();
        final both = options[choices.single].single == 0;
        if (both) scholar.practised++;
        _first([
          if (both && use != null) use,
          () => _teach(scholar, card, ability),
        ]);
      },
    );
  }

  void _teach(Laid scholar, Card card, KroneAbility ability) {
    // Was liegen bleibt, wirkt dort weiter.
    if (_own(card) != KroneAbility.doppelganger && !_isLaid(card)) {
      _spent.add(card);
    }
    if (!_laid.contains(scholar) || !isPlaying(scholar.player)) return;
    scholar.lessons.add(ability);
    _events.add(
      KroneFeat(scholar.player, KroneAbility.scholar, other: ability),
    );
    if (scholar.lessons.length < 2 * scholar.factor) return;
    _laid.remove(scholar);
    _spent.remove(scholar.card);
    _swaps.remove(scholar.card);
    _learned[scholar.card] = scholar.lessons;
    _take(scholar.player, KroneAbility.scholar, [scholar.card]);
  }
}
