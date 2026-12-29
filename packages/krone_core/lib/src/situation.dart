import 'dart:math';

import 'package:card_core/card_core.dart';

import 'abilities.dart';
import 'events.dart';
import 'moves.dart';
import 'rules.dart';

/// Was ein Spieler gerade legen darf.
class KroneSituation {
  KroneSituation({
    KronePlayed? toBeat,
    this.bare,
    this.spent = const {},
    this.bans = const [],
    this.copyable = const [],
    this.lastUsed = const [],
    this.risen = const {},
    this.shift = 0,
    this.dragonOnly = false,
    this.barred = false,
    this.silenced = false,
    this.betrayed = false,
    this.mustBeat = false,
    this.swapped = const {},
    this.lifts = const {},
    this.mirrors = const {},
    this.belts = const {},
    this.sealed = const {},
    this.muted = const {},
    this.more = 0,
    this.fewer = 0,
    this.only,
    this.tilt = 0,
    this.aid = 0,
    this.extra = 0,
    this.wall = 0,
    this.stored = const {},
    this.learned = const {},
    this.jumpsIn = false,
    this.sag = 0,
    this.treasure,
    this.treasureShift = 0,
    this.treasureMore = 0,
    this.ladder = 0,
    this.stubborn,
    this.crowds = const {},
    this.sense,
    this.freed,
  }) : toBeat = bare == null || toBeat == null
            ? toBeat
            : KronePlayed(
                toBeat.player,
                toBeat.cards,
                rank: bare,
                size: toBeat.size,
                copied: toBeat.copied,
                mimicked: toBeat.mimicked,
                // Die Wächterin schützt auch gegen den Seebären.
                unbeatable: toBeat.unbeatable,
              );

  /// Der Stand aus [toJson]. Was auf dem Tisch liegt und lag, steht schon in
  /// den [events] der Runde.
  factory KroneSituation.fromJson(
    Map<String, Object?> json,
    List<KroneEvent> events,
  ) {
    List<Card> cards(String key) =>
        [for (final id in json[key]! as List) kroneDeck[id as int]];
    Map<Card, int> numbers(String key) => {
          for (final e in json[key] as List? ?? const [])
            kroneDeck[(e as List)[0] as int]: e[1] as int,
        };
    return KroneSituation(
      toBeat: kroneToBeat(events),
      bare: switch (json['bare']) {
        null => null,
        final index => Rank.values[index as int],
      },
      spent: cards('spent').toSet(),
      bans: cards('bans'),
      copyable: kroneCopyable(events),
      lastUsed: cards('lastUsed'),
      risen: cards('risen').toSet(),
      shift: json['shift']! as int,
      dragonOnly: json['dragonOnly']! as bool,
      barred: json['barred'] as bool? ?? false,
      silenced: json['silenced']! as bool,
      betrayed: json['betrayed']! as bool,
      mustBeat: json['mustBeat']! as bool,
      swapped: numbers('swapped').map(
        (card, index) => MapEntry(card, KroneAbility.values[index]),
      ),
      lifts: numbers('lifts'),
      mirrors: numbers('mirrors'),
      belts: numbers('belts'),
      sealed: {
        for (final i in json['sealed'] as List? ?? const [])
          Rank.values[i as int],
      },
      muted: {
        for (final i in json['muted'] as List? ?? const [])
          Suit.values[i as int],
      },
      more: json['more'] as int? ?? 0,
      fewer: json['fewer'] as int? ?? 0,
      only: switch (json['only']) {
        null => null,
        final id => kroneDeck[id as int],
      },
      tilt: json['tilt'] as int? ?? 0,
      aid: json['aid'] as int? ?? 0,
      extra: json['extra'] as int? ?? 0,
      wall: json['wall'] as int? ?? 0,
      stored: {
        for (final id in json['stored'] as List? ?? const [])
          kroneDeck[id as int],
      },
      learned: {
        for (final l in json['learned'] as List? ?? const [])
          kroneDeck[(l as List)[0] as int]: [
            for (final i in l.skip(1)) KroneAbility.values[i as int],
          ],
      },
      jumpsIn: json['jumpsIn'] as bool? ?? false,
      sag: json['sag'] as int? ?? 0,
      treasure: switch (json['treasure']) {
        null => null,
        final id => kroneDeck[id as int],
      },
      treasureShift: json['treasureShift'] as int? ?? 0,
      treasureMore: json['treasureMore'] as int? ?? 0,
      ladder: json['ladder'] as int? ?? 0,
      stubborn: json['stubborn'] as int?,
      crowds: numbers('crowds'),
      sense: switch (json['sense']) {
        null => null,
        final id => kroneDeck[id as int],
      },
      freed: switch (json['freed']) {
        null => null,
        final freed =>
          KroneSituation.fromJson(freed as Map<String, Object?>, events),
      },
    );
  }

  /// Die zu stechenden Karten; `null`, wenn neu angespielt wird.
  final KronePlayed? toBeat;

  /// Dank des Seebären gilt für [toBeat] nur diese Höhe.
  final Rank? bare;

  /// Karten, deren Fähigkeit verbraucht ist.
  final Set<Card> spent;

  /// Karten, die der Spieler nicht legen darf, siehe [kroneSameCard] und
  /// [kroneStuck].
  final List<Card> bans;

  /// Was der Gestaltwandler sein kann, siehe [kroneCopyable].
  final List<Card> copyable;

  /// Karten, deren Fähigkeit der Doppelgänger hat.
  final List<Card> lastUsed;

  /// Karten, die inzwischen Joker sind.
  final Set<Card> risen;

  /// Um so viel sind alle Karten höher, unter 0 niedriger.
  final int shift;

  /// Der Spieler ist gesperrt oder übersprungen: Nur der Drache kann helfen.
  final bool dragonOnly;

  /// Die Sperre kommt von einer Karte aus einem früheren Stich: Auch der
  /// Drache hilft nicht.
  final bool barred;

  /// Der Spieler kann keine Fähigkeiten nutzen, rein negative wirken trotzdem.
  final bool silenced;

  /// Der Spieler hat den Verräter und kann nur negative Fähigkeiten nutzen.
  final bool betrayed;

  /// Wer stechen kann, darf nicht passen.
  final bool mustBeat;

  /// Karten, die mit dem Hütchenspieler die Fähigkeit getauscht haben.
  final Map<Card, KroneAbility> swapped;

  /// Karten, die Goldzepter oder Intrigant verändert haben, und um wie viel.
  final Map<Card, int> lifts;

  /// Zauberspiegel und Kraftgürtel vor dem Spieler und wie oft sie noch helfen.
  final Map<Card, int> mirrors;
  final Map<Card, int> belts;

  /// Diese Höhen darf der Spieler nicht legen.
  final Set<Rank> sealed;

  /// Karten dieser Farben zählen nicht und haben keine Fähigkeit.
  final Set<Suit> muted;

  /// Um bis zu [more] mehr und um [fewer] weniger Karten zählt, was er legt.
  final int more;
  final int fewer;

  /// Der Spieler darf nur diese Karte und Karten mit ihr legen.
  final Card? only;

  /// Turnierplatz: 1, wenn auch gleich hohe Karten stechen, ausgebaut 2, dann
  /// auch um eins niedrigere.
  final int tilt;

  /// Feenhain und Kaserne: Um so viele Karten weniger oder mehr als nötig darf
  /// er stechen.
  final int aid;
  final int extra;

  /// Stadtmauer dessen, der zu stechen ist: Um so viel muss man höher sein.
  final int wall;

  /// Karten des Spielers, die sicher in der Schatzkammer liegen.
  final Set<Card> stored;

  /// Der Gelehrte, sobald er wieder auf der Hand ist, und was er dann kann.
  final Map<Card, List<KroneAbility>> learned;

  /// Jemand anderes ist am Zug: Der Spieler darf nur dazwischen, und zwar mit
  /// der Jägerin.
  final bool jumpsIn;

  /// Bleizwerg: Um so viel sind alle Karten außer Jokern noch niedriger.
  final int sag;

  /// Der Piratenschatz, wenn er etwas bringt: So viel von [shift] und [more]
  /// kommt von ihm und fehlt, wenn man ihn selbst legt.
  final Card? treasure;
  final int treasureShift;
  final int treasureMore;

  /// Leiterschacht: So viele Karten, die um eins höher oder niedriger sind,
  /// darf man dazulegen.
  final int ladder;

  /// Der Dickschädel geht nur mit so vielen Karten auf einmal, nämlich den
  /// letzten; `null`, wenn er noch frei ist.
  final int? stubborn;

  /// Karten, hinter denen der Geheimbund steht, und als wie viele mehr zählt,
  /// was man mit ihnen legt.
  final Map<Card, int> crowds;

  /// Der Siebte Sinn, wenn er in diesem Zug helfen kann.
  final Card? sense;

  /// Was gilt, wenn der Drache mitgelegt wird: Was die anderen in diesem Stich
  /// bewirkt haben, zählt dann nicht. `null`, wenn das nichts ändert.
  KroneSituation? freed;

  /// Was für [play] gilt.
  KroneSituation under(KronePlay play) => switch (freed) {
        final freed? when _shatters(play) => freed,
        _ => this,
      };

  /// Ob mit [play] der Drache wirkt. Ohne Fähigkeit hilft er nicht.
  bool _shatters(KronePlay play) =>
      !play.cards.any(kroneUntouchable) &&
      play.cards.any(
        (c) =>
            mayShatter(c) &&
            (abilityOf(c) != KroneAbility.doppelganger ||
                play.mimicked != null &&
                    kroneAbilityOf(play.mimicked!) == KroneAbility.dragon),
      );

  /// Ob [card] der Drache ist oder sein kann. Auch ein Verbot, das ihn selbst
  /// trifft, beendet er, wenn es aus diesem Stich ist.
  bool mayShatter(Card card) =>
      abilitiesOf(card).contains(KroneAbility.dragon) ||
      abilityOf(card) == KroneAbility.doppelganger &&
          _mimicable.any((c) => kroneAbilityOf(c) == KroneAbility.dragon);

  Map<String, Object?> toJson() {
    List<int> ids(Iterable<Card> cards) => [for (final c in cards) c.id];
    List<List<int>> numbers(Map<Card, int> cards) => [
          for (final MapEntry(key: c, value: n) in cards.entries) [c.id, n],
        ];
    return {
      'spent': ids(spent),
      'bans': ids(bans),
      'lastUsed': ids(lastUsed),
      'risen': ids(risen),
      'shift': shift,
      'dragonOnly': dragonOnly,
      if (barred) 'barred': true,
      'silenced': silenced,
      'betrayed': betrayed,
      'mustBeat': mustBeat,
      if (swapped.isNotEmpty)
        'swapped': numbers(swapped.map((c, a) => MapEntry(c, a.index))),
      if (lifts.isNotEmpty) 'lifts': numbers(lifts),
      if (mirrors.isNotEmpty) 'mirrors': numbers(mirrors),
      if (belts.isNotEmpty) 'belts': numbers(belts),
      if (sealed.isNotEmpty) 'sealed': [for (final r in sealed) r.index],
      if (muted.isNotEmpty) 'muted': [for (final s in muted) s.index],
      if (more > 0) 'more': more,
      if (fewer > 0) 'fewer': fewer,
      if (only != null) 'only': only!.id,
      if (tilt > 0) 'tilt': tilt,
      if (aid > 0) 'aid': aid,
      if (extra > 0) 'extra': extra,
      if (wall > 0) 'wall': wall,
      if (stored.isNotEmpty) 'stored': ids(stored),
      if (learned.isNotEmpty)
        'learned': [
          for (final MapEntry(key: c, value: all) in learned.entries)
            [c.id, for (final a in all) a.index],
        ],
      if (jumpsIn) 'jumpsIn': true,
      if (bare != null) 'bare': bare!.index,
      if (sag > 0) 'sag': sag,
      if (treasure != null) 'treasure': treasure!.id,
      if (treasureShift > 0) 'treasureShift': treasureShift,
      if (treasureMore > 0) 'treasureMore': treasureMore,
      if (ladder > 0) 'ladder': ladder,
      if (stubborn != null) 'stubborn': stubborn,
      if (crowds.isNotEmpty) 'crowds': numbers(crowds),
      if (sense != null) 'sense': sense!.id,
      if (freed != null) 'freed': freed!.toJson(),
    };
  }

  /// Die Fähigkeit, die [card] in dieser Runde bekommen oder von Haus aus hat,
  /// auch wenn sie verbraucht ist. Beim Gelehrten, der schon zwei kann, die
  /// erste davon.
  KroneAbility? ownAbilityOf(Card card) =>
      learned[card]?.first ?? swapped[card] ?? kroneAbilityOf(card);

  /// Die Fähigkeit, die [card] jetzt noch hat.
  KroneAbility? abilityOf(Card card) => _abilities.containsKey(card)
      ? _abilities[card]
      : _abilities[card] = _abilityOf(card);

  final Map<Card, KroneAbility?> _abilities = {};

  KroneAbility? _abilityOf(Card card) {
    final ability = ownAbilityOf(card);
    if (ability == null || spent.contains(card)) return null;
    if (ability.isPurelyNegative ||
        kroneUntouchable(card) ||
        ability == KroneAbility.rebel) {
      return ability;
    }
    final stopped =
        silenced || isMuted(card) || betrayed && !ability.isNegative;
    return stopped ? null : ability;
  }

  /// Alles, was [card] jetzt noch kann.
  List<KroneAbility> abilitiesOf(Card card) => switch (abilityOf(card)) {
        null => const [],
        final one => learned[card] ?? [one],
      };

  /// Keine Fähigkeit kann [card] gerade etwas anhaben.
  bool isSafe(Card card) =>
      stored.contains(card) ||
      kroneUntouchable(card) ||
      ownAbilityOf(card) == KroneAbility.rebel;

  /// [card] zählt beim Legen nicht mit.
  bool isMuted(Card card) =>
      muted.contains(card.suit) && !kronePurelyNegative(card) && !isSafe(card);

  /// Die Höhe, die [card] in dieser Runde von sich aus hat.
  Rank rankOf(Card card) => risen.contains(card) ? Rank.joker : card.rank;

  bool isBanned(Card card) =>
      !isSafe(card) &&
      (sealed.contains(rankOf(card)) && !kronePurelyNegative(card) ||
          bans.any((b) => kroneSameCard(b, card)));

  /// Die Höhe, auf die Goldzepter oder Intrigant [card] gebracht haben.
  Rank _liftedRankOf(Card card) => _shifted(rankOf(card), lifts[card] ?? 0);

  /// [card] schadet nur dem, der sie hat oder legt.
  bool isBurden(Card card) => abilityOf(card)?.isPurelyNegative ?? false;

  /// Karten, die sich zu anderen Höhen legen lassen.
  bool isFlexible(Card card) => switch (abilityOf(card)) {
        KroneAbility.juggler => true,
        KroneAbility.shifter => copyable.isNotEmpty,
        KroneAbility.doppelganger => _mimicable.any(
            (c) => const {KroneAbility.juggler, KroneAbility.necromancer}
                .contains(kroneAbilityOf(c)),
          ),
        KroneAbility.necromancer => true,
        _ => risen.contains(card) ||
            lifts.containsKey(card) ||
            abilitiesOf(card).contains(KroneAbility.juggler),
      };

  /// Was der Doppelgänger beim Ausspielen übernehmen kann.
  late final List<Card> _mimicable = [
    for (final c in lastUsed)
      if (_canMimic(kroneAbilityOf(c)!)) c,
  ];

  static bool _canMimic(KroneAbility ability) => switch (ability.use) {
        // Den Gelehrten und den Basilisken gibt es nur einmal.
        KroneUse.acts =>
          ability != KroneAbility.scholar && ability != KroneAbility.basilisk,
        KroneUse.counts => const {
            KroneAbility.juggler,
            KroneAbility.giant,
            KroneAbility.giantPirate,
            KroneAbility.necromancer,
            KroneAbility.impostor,
            KroneAbility.phantom,
          }.contains(ability),
        _ => false,
      };

  /// [card] lässt sich nur allein legen.
  bool isLoner(Card card) => ownAbilityOf(card) == KroneAbility.shipRat;

  bool _isStubborn(Card card) => abilityOf(card) == KroneAbility.stubborn;

  /// [card] lässt sich mit dem Leiterschacht zu Karten der Höhe [rank] legen.
  bool climbs(Card card, Rank rank) =>
      ladder > 0 && (rankOf(card).index - rank.index).abs() == 1;

  /// Alles, was genau die Karten [cards] jetzt bedeuten dürfen. Leer, wenn sie
  /// nicht gelegt werden dürfen.
  List<KronePlay> readings(List<Card> cards) => switch (freed) {
        null => _readings(cards),
        final freed => _merge(_readings(cards), freed._readings(cards)),
      };

  /// Mit dem Drachen gilt, was in [freed] geht, sonst [plays].
  List<KronePlay> _merge(List<KronePlay> plays, List<KronePlay> freed) => [
        for (final play in plays)
          if (!_shatters(play)) play,
        for (final play in freed)
          if (_shatters(play)) play,
      ];

  List<KronePlay> _readings(List<Card> cards) {
    if (cards.isEmpty ||
        cards.toSet().length != cards.length ||
        cards.any(isBanned) ||
        only != null && !cards.contains(only) ||
        cards.length > 1 && cards.any(isLoner) ||
        cards.length < (stubborn ?? 0) && cards.any(_isStubborn)) {
      return const [];
    }
    if (_isPlain && cards.every(_countsAsIs)) return _readPlain(cards);
    Card? withAbility(KroneAbility ability) =>
        cards.where((c) => abilityOf(c) == ability).firstOrNull;
    final shifter = withAbility(KroneAbility.shifter);
    final mimic = withAbility(KroneAbility.doppelganger);
    final result = <Object, KronePlay>{};
    // Neben Karten einer festen Höhe muss der Gestaltwandler zu ihr passen.
    final fixed = shifter == null || ladder > 0
        ? null
        : cards
            .where((c) => c != shifter && !isFlexible(c) && c != mimic)
            .firstOrNull;
    bool fits(Card copied) =>
        fixed == null ||
        fixed.isJoker ||
        copied.rank == fixed.rank ||
        const {KroneAbility.juggler, KroneAbility.necromancer}
            .contains(ownAbilityOf(copied));
    for (final copied in [
      null,
      if (shifter != null) ...copyable.where(fits),
    ]) {
      for (final mimicked
          in mimic == null || _mimicable.isEmpty ? [null] : _mimicable) {
        _read(cards, shifter, copied, mimic, mimicked, result);
      }
    }
    return [
      for (final play in result.values)
        if (!jumpsIn || _hunts(play)) play,
    ];
  }

  /// Nichts am Tisch lässt Karten anders zählen als sonst, außer dass alle
  /// höher oder niedriger sind.
  late final bool _isPlain = !jumpsIn &&
      ladder == 0 &&
      more == 0 &&
      mirrors.isEmpty &&
      belts.isEmpty &&
      muted.isEmpty &&
      sense == null;

  /// [card] zählt als genau eine Karte ihrer Höhe.
  bool _countsAsIs(Card card) =>
      !_shaping.contains(abilityOf(card)) && _isUnchanged(card);

  /// An [card] selbst hat nichts etwas verändert.
  bool _isUnchanged(Card card) =>
      !lifts.containsKey(card) &&
      !risen.contains(card) &&
      !learned.containsKey(card) &&
      !crowds.containsKey(card) &&
      !kroneUntouchable(card) &&
      card != treasure;

  /// Fähigkeiten, die verändern, als was Karten zählen.
  static const _shaping = {
    KroneAbility.goblin,
    KroneAbility.juggler,
    KroneAbility.giant,
    KroneAbility.shifter,
    KroneAbility.dragon,
    KroneAbility.sailor,
    KroneAbility.skeleton,
    KroneAbility.doppelganger,
    KroneAbility.necromancer,
    KroneAbility.willOWisp,
    KroneAbility.rogue,
    KroneAbility.gangBoss,
    KroneAbility.impostor,
    KroneAbility.masked,
    KroneAbility.bannerman,
    KroneAbility.giantPirate,
    KroneAbility.phantom,
    KroneAbility.basilisk,
  };

  /// Ob Karten der Höhe [from], die zählen, wie sie sind, hoch genug sind.
  bool _reaches(Rank from) {
    final rank = _shifted(from, shift - (from == Rank.joker ? 0 : sag));
    return _isHigher(rank, false) || _isLevel(rank, tilt);
  }

  /// Dasselbe wie [_read] für den häufigsten Fall.
  List<KronePlay> _readPlain(List<Card> cards) {
    final from = cards.first.rank;
    if (barred || dragonOnly || cards.any((c) => c.rank != from)) {
      return const [];
    }
    if (!_reaches(from)) return const [];
    final rank = _shifted(from, shift - (from == Rank.joker ? 0 : sag));
    var size = max(1, cards.length - fewer);
    if (toBeat case final beat?) {
      if (size < beat.size - aid || size > beat.size + extra) return const [];
      size = max(size, beat.size);
    }
    return [KronePlay(cards, rank: rank, size: size)];
  }

  /// Ob mit [play] die Jägerin wirkt.
  bool _hunts(KronePlay play) {
    if (play.cards.any(kroneUntouchable)) return false;
    bool borrowed(Card? from) =>
        from != null && ownAbilityOf(from) == KroneAbility.huntress;
    return play.cards.any(
      (c) => switch (abilityOf(c)) {
        KroneAbility.shifter => borrowed(play.copied),
        KroneAbility.doppelganger => play.mimicked != null &&
            kroneAbilityOf(play.mimicked!) == KroneAbility.huntress,
        _ => abilitiesOf(c).contains(KroneAbility.huntress),
      },
    );
  }

  void _read(
    List<Card> cards,
    Card? shifter,
    Card? copied,
    Card? mimic,
    Card? mimicked,
    Map<Object, KronePlay> result,
  ) {
    final borrowed = switch (copied == null ? null : ownAbilityOf(copied)) {
      // Vom Doppelgänger bleibt nur die Gestalt.
      KroneAbility.doppelganger => null,
      final ability => ability,
    };
    // Neben dem Basilisken wirkt keine andere Fähigkeit.
    final petrified = cards.any(kroneUntouchable);
    bool has(Card c, KroneAbility ability) {
      if (petrified && !kroneUntouchable(c)) return false;
      if (c == shifter) return borrowed == ability;
      if (c == mimic) {
        return mimicked != null && kroneAbilityOf(mimicked) == ability;
      }
      final own = abilityOf(c);
      return own == ability ||
          own != null && (learned[c]?.contains(ability) ?? false);
    }

    Iterable<Card> having(KroneAbility ability) =>
        cards.where((c) => has(c, ability));
    bool isWild(Card c) => has(c, KroneAbility.juggler);
    final hasDragon = having(KroneAbility.dragon).isNotEmpty;
    // Gesperrt darf man höchstens mit dem Drachen legen.
    if (barred || dragonOnly && !hasDragon) return;
    final beatsAll = hasDragon || having(KroneAbility.willOWisp).isNotEmpty;

    // Ohne eine Karte, die zählt, geht es nicht.
    final n = cards.where((c) => !isMuted(c)).length;
    if (n == 0) return;

    bool isOf(Card c, Rank rank) =>
        c == shifter && copied != null && copied.rank == rank ||
        // Mit geborgter Fähigkeit darf er Joker bleiben.
        (rankOf(c) == rank || _liftedRankOf(c) == rank) &&
            (c != shifter || copied == null || borrowed != null) ||
        // Die Vampirin passt weiter zu den Damen.
        c.rank == rank && risen.contains(c);

    final ranks = {
      for (final c in cards) ...[rankOf(c), c.rank, _liftedRankOf(c)],
      if (copied != null) copied.rank,
    };
    final effects = (
      borrowed?.use == KroneUse.acts ? borrowed : null,
      mimicked == null ? null : kroneAbilityOf(mimicked),
    );
    // Zauberspiegel und Kraftgürtel, jeder so oft, wie er noch hilft.
    List<Card> all(Map<Card, int> items) => [
          for (final MapEntry(key: c, value: n) in items.entries)
            for (var i = 0; i < n; i++) c,
        ];
    final mirrors = all(this.mirrors);
    final belts = all(this.belts);
    // Wer den Piratenschatz selbst legt, hat nichts mehr von ihm.
    final spends = cards.contains(treasure);
    final shift = this.shift - (spends ? treasureShift : 0);
    // Von mehrerem, was die Anzahl erhöht, gilt nur das Stärkste.
    final more = [
      this.more - (spends ? treasureMore : 0),
      for (final c in cards)
        if (!isMuted(c)) crowds[c] ?? 0,
    ].reduce(max);

    /// Die Karten zählen als [from], um [up] erhöht, und als [least] bis [most]
    /// Karten. Mit [equals] stechen sie auch gleich hohe, mit [fixed] ändert
    /// nichts mehr die Anzahl.
    void add(
      Rank from,
      int up,
      int least,
      int most,
      Iterable<Card> Function(int size, {required bool ties}) used, {
      bool equals = false,
      bool fixed = false,
    }) {
      for (final (sixth, belt) in [
        for (final sixth in [false, if (sense != null) true])
          for (var belt = 0; belt <= belts.length; belt++) (sixth, belt),
      ]) {
        // Den Basilisken erniedrigt nichts, Joker nicht der Bleizwerg.
        final heavy = from != Rank.joker && !cards.any(risen.contains);
        final change =
            petrified ? max<int>(0, shift) : shift - (heavy ? sag : 0);
        var rank = _shifted(from, up + change + belt);
        if (sixth) {
          // Der Siebte Sinn bringt sie höchstens so hoch wie eine 2.
          if (!(rank < Rank.two)) continue;
          rank = Rank.values[min(rank.index + 7, Rank.two.index)];
        }
        final higher = _isHigher(rank, beatsAll) || _isLevel(rank, tilt);
        final ties = !higher && equals && _isLevel(rank, 1, jokers: true);
        if (!higher && !ties) continue;
        for (var mirror = 0; mirror <= (fixed ? 0 : mirrors.length); mirror++) {
          for (var size = least; size <= most + (fixed ? 0 : more); size++) {
            var total = fixed ? size : max(1, size - fewer + mirror);
            if (toBeat case final beat?) {
              if (total < beat.size - aid || total > beat.size + extra) {
                continue;
              }
              // Für die anderen gilt weiter die alte Anzahl.
              total = max(total, beat.size);
            }
            final key = (rank, total, effects);
            final items = [...mirrors.take(mirror), ...belts.take(belt)];
            final known = result[key];
            // Der Siebte Sinn ist mehr wert als alles andere.
            final cost = items.length + (sixth ? 9 : 0);
            if (known != null &&
                known.items.length + (known.sense == null ? 0 : 9) <= cost) {
              continue;
            }
            result[key] = KronePlay(
              cards,
              rank: rank,
              size: total,
              copied: copied,
              mimicked: mimicked,
              used: used((size - more).clamp(least, most), ties: ties).toSet(),
              items: items,
              belts: belt,
              sense: sixth ? sense : null,
            );
          }
        }
      }
    }

    for (final rank in ranks) {
      if (!cards.any((c) => isOf(c, rank)) ||
          cards
              .where((c) => !isOf(c, rank) && !isWild(c))
              .any((c) => !climbs(c, rank)) ||
          cards.where((c) => !isOf(c, rank) && !isWild(c)).length > ladder) {
        continue;
      }
      final guests = cards.where((c) => isWild(c) && !isOf(c, rank));
      // Mit Karten ihrer alten Höhe verändert sie auch die anderen: Es zählen
      // die stärkste Erhöhung und die stärkste Erniedrigung.
      final changes = [
        0,
        for (final c in cards)
          if (isOf(c, rank) && _liftedRankOf(c) != rank) lifts[c] ?? 0,
      ];
      final lift = changes.reduce(max) + changes.reduce(min);
      if (rank == Rank.jack) {
        final goblins = having(KroneAbility.goblin).toList();
        final wolves = having(KroneAbility.sailor);
        final imps = having(KroneAbility.skeleton).toList();
        final rogues = having(KroneAbility.rogue).toList();
        final masked = having(KroneAbility.masked).toList();
        // Je zwei Buben in der Farbe eines Fahnenträgers zählen für ihn, einmal
        // für die Höhe und einmal für die Anzahl.
        final banners = <Card, int>{
          for (final b in having(KroneAbility.bannerman))
            b: cards.where((c) => isOf(c, rank) && c.suit == b.suit).length ~/
                2,
        }..removeWhere((_, pairs) => pairs == 0);
        final bannered = banners.values.fold(0, (sum, pairs) => sum + pairs);
        for (final impDoubles in [0, if (imps.isNotEmpty) 1]) {
          for (final rogueDoubles in [0, if (rogues.isNotEmpty) 1]) {
            for (final maskDoubles in [0, if (masked.isNotEmpty) 1]) {
              final twice = [
                ...imps.take(impDoubles),
                ...rogues.take(rogueDoubles),
                ...masked.take(maskDoubles),
              ];
              final rest = [
                ...imps.skip(impDoubles),
                ...rogues.skip(rogueDoubles),
                ...masked.skip(maskDoubles),
              ];
              final pairs = rest.length ~/ 2;
              final size = n + twice.length;
              add(
                rank,
                lift + wolves.length + pairs + bannered,
                size,
                size + goblins.length + bannered,
                (total, {required ties}) => [
                  ...guests,
                  ...wolves,
                  ...twice,
                  ...rest.take(2 * pairs),
                  ...banners.keys,
                  ...goblins.take(max(0, total - size - bannered)),
                ],
              );
            }
          }
        }
        continue;
      }
      // Eine Vampirin macht die Damen neben ihr zu Jokern.
      final boss = having(KroneAbility.gangBoss);
      // Der Gelehrte zählt mit dem, was er von ihr gelernt hat, die Könige.
      final leads =
          boss.any((c) => rank == Rank.queen || learned.containsKey(c));
      final led = leads ? cards.length ~/ 2 : 0;
      final up = rank == Rank.queen && cards.any(risen.contains)
          ? Rank.joker.index - rank.index
          : lift + led;
      final giant = cards.length == 1 &&
          (has(cards.single, KroneAbility.giant) ||
              has(cards.single, KroneAbility.giantPirate));
      final beat = toBeat?.size ?? 1;
      if (giant && beat > 1) {
        add(rank, up, beat, beat, fixed: true, (_, {required ties}) => cards);
        continue;
      }
      final frauds = having(KroneAbility.impostor);
      final ghosts = having(KroneAbility.phantom);
      final ghostly = 2 * ghosts.length;
      add(
        rank,
        up,
        n,
        n + 3 * frauds.length + ghostly,
        equals: frauds.isNotEmpty,
        (size, {required ties}) => [
          ...guests,
          if (led > 0) ...boss,
          if (size > n || ties) ...frauds,
          if (size > n) ...ghosts,
        ],
      );
    }
    final knights = having(KroneAbility.necromancer);
    if (knights.isEmpty) return;
    for (final others in const [Rank.king, Rank.two]) {
      if (cards.every(
        (c) => knights.contains(c) || isOf(c, others) || isWild(c),
      )) {
        add(
          Rank.two,
          0,
          n,
          n,
          (_, {required ties}) => [
            ...knights,
            ...cards.where((c) => isWild(c) && !isOf(c, others)),
          ],
        );
      }
    }
  }

  static Rank _shifted(Rank rank, int by) =>
      Rank.values[(rank.index + by).clamp(0, Rank.joker.index)];

  /// Ob Karten der Höhe [rank] den Stich gewinnen können.
  bool _isHigher(Rank rank, bool beatsAll) {
    final beat = toBeat;
    if (beat == null) return true;
    if (beat.unbeatable) return false;
    // Joker kommen über jede Stadtmauer.
    return beatsAll ||
        rank > beat.rank &&
            (rank == Rank.joker || rank.index - beat.rank.index >= wall);
  }

  /// Ob [rank] höchstens [below] - 1 unter dem liegt, was zu stechen ist.
  bool _isLevel(Rank rank, int below, {bool jokers = false}) {
    final beat = toBeat;
    if (beat == null || beat.unbeatable || wall > 0) return false;
    if (beat.rank == Rank.joker && !jokers) return false;
    final gap = beat.rank.index - rank.index;
    return gap >= 0 && gap < below;
  }

  /// Der erlaubte Zug, der dasselbe bedeutet wie [play]; sonst `null`.
  KronePlay? find(KronePlay play) =>
      readings(play.cards).where(play.means).firstOrNull;

  bool allows(KronePlay play) => find(play) != null;

  /// Eine Auswahl erlaubter Züge aus [hand]. Jede Karte, die sich überhaupt
  /// legen lässt, kommt in mindestens einem vor.
  List<KronePlay> plays(List<Card> hand) => switch (freed) {
        null => _plays(hand, first: false),
        final freed => _merge(
            _plays(hand, first: false),
            freed._plays(hand, first: false),
          ),
      };

  /// Ob [plays] etwas findet.
  bool canPlay(List<Card> hand) => freed == null
      ? _plays(hand, first: true).isNotEmpty
      : plays(hand).isNotEmpty;

  /// Mit [first] ist nach dem ersten erlaubten Zug Schluss.
  List<KronePlay> _plays(List<Card> hand, {required bool first}) {
    // Manche gehen nur allein oder ganz zum Schluss.
    bool isSpecial(Card c) => isLoner(c) || stubborn != null && _isStubborn(c);
    final free = [
      for (final c in hand)
        if (!isBanned(c) && !isSpecial(c)) c,
    ]..sort(_byRank);
    final result = <KronePlay>[];
    final tried = <(int, int), bool>{};
    bool done() => first && result.isNotEmpty;
    bool add(Iterable<Card> cards) {
      final some = cards.toSet();
      return tried[_key(some)] ??= () {
        if (_isTooFew(some)) return false;
        final all = _readings(some.toList()..sort(_byRank));
        result.addAll(all);
        return all.isNotEmpty;
      }();
    }

    for (final c in hand) {
      if (isSpecial(c)) add([c]);
    }
    if (stubborn == hand.length) add(hand);

    // Karten, die nicht zählen, kommen noch dazu.
    final most = toBeat == null
        ? null
        : toBeat!.size + extra + fewer + free.where(isMuted).length;
    final wild = free.where(isFlexible).toList();
    for (final rank in Rank.values) {
      if (done()) break;
      final own = [
        for (final c in free)
          if (rankOf(c) == rank) c,
      ]..sort((a, b) => _worth(a).compareTo(_worth(b)));
      if (own.isEmpty && wild.isEmpty) continue;
      if (_isPlain &&
          !_reaches(rank) &&
          own.every(_countsAsIs) &&
          wild.every(
            (c) => abilityOf(c) == KroneAbility.juggler && _isUnchanged(c),
          )) {
        // Auch mit einer Gauklerin bleibt die Höhe zu niedrig.
        continue;
      }
      if (rank == Rank.jack) {
        _addJacks(own, wild, add);
        _addBanners(own, add);
      }
      _addSteps(rank, own, free, most, add);
      final guests = wild.where((c) => rankOf(c) != rank).toList();
      final least = _leastOf([...own, ...guests]);
      // Karten, mit denen auch andere legbar werden.
      final leaders = [
        null,
        for (final c in own)
          if (_opens(c)) c,
      ];
      for (final must in [null, ...own, ...guests]) {
        for (final leader in leaders) {
          if (done()) break;
          final base = {
            if (must != null) must,
            if (leader != null) leader,
            ...own
          };
          for (var n = least; n <= (most ?? base.length); n++) {
            if (n <= base.length && add(base.take(n))) continue;
            // Es fehlen Karten: mit Gauklerin und Gestaltwandler auffüllen.
            for (final some in [
              for (final w in guests) [w],
              guests,
            ]) {
              if (n > 1) {
                add({
                  if (must != null) must,
                  ...some,
                  if (leader != null) leader,
                  ...own,
                }.take(n));
              }
              add({...base.take(n - 1), ...some}.take(n));
            }
          }
        }
      }
    }
    return result;
  }

  /// Zu den Karten [own] der Höhe [rank] jede, die über den Leiterschacht
  /// dazukommen kann, ausgebaut auch zwei.
  void _addSteps(
    Rank rank,
    List<Card> own,
    List<Card> free,
    int? most,
    bool Function(Iterable<Card>) add,
  ) {
    if (ladder == 0 || own.isEmpty) return;
    final near = [
      for (final c in free)
        if (climbs(c, rank)) c,
    ];
    final steps = [
      for (final (i, c) in near.indexed) ...[
        [c],
        if (ladder > 1)
          for (final other in near.skip(i + 1)) [c, other],
      ],
    ];
    for (final some in steps) {
      for (var n = 1; n <= own.length; n++) {
        if (most != null && n + some.length > most) break;
        add([...some, ...own.take(n)]);
      }
    }
  }

  /// Buben mit Fähigkeiten in allen Mischungen, die etwas bringen.
  void _addJacks(
    List<Card> own,
    List<Card> wild,
    bool Function(Iterable<Card>) add,
  ) {
    List<Card> of(KroneAbility ability) =>
        own.where((c) => abilityOf(c) == ability).toList();
    final goblins = of(KroneAbility.goblin);
    final wolves = of(KroneAbility.sailor);
    // Beide wirken nur zu zweit, auch gemischt.
    final imps = [
      ...of(KroneAbility.skeleton),
      ...of(KroneAbility.rogue),
      ...of(KroneAbility.masked),
    ];
    if (goblins.length + wolves.length + imps.length == 0) return;
    final plain = [
      for (final c in own)
        if (![goblins, wolves, imps].any((l) => l.contains(c))) c,
    ];
    final guests = [
      for (final c in wild)
        if (!own.contains(c)) c,
    ];
    final most = toBeat == null
        ? own.length
        : toBeat!.size + extra + fewer + own.where(isMuted).length;
    for (final guest in [null, ...guests]) {
      for (var g = 0; g <= goblins.length; g++) {
        for (var w = 0; w <= wolves.length; w++) {
          for (var i = 0; i <= imps.length; i++) {
            final figures = g + w + i + (guest == null ? 0 : 1);
            if (figures > most) break;
            for (var p = 0; p <= min(plain.length, most - figures); p++) {
              // Beim Ausspielen reichen alle übrigen Buben oder keiner.
              if (toBeat == null && p > 0 && p < plain.length) continue;
              // Jede Karte soll einmal vorkommen, darum reihum.
              for (var turn = 0; turn < own.length; turn++) {
                Iterable<Card> some(List<Card> cards, int n) sync* {
                  for (var k = 0; k < n; k++) {
                    yield cards[(turn + k) % cards.length];
                  }
                }

                if (turn > 0 &&
                    turn >=
                        [plain, goblins, wolves, imps]
                            .map((l) => l.length)
                            .reduce(max)) {
                  break;
                }
                add([
                  if (guest != null) guest,
                  ...some(goblins, g),
                  ...some(wolves, w),
                  ...some(imps, i),
                  ...some(plain, p),
                ]);
              }
            }
          }
        }
      }
    }
  }

  /// Jeden Fahnenträger mit einem oder mehr Buben seiner Farbe, und danach mit
  /// allen übrigen.
  void _addBanners(List<Card> own, bool Function(Iterable<Card>) add) {
    for (final b in own) {
      if (abilityOf(b) != KroneAbility.bannerman) continue;
      final mates = [
        for (final c in own)
          if (c != b && c.suit == b.suit) c,
      ];
      if (mates.isEmpty) continue;
      final rest = own.where((c) => c != b && !mates.contains(c));
      final all = [...mates, ...rest];
      for (var n = 1; n <= all.length; n++) {
        add([b, ...all.take(n)]);
      }
      // Jeder von ihnen soll einmal dabei sein.
      for (final c in mates.skip(1)) {
        add([b, c]);
      }
    }
  }

  /// Mit [card] lassen sich auch andere Karten ihrer Höhe legen, die allein
  /// nicht stechen.
  bool _opens(Card card) =>
      risen.contains(card) ||
      lifts.containsKey(card) ||
      const {
        KroneAbility.gangBoss,
        KroneAbility.impostor,
        KroneAbility.dragon,
        KroneAbility.willOWisp,
        KroneAbility.necromancer,
        KroneAbility.doppelganger,
        KroneAbility.shifter,
        KroneAbility.phantom,
      }.contains(abilityOf(card)) ||
      crowds.containsKey(card) ||
      jumpsIn && abilityOf(card) == KroneAbility.huntress ||
      learned.containsKey(card);

  int _byRank(Card a, Card b) {
    final byRank = rankOf(a).index.compareTo(rankOf(b).index);
    return byRank != 0 ? byRank : a.compareTo(b);
  }

  /// Karten mit Fähigkeit zuletzt, außer nur der Drache hilft. Was nicht zählt,
  /// kommt ganz zum Schluss.
  int _worth(Card card) => switch (abilityOf(card)) {
        KroneAbility.dragon when dragonOnly || needsDragon => 0,
        _ when isMuted(card) => 3,
        null => 1,
        _ => 2,
      };

  /// Den Stich kann nur noch der Drache gewinnen.
  bool get needsDragon =>
      toBeat != null && !toBeat!.unbeatable && toBeat!.rank == Rank.joker;

  /// Mindestens so viele Karten, gleich welche, braucht es aus [cards], um zu
  /// stechen.
  int _leastOf(List<Card> cards) {
    if (toBeat == null) return 1;
    final counts = [for (final c in cards) _mostFor(c)]
      ..sort((a, b) => b.compareTo(a));
    var missing = toBeat!.size - aid - _spare;
    var n = 0;
    while (n < counts.length && missing > 0) {
      missing -= counts[n++];
    }
    return missing > 0 ? cards.length + 1 : max(1, n);
  }

  /// Ob [cards] sicher zu wenige sind, um zu stechen.
  bool _isTooFew(Set<Card> cards) =>
      toBeat != null &&
      cards.fold(_spare, (sum, c) => sum + _mostFor(c)) < toBeat!.size - aid;

  /// Um so viel kann alles, was vor dem Spieler liegt, die Anzahl erhöhen.
  late final int _spare = more + mirrors.values.fold(0, (sum, n) => sum + n);

  /// Als mehr Karten zählt [card] sicher nicht.
  int _mostFor(Card card) =>
      (crowds[card] ?? 0) +
      (learned.containsKey(card)
          ? 99
          : switch (abilityOf(card)) {
              KroneAbility.goblin ||
              KroneAbility.skeleton ||
              KroneAbility.rogue ||
              KroneAbility.masked =>
                2,
              KroneAbility.impostor => 4,
              KroneAbility.phantom => 3,
              // Je mehr Buben, desto mehr. Und als Riese reicht einer.
              KroneAbility.bannerman ||
              KroneAbility.giant ||
              KroneAbility.giantPirate ||
              KroneAbility.shifter ||
              KroneAbility.doppelganger =>
                99,
              _ => 1,
            });

  /// Zwei Summen, an denen sich eine Menge von Karten erkennen lässt, egal in
  /// welcher Reihenfolge.
  static (int, int) _key(Iterable<Card> cards) {
    var a = 0;
    var b = 0;
    for (final c in cards) {
      final (x, y) = _marks[c.id];
      a += x;
      b += y;
    }
    return (a, b);
  }

  static final List<(int, int)> _marks = () {
    final random = Random(1);
    return [
      for (var i = 0; i < kroneDeck.length; i++)
        (random.nextInt(1 << 30), random.nextInt(1 << 30)),
    ];
  }();
}

/// Karten, die ihr Besitzer noch nicht ausspielen darf: der Klabautermann bei
/// einer vollen [hand].
Iterable<Card> kroneStuck(List<Card> hand, Set<Card> spent) =>
    hand.length <= 3 || hand.every((c) => c.rank == Rank.king)
        ? const []
        : hand.where(
            (c) =>
                kroneAbilityOf(c) == KroneAbility.klabauter &&
                !spent.contains(c),
          );

/// Als was sich der Gestaltwandler nach [events] legen lässt: jede gespielte
/// Karte mit Fähigkeit und je Höhe ohne solche eine andere. Joker nie.
List<Card> kroneCopyable(Iterable<KroneEvent> events) {
  final gifted = <Card>{};
  final plain = <Rank, Card>{};
  for (final e in events.whereType<KronePlayed>()) {
    for (final c in e.cards) {
      if (c.isJoker) continue;
      if (kroneAbilityOf(c) != null) {
        gifted.add(c);
      } else {
        plain.putIfAbsent(c.rank, () => c);
      }
    }
  }
  final ranks = {for (final c in gifted) c.rank};
  return sortedCards([
    ...gifted,
    for (final c in plain.values)
      if (!ranks.contains(c.rank)) c,
  ]);
}
