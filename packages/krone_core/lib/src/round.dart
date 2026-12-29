import 'dart:math';

import 'package:card_core/card_core.dart';

import 'abilities.dart';
import 'dice.dart';
import 'effects.dart';
import 'events.dart';
import 'moves.dart';
import 'question.dart';
import 'rules.dart';
import 'situation.dart';

part 'round_abilities.dart';
part 'round_pack6.dart';
part 'round_pack7.dart';
part 'round_pack8.dart';
part 'round_pack9.dart';
part 'round_pack10.dart';
part 'round_fork.dart';

typedef _Step = void Function();

/// Eine Runde: Tribut und Almosen, die Frage, wer beginnt, und Stiche, bis nur
/// noch einer Karten hat.
///
/// Die Zeit zählt in halben Runden: Gerade ist ein Stich, ungerade die
/// Zwischenrunde danach. Eine Sperre von n Runden trifft einen Spieler n-mal in
/// einem Stich und n-mal in einer Zwischenrunde, ab dem nächsten Mal, wo er
/// dran wäre.
///
/// Was der Reihe nach zu geschehen hat, steht in [_steps]. Fragt einer der
/// Schritte jemanden, warten die übrigen auf die Antwort.
///
/// Plätze sind 0..n-1 im Uhrzeigersinn; „links“ ist der nächste Index, solange
/// kein Mahlstrom die Reihenfolge ändert.
class KroneRound {
  /// [lastFinishOrder] ist die Platzierung der vorigen Runde; ohne sie gibt es
  /// weder Tribut noch Almosen.
  KroneRound({
    required List<List<Card>> hands,
    required List<int>? lastFinishOrder,
    required Random random,
  })  : _hands = [for (final h in hands) sortedCards(h)],
        _seating = [for (var p = 0; p < hands.length; p++) p],
        _random = _Dice(random) {
    final dealt = [
      for (final h in hands) [...h],
    ];
    _outset = (random) => KroneRound(
          hands: dealt,
          lastFinishOrder: lastFinishOrder,
          random: random,
        );
    final all = hands.expand((h) => h).toList();
    Card? only(KroneAbility ability) =>
        all.where((c) => kroneAbilityOf(c) == ability).firstOrNull;
    _treasure = only(KroneAbility.pirateTreasure);
    _ghost = only(KroneAbility.phantom);
    _nameless = only(KroneAbility.nameless);
    _packs = {for (final c in all) kronePackOf(c)}.length;
    if (lastFinishOrder case final order?) {
      final [king, prince, ..., jester, outcast] = order;
      _first([
        () => _payTribute(from: outcast, to: king, count: 2),
        () => _payTribute(from: jester, to: prince, count: 1),
        () {
          _almsDue.addAll([(king, outcast), (prince, jester)]);
          _nextAlms();
        },
      ]);
    } else {
      _first([_begin]);
    }
    _run();
  }

  /// Dieselbe Runde wie [other], nur dass es ab jetzt mit [_random] weitergeht.
  /// Es darf kein Schritt offen sein.
  KroneRound._from(KroneRound other, this._random)
      : _hands = [
          for (final h in other._hands) [...h],
        ],
        _seating = [...other._seating],
        _treasure = other._treasure,
        _ghost = other._ghost,
        _nameless = other._nameless,
        _packs = other._packs {
    _adopt(other);
  }

  final List<List<Card>> _hands;
  final Random _random;
  final List<KroneEvent> _events = [];

  /// Der Stand vor dem letzten Zug, und was seither geschehen ist. Daraus lässt
  /// sich auch mitten in einer Frage eine Kopie machen.
  KroneRound Function(Random random)? _outset;
  final List<void Function(KroneRound round)> _since = [];

  /// Offene Almosen: Wer gibt wem?
  final List<(int, int)> _almsDue = [];

  late int _toMove;

  /// In dieser Reihenfolge ist man dran.
  final List<int> _seating;

  /// Wer im laufenden Stich schon dran war.
  final Set<int> _acted = {};
  final List<int> _finishOrder = [];

  /// Wer keine Karten mehr hat, aber noch eine Sperre abwarten muss.
  final List<int> _waiting = [];

  /// Halbe Runden seit Beginn, siehe oben.
  int _time = 0;
  final List<Effect> _effects = [];
  final List<Frost> _frosts = [];
  final List<Laid> _laid = [];
  Puppet? _puppet;

  /// Karten, die der Hütchenspieler vertauscht hat: ihre neue Fähigkeit, durch
  /// wen und wann.
  final Map<Card, (KroneAbility, int, int)> _swaps = {};

  /// Karten, die das Goldzepter erhöht oder der Intrigant erniedrigt hat.
  final List<Lift> _lifts = [];

  /// Der Gelehrte und was er gelernt hat, seit er wieder auf der Hand ist.
  final Map<Card, List<KroneAbility>> _learned = {};

  /// Fähigkeiten, die in dieser Runde schon ausgespielt oder genutzt wurden.
  /// Manche Karten wirken anders, wenn es die richtige war.
  final Set<KroneAbility> _seen = {};

  /// Wer in dieser Zwischenrunde schon den Ort gewechselt oder an seine
  /// Schatzkammer gegangen ist.
  final Set<int> _switched = {};
  final Set<int> _stowed = {};

  /// Wer sich im laufenden Stich an der Poststation schon entschieden hat;
  /// `null`, solange noch andere Fähigkeiten Karten daraus nehmen.
  Set<int>? _collected;
  final List<Trap> _traps = [];
  Ring? _ring;

  /// Gefesselte Karten, die ihr Besitzer jetzt ausspielen muss.
  final Set<Card> _due = {};

  /// Karten aus früheren Stichen, und was jemand abgelegt hat.
  final List<Card> _pile = [];
  final List<Card> _heap = [];

  /// Der Piratenschatz, wenn er mitspielt, und wer ihn gerade hat.
  late final Card? _treasure;
  Hoard? _hoard;

  /// Das Phantom, wenn es mitspielt, und wer es gerade hat.
  late final Card? _ghost;
  Hoard? _haunt;

  /// Der Namenlose, wenn er mitspielt: was er bei wem kann, wer ihn schon
  /// gespielt hat und wer ihn gerade gespielt, aber noch nicht verloren hat.
  late final Card? _nameless;
  final Map<int, KroneAbility> _masks = {};
  final Set<int> _unveiled = {};
  int? _onStage;

  /// So viele Packs sind im Spiel.
  late final int _packs;

  /// Durch Mitternacht steht bis dahin die Zeit, und wer sie angehalten hat.
  (int, int)? _halt;

  /// Womit die Sphinx zuletzt wen getroffen hat.
  (int, int)? _riddle;

  /// Hinter wem der Geheimbund steht, und was die Seherin gesehen hat.
  final List<Crowd> _crowds = [];
  final List<Prophecy> _prophecies = [];

  /// Die Reihenfolge, die der Geheimrat für diesen Stich bestimmt hat.
  List<int>? _order;

  /// Wen jeder zuletzt gestochen hat, die Letzten zuerst.
  final Map<int, List<int>> _victims = {};

  /// Wem der Siebte Sinn im laufenden Stich schon geholfen hat.
  final Set<int> _sensed = {};

  /// Welche Fähigkeiten im laufenden Stich gewirkt haben.
  final Map<Card, KroneAbility> _deeds = {};

  /// So viele Stiche hat die Sammlerin bei wem gezählt.
  (int, int)? _tally;

  /// Wie oft der Mondtempel jede Zeit schon verändert hat, und wer beim
  /// Sonnentempel in dieser Zwischenrunde und diesem Stich schon dran war.
  final Map<(Card, int), int> _tended = {};
  final List<(int, int)> _fed = [];
  final Set<int> _tolled = {};

  /// Wer den Duellanten in diesem Stich lieber behält.
  final Set<int> _keepsDuel = {};

  /// Mit welchem Zug ihn zuletzt ein Pirat gestohlen hat.
  int _plundered = -1;

  /// Karten, die der Meuterer gerade lenkt.
  final Set<Card> _mutinied = {};

  /// Wen dank des Seebären nichts stört, was die anderen gerade bewirken. Das
  /// gilt, bis der nächste Stich beginnt. Und wer in diesem Stich schon nach
  /// dem Seebären gefragt wurde.
  final Set<int> _unmoved = {};
  final Set<int> _dogAsked = {};

  /// Wer nur noch die Schiffsratte hatte und sie am Ende des Stichs
  /// zurückbekommt. So lange ist er nicht fertig.
  final Set<int> _swimmers = {};

  /// Wer statt des Gewinners anspielt, weil bei dem der Schwarze Fleck lag.
  int? _usurper;

  /// Der Riese wurde schon genutzt, der Riesenpirat kann nichts mehr.
  bool _giantDone = false;

  /// Wen der Bleizwerg beschwert, und was sich der Grubenherr geborgt hat.
  final List<Weight> _weights = [];
  final List<Loan> _loans = [];

  /// Wer gerade durch eine Fähigkeit Karten abgelegt hat, solange der
  /// Stolleneinsturz darauf warten kann.
  final Set<int> _losers = {};

  /// Was in den Runden gespielt wurde, in denen jemand gesperrt war.
  final Map<int, List<Card>> _missed = {};

  /// Was jemand in der laufenden Runde gelegt und bewegt hat, für den
  /// Förderkorb.
  final List<KronePlayed> _lastPlays = [];
  final List<KronePlayed> _mainPlays = [];
  final List<Moved> _ledger = [];

  /// Wie oft jeder in dieser Runde schon ausgespielt hat.
  final Map<int, int> _played = {};

  /// Wer den Stich gerade mit dem Nachbeben noch einmal stechen kann, und ob
  /// das in diesem Stich schon jemand konnte.
  int? _quaking;
  bool _quaked = false;

  /// Wer nach dem laufenden Stich eine Nebenrunde beginnt.
  int? _sideDue;

  /// Wem die laufende Nebenrunde gehört, und wer den Stich davor gewonnen hat.
  int? _side;
  int _winner = 0;

  /// Wer die Flügelschuhe in diesem Stich lieber behält, und wer ihn sich
  /// zuletzt mit ihnen geholt hat.
  final Set<int> _keepsShoes = {};
  int? _shoesWinner;

  /// Wer den laufenden Stich nach jetzigem Stand gewinnt.
  int get _trickWinner => _shoesWinner ?? _trick.last.player;

  /// Die Fähigkeit, die gerade wirkt, und wer die der gelegten Karten statt
  /// ihres Besitzers lenkt.
  Acting? _acting;
  final Map<Card, int> _pulled = {};

  /// Wen die Jägerin im laufenden Stich übersprungen hat.
  final Set<int> _skipped = {};

  /// Wer an der Reihe gewesen wäre, bevor sich jemand mit der Jägerin
  /// dazwischengedrängt hat.
  final List<int> _jumped = [];

  /// Orte, deren Wirkung der Runenschild für den laufenden Stich verhindert hat.
  final Set<Card> _quelled = {};

  /// Karten, deren Fähigkeit verbraucht ist.
  final Set<Card> _spent = {};

  /// Karten, denen der Wellenbrecher die Fähigkeit genommen hat: wer und wann.
  final Map<Card, (int, int)> _stripped = {};

  /// Vampirinnen, die schon Joker sind, und wann die anderen es werden.
  final Set<Card> _risen = {};
  final Map<Card, int> _rising = {};

  /// So oft wurde der Totenbeschwörer genutzt, und ob er noch fordern kann:
  /// nur, solange er seit dem Beginn des Spielens beim selben Spieler ist.
  int _necromancerUses = 0;
  bool _necromancerClaims = true;

  /// Tribut und Almosen sind vorbei.
  bool _begun = false;

  /// Die zuletzt genutzten Fähigkeiten und mit welchem Zug sie kamen.
  final List<Card> _lastUsed = [];
  int _lastUsedIn = -1;
  int _moves = 0;

  /// Wer den Klabautermann nach dieser Runde weitergibt und von wem ihn der
  /// jetzige Besitzer hat.
  int? _handsOn;
  int? _klabauterFrom;

  /// Wer das Irrlicht gelegt hat, seit wann alle stechen müssen.
  (int, int)? _forced;

  /// Die Züge des laufenden Stichs und was davon noch auf dem Tisch liegt.
  final List<KronePlayed> _trick = [];
  final List<Card> _table = [];

  /// Was am Ende des Stichs noch wirkt.
  final List<Claim> _claims = [];

  final List<_Step> _steps = [];

  /// Die offene Frage und was die Antwort bewirkt.
  (KroneQuestion, void Function(List<int> choices))? _open;

  int get playerCount => _hands.length;

  /// Wer am Zug ist; `null`, wenn die Runde vorbei ist.
  int? get toMove => isOver ? null : question?.player ?? _toMove;

  /// Wer gerade Almosen geben muss.
  bool get awaitsAlms => _almsDue.isNotEmpty;

  /// Die zu stechenden Karten; `null`, wenn neu angespielt wird.
  KronePlayed? get toBeat => kroneToBeat(_events);

  List<Card> hand(int player) => List.unmodifiable(_hands[player]);

  /// Die Spieler in der Reihenfolge, in der sie dran sind.
  List<int> get seating => List.unmodifiable(_order ?? _seating);

  bool hasActed(int player) => _acted.contains(player);

  bool hasFinished(int player) => _finishOrder.contains(player);

  /// Hat noch Karten. Wer keine hat, bekommt auch keine mehr.
  bool isPlaying(int player) => _hands[player].isNotEmpty;

  /// Wer in welcher Reihenfolge fertig wurde. Vollständig, sobald [isOver].
  List<int> get finishOrder => List.unmodifiable(_finishOrder);

  List<KroneEvent> get events => List.unmodifiable(_events);

  bool get isOver => _finishOrder.length == playerCount;

  /// Die offene Entscheidung, meist über eine Fähigkeit.
  KroneQuestion? get question => _open?.$1;

  /// Karten, deren Fähigkeit verbraucht oder verloren ist.
  Set<Card> get spent => {
        ..._spent,
        ..._stripped.keys,
        for (final e in _effects)
          if (e.mark == KroneMark.shackled || _hushes(e))
            // Der Rebellin kann niemand die Fähigkeit nehmen.
            if (_own(e.card!) != KroneAbility.rebel) e.card!,
      };

  bool _hushes(Effect e) => e.mark == KroneMark.hushed && e.activeAt(_time);

  /// Orte, die verdeckt neben dem aktiven liegen.
  Set<Card> get closed => {
        for (final l in _laid)
          if (!l.open) l.card,
      };

  /// So oft lassen sich die Karten, die offen liegen, noch nutzen. Bei
  /// Unglücksring und Piratenschatz sind es die Runden, die noch Zeit bleiben, bei der
  /// Schatzkammer die Karten darin und beim Gelehrten, was er schon kann.
  Map<Card, int> get uses => {
        for (final l in _laid)
          if (_usesOf(l.card) case final n when n > 0) l.card: n,
        if (_ring case final ring?
            when !_spent.contains(ring.card) &&
                _hands[ring.player].contains(ring.card) &&
                ring.free - _time >= 2)
          ring.card: (ring.free - _time) ~/ 2,
        if (_hoard case final hoard? when _treasurer == hoard.player)
          if (_tricksIn(_time, _dueOf(hoard)) case final n when n > 0)
            _treasure!: n,
        if (_haunt case final haunt? when haunt.due < _never)
          if (_tricksIn(_time, haunt.due) case final n when n > 0) _ghost!: n,
        if (_tally case (final p, final n)?)
          for (final c in _hands[p])
            if (_own(c) == KroneAbility.tallier) c: n,
      };

  /// Der Gelehrte kann mit mehreren Fähigkeiten zugleich liegen.
  int _usesOf(Card card) => _laid.where((l) => l.card == card).fold(
        0,
        (n, l) => n + _usesLeft(l) + l.stored.length + l.lessons.length,
      );

  int _usesLeft(Laid laid) => switch (laid.ability) {
        KroneAbility.minotaur || KroneAbility.hydra => laid.strings.entries
            .where((e) => isPlaying(e.key))
            .fold(0, (sum, e) => sum + e.value),
        KroneAbility.archmage => _effects
            .where(
              (e) => e.source == laid.card && e.mark == KroneMark.conjuring,
            )
            .fold(0, (most, e) => max(most, _tricksIn(_time, e.until))),
        _ => laid.uses,
      };

  /// Vampirinnen, die schon Joker sind.
  Set<Card> get risen => Set.unmodifiable(_risen);

  /// Karten, deren Fähigkeit der Doppelgänger gerade hat.
  List<Card> get lastUsed => List.unmodifiable(_lastUsed);

  /// Karten, die vor [player] liegen, siehe auch [closed]. Der Baumeister folgt
  /// auf den Ort, den er ausbaut.
  List<Card> laidBy(int player) => {
        for (final l in _laid)
          if (l.player == player) ...[
            l.card,
            if (l.builder case final builder?) builder,
          ],
        ..._hands[player].where((c) => kroneLiesOpen(c) && !_spent.contains(c)),
      }.toList();

  /// Ob [player] so viele aktive Orte hat, wie er darf.
  bool hasPlace(int player) =>
      _openPlacesOf(player).length >= _placesFor(player);

  /// So viele Stiche muss [player] noch aussetzen.
  int lockedFor(int player) => _longest(player, KroneMark.locked);

  int _longest(int player, KroneMark mark, [int? amount]) => _effects
      .where(
        (e) =>
            e.target == player &&
            e.mark == mark &&
            (amount == null || e.amount == amount),
      )
      .fold(0, (most, e) => max(most, _tricksLeft(player, e)));

  /// Karten, die [player] nicht legen darf, und für wie viele Stiche noch.
  Map<Card, int> bansFor(int player) {
    final result = <Card, int>{};
    for (final e in _effects) {
      if (e.target != player || e.mark != KroneMark.banned) continue;
      final left = _tricksLeft(player, e);
      if (left > (result[e.card] ?? 0)) result[e.card!] = left;
    }
    return result;
  }

  /// Alle laufenden Wirkungen außer verbotenen Karten.
  List<KroneStatus> get statuses => [
        for (var p = 0; p < playerCount; p++)
          for (final mark in KroneMark.values)
            if (mark == KroneMark.trapping) ...[
              if (_traps.any((t) => t.owner == p)) KroneStatus(p, mark, 0),
            ] else if (mark == KroneMark.leaden) ...[
              if (_leadOn(p) case final lead when lead > 0)
                KroneStatus(p, mark, 0, lead),
            ] else if (mark == KroneMark.timeless) ...[
              if (_halt case (final by, final until)? when by == p)
                if (_tricksIn(_time, until) case final left when left > 0)
                  KroneStatus(p, mark, left),
            ] else if (mark == KroneMark.cowed) ...[
              if (_hydraOver(p) case final hydra?)
                KroneStatus(p, mark, 0, hydra.strings[p]!),
            ] else if (mark == KroneMark.grounded) ...[
              if (_passageOver(p) case final loan?)
                KroneStatus(p, mark, _tricksIn(_time, loan.until)),
            ] else if (mark == KroneMark.muted || mark == KroneMark.sealed)
              for (final amount in {
                for (final e in _effects)
                  if (e.target == p && e.mark == mark) e.amount,
              })
                if (_longest(p, mark, amount) case final left when left > 0)
                  KroneStatus(p, mark, left, amount)
                else
                  ...[]
            else if (mark != KroneMark.banned && mark != KroneMark.hushed)
              if (_longest(p, mark) case final left when left > 0)
                KroneStatus(p, mark, left, _strongest(p, mark)),
      ];

  /// Wie oft [player] unter [effect] noch in einem Stich an der Reihe wäre.
  int _tricksLeft(int player, Effect effect) {
    var left = 0;
    for (var t = max(effect.from, _time); t < effect.until; t++) {
      final done = _side != null || _acted.contains(player);
      if (t.isEven && !(t == _time && done)) left++;
    }
    return left;
  }

  /// Ob [e] gerade auf [player] wirkt. Mit dem Seebären stört ihn nichts von
  /// den anderen.
  bool _applies(Effect e, int player) =>
      e.target == player &&
      e.activeAt(_time) &&
      (!_unmoved.contains(player) || e.owner == player || e.isFixed);

  bool _has(int player, KroneMark mark) =>
      _effects.any((e) => e.mark == mark && _applies(e, player));

  /// Von mehreren Erhöhungen zählt nur die stärkste, ebenso beim Erniedrigen.
  int _strongest(int player, KroneMark mark) => _effects
      .where((e) => e.target == player && e.mark == mark && e.until > _time)
      .fold(0, (most, e) => max(most, e.amount));

  int _amount(int player, KroneMark mark) => _effects
      .where((e) => e.mark == mark && _applies(e, player))
      .fold(0, (most, e) => max(most, e.amount));

  bool _isShielded(int player) => _has(player, KroneMark.shielded);

  /// Kann keine Fähigkeiten nutzen: durch den Bannkreis oder in der Nebenrunde
  /// eines anderen.
  bool _isSilenced(int player) =>
      _side != null && _side != player && !_unmoved.contains(player) ||
      _isPetrified(player, KroneMark.silenced) ||
      _hydraOver(player) != null ||
      !_isShielded(player) && _has(player, KroneMark.silenced);

  /// Ob [mark] auf [player] vom Basilisken oder vom Eisenzwerg kommt: Davor
  /// schützt nichts.
  bool _isPetrified(int player, KroneMark mark) => _effects.any(
        (e) => e.isRelentless && e.mark == mark && _applies(e, player),
      );

  /// Hat den Verräter auf der Hand und kann nur negative Fähigkeiten nutzen.
  bool _isBetrayed(int player) =>
      !_isShielded(player) &&
      !_has(player, KroneMark.immune) &&
      _hands[player].any(
        (c) => _own(c) == KroneAbility.traitor && !_spent.contains(c),
      );

  /// Was die Wirkungen [mark] auf [player] gerade meinen: Farben oder Höhen.
  Set<int> _amounts(int player, KroneMark mark) => {
        if (!_isShielded(player))
          for (final e in _effects)
            if (e.mark == mark && _applies(e, player)) e.amount,
      };

  Set<Suit> _muted(int player) => {
        for (final i in _amounts(player, KroneMark.muted)) Suit.values[i],
      };

  /// Karten mit [ability], die offen vor [player] liegen und wirken können, bei
  /// Orten nur der aktive. Seinen Ort nutzt man auch, wenn man gesperrt ist
  /// oder keine Fähigkeiten hat, außer durch den Basilisken und in der
  /// Nebenrunde eines anderen.
  Iterable<Laid> _ready(int player, KroneAbility ability) => (ability.isPlace
          ? _side != null && _side != player ||
              _passageOver(player) != null ||
              _isPetrified(player, KroneMark.silenced)
          : _isSilenced(player) || _isBetrayed(player) && !ability.isNegative)
      ? const []
      : _laid.where(
          (l) =>
              l.player == player &&
              l.ability == ability &&
              _isActive(l) &&
              !_quelled.contains(l.card) &&
              !_effects.any((e) => _hushes(e) && e.card == l.card) &&
              !_muted(player).contains(l.card.suit),
        );

  /// Wie oft der Ort [place] für [player] gerade wirkt: 0, 1 oder ausgebaut 2.
  int _placeOf(int player, KroneAbility place) =>
      _ready(player, place).firstOrNull?.factor ?? 0;

  /// Karten, die [player] sicher verwahrt hat.
  Set<Card> storedBy(int player) => {
        for (final l in _laid)
          if (l.player == player)
            for (final c in l.stored)
              if (_hands[player].contains(c)) c,
      };

  /// Die Handkarten von [player], die sich treffen, sehen oder fordern lassen.
  List<Card> _exposed(int player) {
    final stored = storedBy(player);
    return [
      for (final c in _hands[player])
        if (!stored.contains(c) && !_isBeyond(c)) c,
    ];
  }

  /// Auf der Hand kann [card] keine Fähigkeit etwas anhaben.
  bool _isBeyond(Card card) => kroneUntouchable(card) || card == _nameless;

  /// Die Fähigkeit von [card] in dieser Runde.
  KroneAbility? _own(Card card) =>
      _learned[card]?.first ??
      _swaps[card]?.$1 ??
      (card == _nameless ? _masks[_bearer] : null) ??
      kroneAbilityOf(card);

  /// Die Sirene, die gerade für [player] spielt.
  Puppet? _puppetOf(int player) =>
      _puppet?.target == player && !_unmoved.contains(player) ? _puppet : null;

  /// Ob die Jägerin [player] im laufenden Stich übersprungen hat.
  bool _isSkipped(int player) =>
      _skipped.contains(player) && !_unmoved.contains(player);

  bool _isLocked(int player) =>
      _isPetrified(player, KroneMark.locked) ||
      _has(player, KroneMark.locked) && !_isShielded(player);

  /// Ob [player] so gesperrt ist, dass auch sein Drache nicht hilft: Der
  /// beendet nur Sperren von Karten, die im laufenden Stich gelegt wurden.
  bool _isBarred(int player) => _effects.any(
        (e) =>
            e.mark == KroneMark.locked &&
            _applies(e, player) &&
            (e.isRelentless || !_isShielded(player)) &&
            !_isBreakable(e, player),
      );

  /// Um so viel sind die Karten von [player] gerade höher.
  int _shift(int player) =>
      max(_amount(player, KroneMark.raised), _boonOf(player).$1) -
      _drop(player);

  /// Um so viel sind sie niedriger, abgesehen vom Bleizwerg.
  int _drop(int player) {
    if (_isShielded(player)) return 0;
    final plagued =
        !_has(player, KroneMark.immune) && _hands[player].any(_isKlabauter);
    return max(_amount(player, KroneMark.lowered), plagued ? 1 : 0);
  }

  /// Mit der Jägerin darf [player] auch legen, wenn jemand anderes am Zug ist,
  /// solange er in diesem Stich weder gelegt noch gepasst hat. Wer den Stich
  /// beginnt, lässt sich nicht überspringen.
  bool mayJumpIn(int player) =>
      toMove != null &&
      _trick.isNotEmpty &&
      toMove != player &&
      question == null &&
      !awaitsAlms &&
      isPlaying(player) &&
      !hasActed(player) &&
      !_skipped.contains(player) &&
      !_isLocked(player) &&
      !_isResting(player) &&
      _puppetOf(player) == null;

  /// Was [player] jetzt legen könnte, vielleicht auch außer der Reihe.
  KroneSituation outlook(int player) =>
      _outlook(player, jumpsIn: mayJumpIn(player));

  /// Was alle über die Karten auf dem Tisch wissen, für Zuschauer. Was der
  /// Namenlose kann, gehört erst dazu, wenn er gespielt ist.
  KroneSituation get publicSituation => KroneSituation(
        toBeat: toBeat,
        spent: spent,
        copyable: kroneCopyable(_events),
        lastUsed: _lastUsed,
        risen: _risen,
        swapped: {
          for (final MapEntry(key: c, value: swap) in _swaps.entries)
            c: swap.$1,
          if (_masks[_onStage] case final mask?) _nameless!: mask,
        },
        lifts: _changes(playerCount),
        learned: _learned,
        crowds: _crowdSizes,
      );

  /// Was [player] legen darf, wenn er am Zug ist.
  KroneSituation situation(int player) => _outlook(player, jumpsIn: false);

  KroneSituation _outlook(int player, {required bool jumpsIn}) {
    final now = _limits(player, jumpsIn: jumpsIn);
    if (!_hands[player].any(now.mayShatter)) return now;
    bool ends(int owner, int start) => owner != player && start == _stamp;
    final effects = _effects
        .where(
          (e) =>
              e.mark == KroneMark.locked ||
              e.isFixed ||
              _isPlace(e.source) ||
              !ends(e.owner, e.start),
        )
        .toList();
    final stripped = {
      for (final MapEntry(key: c, value: by) in _stripped.entries)
        if (!ends(by.$1, by.$2)) c: by,
    };
    if (effects.length == _effects.length &&
        stripped.length == _stripped.length) {
      return now;
    }
    // Kurz so tun, als hätte der Drache alles schon beendet.
    final (allEffects, allStripped) = (_effects.toList(), {..._stripped});
    void put(List<Effect> effects, Map<Card, (int, int)> stripped) {
      _effects
        ..clear()
        ..addAll(effects);
      _stripped
        ..clear()
        ..addAll(stripped);
    }

    put(effects, stripped);
    try {
      return now..freed = _limits(player, jumpsIn: jumpsIn);
    } finally {
      put(allEffects, allStripped);
    }
  }

  KroneSituation _limits(int player, {required bool jumpsIn}) {
    if (_quaking == player) {
      return _situation(
        player,
        only: _hands[player].firstWhere(
          (c) => _own(c) == KroneAbility.aftershock,
        ),
      );
    }
    final shackled = _isShielded(player)
        ? null
        : _effects
            .where(
              (e) =>
                  e.mark == KroneMark.shackled &&
                  _applies(e, player) &&
                  _hands[player].contains(e.card),
            )
            .firstOrNull;
    if (shackled != null) {
      return _situation(player, only: shackled.card, jumpsIn: jumpsIn);
    }
    if (jumpsIn) return _situation(player, jumpsIn: true);
    for (final card in _due.where(_hands[player].contains)) {
      final now = _situation(player, only: card, mustBeat: true);
      if (now.canPlay(_hands[player])) return now;
    }
    return _situation(player);
  }

  KroneSituation _situation(
    int player, {
    Card? only,
    bool mustBeat = false,
    bool jumpsIn = false,
  }) {
    final (up, count) = _boonOf(player);
    final raised = _amount(player, KroneMark.raised);
    final more = _amount(player, KroneMark.more);
    return KroneSituation(
      toBeat: toBeat,
      bare: _unmoved.contains(player) ? _bareRank(player) : null,
      spent: spent,
      bans: [
        if (!_isShielded(player))
          for (final e in _effects)
            if (e.mark == KroneMark.banned && _applies(e, player)) e.card!,
        ...kroneStuck(_hands[player], _spent),
      ],
      copyable: kroneCopyable(_events),
      lastUsed: _lastUsed,
      risen: _risen,
      shift: _shift(player),
      sag: _isShielded(player) || _unmoved.contains(player)
          ? 0
          : max(0, _leadOn(player) - _drop(player)),
      treasure: up + count > 0 ? _treasureOf(player) : null,
      treasureShift: max(0, up - raised),
      treasureMore: max(0, count - more),
      dragonOnly: _isLocked(player) || _isSkipped(player),
      barred: _isBarred(player),
      silenced: _isSilenced(player),
      betrayed: _isBetrayed(player),
      mustBeat: toBeat != null &&
          (mustBeat ||
              _forced != null &&
                  _forced!.$1 != player &&
                  !_unmoved.contains(player) &&
                  !_isShielded(player)),
      swapped: {
        for (final MapEntry(key: c, value: swap) in _swaps.entries) c: swap.$1,
        // Jeder sieht nur, was der Namenlose bei ihm selbst kann, bis er
        // gespielt ist.
        if (_masks[_onStage ?? player] case final mask?) _nameless!: mask,
      },
      lifts: _changes(player),
      mirrors: {
        for (final l in _ready(player, KroneAbility.magicMirror))
          l.card: l.uses,
      },
      belts: {
        for (final l in _ready(player, KroneAbility.strengthBelt))
          l.card: l.uses,
      },
      sealed: {
        for (final i in _amounts(player, KroneMark.sealed)) Rank.values[i],
      },
      muted: _muted(player),
      more: max(more, count),
      fewer: _isShielded(player) ? 0 : _amount(player, KroneMark.fewer),
      only: only,
      tilt: _placeOf(player, KroneAbility.tiltyard),
      aid: _placeOf(player, KroneAbility.fairyGrove),
      extra: 2 * _placeOf(player, KroneAbility.barracks),
      ladder: _placeOf(player, KroneAbility.ladderShaft),
      stubborn: (_played[player] ?? 0) == 0 ? null : _hands[player].length,
      wall: _wallAgainst(player),
      stored: storedBy(player),
      learned: _learned,
      jumpsIn: jumpsIn,
      crowds: _crowdSizes,
      sense: _sensed.contains(player)
          ? null
          : _ready(player, KroneAbility.seventhSense).firstOrNull?.card,
    );
  }

  /// Als wie viele mehr zählt, was man mit den Karten des Geheimbunds legt.
  Map<Card, int> get _crowdSizes => {
        for (final c in _crowds)
          c.card: _crowds
              .where((o) => o.card == c.card)
              .fold(0, (most, o) => max(most, o.amount)),
      };

  /// Um wie viel jede Karte höher oder niedriger ist. Es zählen die stärkste
  /// Erhöhung und die stärkste Erniedrigung.
  Map<Card, int> _changes(int player) {
    final lifts = [
      for (final l in _lifts)
        if (!_unmoved.contains(player) || l.owner == player) l,
    ];
    final result = <Card, int>{};
    for (final card in {for (final l in lifts) l.card}) {
      final amounts = [
        0,
        for (final l in lifts)
          if (l.card == card) l.amount,
      ];
      result[card] = amounts.reduce(max) + amounts.reduce(min);
    }
    return result..removeWhere((_, amount) => amount == 0);
  }

  /// Um so viel höher muss [player] wegen der Stadtmauer sein.
  int _wallAgainst(int player) {
    final beat = toBeat?.player;
    return beat == null ||
            beat == player ||
            _unmoved.contains(player) ||
            _isShielded(player)
        ? 0
        : switch (_placeOf(beat, KroneAbility.cityWall)) {
            0 => 0,
            // Ausgebaut ist sie um eins höher.
            final factor => 1 + factor,
          };
  }

  // --- Züge ----------------------------------------------------------------

  /// König oder Prinz geben alle Karten der Höhe [rank] her.
  void giveAlms(int player, Rank rank) {
    _checkTurn(player);
    if (!awaitsAlms) throw IllegalMoveException('Es gibt keine Almosen');
    final cards = _hands[player]
        .where((c) => c.rank == rank && !kronePurelyNegative(c))
        .toList();
    if (cards.isEmpty) {
      throw IllegalMoveException('Keine Karte dieser Höhe zu verschenken');
    }
    _remember((r) => r.giveAlms(player, rank));
    final (_, to) = _almsDue.removeAt(0);
    _move(cards, player, to);
    _events.add(KroneAlms(player, to, cards.length, cards));
    _nextAlms();
    _run();
  }

  void play(int player, KronePlay play) {
    final jumpsIn = mayJumpIn(player);
    if (!jumpsIn) _checkPlaying(player);
    if (!play.cards.every(_hands[player].contains)) {
      throw IllegalMoveException('Karte ist nicht auf der Hand');
    }
    final reading = outlook(player).find(play);
    if (reading == null) {
      throw IllegalMoveException('$play darf hier nicht gelegt werden');
    }
    _remember((r) => r.play(player, play));
    _jumped.clear();
    if (jumpsIn) {
      _jumped.addAll([
        for (final p in [_toMove, ..._after(_toMove)].takeWhile(
          (p) => p != player,
        ))
          if (isPlaying(p) && !hasActed(p) && !_skipped.contains(p)) p,
      ]);
    }
    _put(player, reading);
    _run();
  }

  void pass(int player) {
    _checkPlaying(player);
    if (toBeat == null) {
      throw IllegalMoveException('Beim Ausspielen kann man nicht passen');
    }
    if (situation(player).mustBeat) {
      throw IllegalMoveException('Passen ist gerade nicht erlaubt');
    }
    _remember((r) => r.pass(player));
    _pass(player);
    _run();
  }

  /// Beantwortet die offene Frage, siehe [KroneAnswer].
  void answer(int player, List<int> choices) {
    _checkTurn(player);
    final open = _open;
    if (open == null) throw IllegalMoveException('Es gibt keine Frage');
    final (question, carryOut) = open;
    if (!question.allows(choices)) {
      throw IllegalMoveException('$choices steht nicht zur Wahl');
    }
    _since.add((r) => r.answer(player, choices));
    _open = null;
    // Beim Tyrannen heißt nichts zu wählen, dass die Karte abgelegt wird.
    final discards =
        question.ability == KroneAbility.tyrant && question.cards.isNotEmpty;
    if (choices.isEmpty && question.ask != KroneAsk.play && !discards) {
      // Wer den Runenschild behält, soll niemand sehen.
      _events.add(KroneDeclined(question.isSecret ? question.to! : player));
    }
    final acting = _acting;
    if (acting != null &&
        !acting.announced &&
        choices.isNotEmpty &&
        question.ability == acting.ability &&
        question.on == acting.player &&
        question.player == _decider(acting.player)) {
      // Beim Bannkreis kann man sich auch nur selbst schützen.
      acting.harmless = question.ability == KroneAbility.ward &&
          question.options[choices.single].single == 1;
      _announce(
          acting,
          () => carryOut(choices),
          switch (question.ask) {
            KroneAsk.player => question.players[choices.single],
            _ => null,
          });
    } else {
      carryOut(choices);
    }
    _run();
  }

  void _checkTurn(int player) {
    if (player != toMove) {
      throw IllegalMoveException('Spieler $player ist nicht am Zug');
    }
  }

  void _checkPlaying(int player) {
    _checkTurn(player);
    if (awaitsAlms) throw IllegalMoveException('Zuerst kommen die Almosen');
    if (question != null) {
      throw IllegalMoveException('Zuerst kommt die offene Frage');
    }
  }

  // --- Ablauf --------------------------------------------------------------

  /// Reiht [steps] vor allem anderen ein.
  void _first(List<_Step> steps) => _steps.insertAll(0, steps);

  /// Führt Schritte aus, bis jemand gefragt oder am Zug ist.
  void _run() {
    while (_open == null && !isOver && _steps.isNotEmpty) {
      _steps.removeAt(0)();
      _watchTreasure();
      _watchGhost();
      _watchTally();
    }
  }

  /// Stellt eine Frage. Danach darf ein Schritt nichts mehr tun.
  void _ask(KroneQuestion question, void Function(List<int> choices) then) {
    assert(_open == null);
    _open = (question, then);
  }

  void _nextAlms() {
    while (awaitsAlms) {
      final (from, _) = _almsDue.first;
      if (!_hands[from].every(kronePurelyNegative)) {
        _toMove = from;
        return;
      }
      _almsDue.removeAt(0);
    }
    _first([_begin]);
  }

  /// Zuerst zieht jeder, was der Namenlose bei ihm kann.
  void _begin() {
    _begun = true;
    _first([
      if (_nameless != null) _drawMasks,
      _start,
    ]);
  }

  /// Bestimmt, wer anspielt: wer die Startkarte hat, sonst der höchste Wurf.
  void _start() {
    for (final (player, hand) in _hands.indexed) {
      final card = hand.where(isStartCard).firstOrNull;
      if (card == null) continue;
      hand.remove(card);
      _events.add(KroneStartCard(player, card));
      _showOpen();
      _first([() => _settle(player), () => _openTrick(player)]);
      return;
    }
    var rolling = [for (var p = 0; p < playerCount; p++) p];
    while (rolling.length > 1) {
      final roll = KroneRolled({
        for (final p in rolling) p: Die.d20.roll(_random),
      });
      _events.add(roll);
      rolling = roll.best;
    }
    _showOpen();
    _openTrick(rolling.single);
  }

  /// Zeigt Klabautermann, Unglücksring, Piratenschatz und Sphinx.
  void _showOpen() {
    for (final (player, hand) in _hands.indexed) {
      for (final card in hand.where(kroneLiesOpen)) {
        _events.add(KroneLaid(player, card));
      }
    }
  }

  /// Alle außer [player] in der Reihenfolge, in der sie nach ihm dran sind.
  List<int> _after(int player) => _round(player, _order ?? _seating);

  static List<int> _round(int player, List<int> seating) {
    final n = seating.length;
    final at = seating.indexOf(player);
    return [for (var i = 1; i < n; i++) seating[(at + i) % n]];
  }

  /// Wer von ihnen noch Karten hat.
  /// Bei einer umgelenkten Fähigkeit ist es nur der, von dem sie kam.
  List<int> _rivals(int player) {
    final victim = _acting?.player == player ? _acting?.victim : null;
    return [
      for (final p in _after(player))
        if (isPlaying(p) && (victim == null || p == victim)) p,
    ];
  }

  /// Ein neuer Stich: Es spielt [winner] an oder links von ihm der Erste, der
  /// kann. Vorher kann jemand den Klabautermann loswerden oder eine Nebenrunde
  /// ankündigen wollen.
  void _openTrick(int winner) {
    if (_puppet case final puppet?) {
      puppet.acted = false;
      if (--puppet.tricks <= 0) _puppet = null;
    }
    _lastPlays.clear();
    _mainPlays.clear();
    _ledger.clear();
    _unmoved.clear();
    _dogAsked.clear();
    _order = null;
    _fadeMagic();
    final all = [winner, ..._after(winner)];
    _first([
      _fulfill,
      _passMask,
      _passTreasure,
      _passGhost,
      _turnRing,
      _askSphinx,
      for (final p in all) () => _offerRescue(p),
      _offerKlabauter,
      for (final p in all) () => _offerMoon(p),
      for (final p in all) () => _visit(p, winner),
      for (final p in all) () => _offerMagic(p),
      () => _offerSide(winner),
    ]);
  }

  /// Wer den Weltenschlüssel hat, kann vor dem Stich, den [winner] anspielt,
  /// eine Nebenrunde ankündigen. Sie kommt danach, siehe [_openSide].
  void _offerSide(int winner) {
    for (final p in [winner, ..._after(winner)]) {
      if (!isPlaying(p) || _isLocked(p) || _isResting(p)) continue;
      final key = _ready(p, KroneAbility.worldKey).firstOrNull;
      if (key == null || !situation(p).canPlay(_hands[p])) continue;
      _ask(
        KroneQuestion(
          _decider(p),
          KroneAsk.option,
          KroneAbility.worldKey,
          on: p,
          options: const [
            [1],
          ],
        ),
        (choices) {
          if (choices.isNotEmpty) {
            _useItem(key);
            _sideDue = p;
          }
          _lead(winner);
        },
      );
      return;
    }
    _lead(winner);
  }

  /// Die angekündigte Nebenrunde nach dem Stich, den [winner] gewonnen hat. Ob
  /// sie stattfindet: Wer sie wollte, muss noch legen können.
  bool _openSide(int winner) {
    final p = _sideDue;
    _sideDue = null;
    if (p == null || !isPlaying(p) || _isLocked(p) || _isResting(p)) {
      return false;
    }
    if (!situation(p).canPlay(_hands[p])) return false;
    _side = p;
    _winner = winner;
    _events.add(KroneFeat(p, KroneAbility.worldKey));
    _first([() => _turnTo(p)]);
    return true;
  }

  /// Der Unglücksring: Erst hat sein Besitzer Zeit, dann ist er gesperrt.
  void _turnRing() {
    for (final (p, hand) in _hands.indexed) {
      final card = hand
          .where(
            (c) =>
                kroneAbilityOf(c) == KroneAbility.cursedRing &&
                !_spent.contains(c),
          )
          .firstOrNull;
      if (card == null) continue;
      final ring = _ring;
      if (ring == null || ring.player != p || _time >= ring.until) {
        final roll = Die.d4.roll(_random);
        _ring = Ring(card, p, roll, _later(_time));
        _events.add(KroneCast(p, KroneAbility.cursedRing, roll, rounds: roll));
      } else if (!ring.struck && _time >= ring.free) {
        ring.struck = true;
        _strike(p, KroneAbility.cursedRing, p, lasting: true, () {
          _impose(KroneMark.locked, card, p, p, ring.rounds);
          _events.add(
            KroneJailed(
              p,
              p,
              0,
              ability: KroneAbility.cursedRing,
              rounds: ring.rounds,
            ),
          );
        });
      }
      return;
    }
  }

  void _offerKlabauter() {
    final holder = [
      for (var p = 0; p < playerCount; p++)
        if (_hands[p].any(_isKlabauter)) p,
    ].firstOrNull;
    if (holder == null || _isLocked(holder) || _isResting(holder)) return;
    if (_klabauterHeirs(holder).isEmpty) return;
    _ask(
      KroneQuestion(
        _decider(holder),
        KroneAsk.option,
        KroneAbility.klabauter,
        on: holder,
        options: const [
          [1],
        ],
      ),
      (choices) {
        if (choices.isNotEmpty) _handsOn = holder;
      },
    );
  }

  List<int> _klabauterHeirs(int holder) {
    final rivals = _rivals(holder);
    return rivals.length < 2
        ? rivals
        : rivals.where((p) => p != _klabauterFrom).toList();
  }

  bool _isResting(int player) =>
      _has(player, KroneMark.resting) || _handsOn == player;

  /// Wer den Stich anspielt, wenn [winner] den letzten gewonnen hat.
  int? _leader(int winner) => [winner, ..._after(winner)]
      .where(
        (p) =>
            isPlaying(p) &&
            !_isLocked(p) &&
            !_isResting(p) &&
            situation(p).canPlay(_hands[p]),
      )
      .firstOrNull;

  void _lead(int winner) {
    final leader = _leader(winner);
    // Wer vorher dran gewesen wäre, kann das mit dem Seebären noch werden.
    for (final p in [winner, ..._after(winner)]) {
      if (_offerDog(p, () => _lead(winner))) return;
      if (p == leader) break;
    }
    if (leader != null) {
      return _first([
        for (final p in [leader, ..._after(leader)])
          () => _charge(p, leader, {}),
        () => _arrange(leader),
        () => _turnTo(leader),
      ]);
    }
    _skipTrick(winner);
  }

  /// Niemand legt etwas: Die Runde vergeht ohne Stich.
  void _skipTrick(int winner) {
    _acted.clear();
    _skipped.clear();
    _quelled.clear();
    _forced = null;
    _events.add(const KroneIdle());
    _first([_tick, () => _closeRound(winner)]);
  }

  /// [player] ist am Zug, oder die Sirene für ihn.
  void _turnTo(int player) {
    if (_puppetOf(player) case final puppet?) {
      _playFor(puppet);
    } else {
      _toMove = player;
    }
  }

  /// Wie [_place], außer der Geheimrat lässt [player] die Karten wieder
  /// zurücknehmen.
  void _put(int player, KronePlay play) =>
      _offerRecall(player, play, () => _place(player, play));

  /// Wie [_lay]. Geht der Zug nur dank des eigenen Orts, kann der Runenschild
  /// das verhindern. Dann bleiben die Karten auf der Hand.
  void _place(int player, KronePlay play) {
    final place = _helpingPlace(player, play);
    if (place == null) return _lay(player, play);
    void prevented() {
      _quelled.add(place.card);
      _jumped.clear();
      // Mit der Jägerin war er gar nicht an der Reihe.
      if (mayJumpIn(player)) return;
      if (situation(player).canPlay(_hands[player])) {
        return _turnTo(player);
      }
      _acted.add(player);
      _events.add(KronePassed(player, automatic: true));
      _advance(player);
    }

    _announce(
      Acting(player, place.card, place.ability, prevented: prevented),
      () => _lay(player, play),
    );
  }

  /// Der aktive Ort von [player], wenn [play] ohne ihn nicht erlaubt wäre.
  Laid? _helpingPlace(int player, KronePlay play) {
    for (final place in _allPlacesOf(player)) {
      if (!_quelled.add(place.card)) continue;
      final needed = !situation(player).allows(play);
      _quelled.remove(place.card);
      if (needed) return place;
    }
    return null;
  }

  /// Legt die Karten von [play], das hier erlaubt sein muss.
  void _lay(int player, KronePlay play) {
    _moves++;
    final beaten = toBeat;
    final now = situation(player).under(play);
    final earlier = {for (final e in _trick) e.player}..remove(player);
    if (_quaking == player) {
      final card =
          play.cards.firstWhere((c) => _own(c) == KroneAbility.aftershock);
      _useUp(card, KroneAbility.aftershock);
      _events.add(KroneFeat(player, KroneAbility.aftershock));
      _quaking = null;
    }
    final cursed = [
      for (final c in play.cards)
        if (_isTreasure(c) ||
            c == _nameless && _own(c) == KroneAbility.pirateTreasure)
          c,
    ];
    final effects = _spendOn(play, now);
    if (play.cards.contains(_nameless)) {
      _onStage = player;
      _unveiled.add(player);
    }
    _keepsDuel.clear();
    _deeds.addAll({for (final (card, ability) in effects) card: ability});
    for (final c in _crowds) {
      if (play.cards.contains(c.card)) c.amount--;
    }
    _crowds.removeWhere((c) => c.amount <= 0);
    _foresee(player, play.cards);
    if (beaten != null && beaten.player != player) {
      (_victims[player] ??= [])
        ..remove(beaten.player)
        ..insert(0, beaten.player);
    }
    _hands[player].removeWhere(play.cards.contains);
    _unstore(play.cards);
    _due.removeAll(play.cards);
    if (!isPlaying(player) &&
        effects.any((e) => e.$2 == KroneAbility.shipRat)) {
      _swimmers.add(player);
    }
    _acted.add(player);
    _played[player] = (_played[player] ?? 0) + 1;
    final played = KronePlayed(
      player,
      List.unmodifiable(play.cards),
      rank: play.rank,
      size: play.size,
      copied: play.copied,
      mimicked: play.mimicked,
      // Nach dem Basilisken sticht in diesem Stich niemand mehr.
      unbeatable: effects.any(
        (e) => e.$2 == KroneAbility.guard || e.$2 == KroneAbility.basilisk,
      ),
    );
    _events.add(played);
    _sacrifice(player, play.cards);
    final mirrors = play.items.length - play.belts;
    for (final (ability, items) in [
      (KroneAbility.magicMirror, play.items.take(mirrors)),
      (KroneAbility.strengthBelt, play.items.skip(mirrors)),
    ]) {
      for (final l in _laid.toList()) {
        final times = items.where((c) => c == l.card).length;
        if (l.ability == ability && times > 0) _useItem(l, times);
      }
    }
    final sense = _laid
        .where(
          (l) => l.card == play.sense && l.ability == KroneAbility.seventhSense,
        )
        .firstOrNull;
    if (sense != null) {
      _useItem(sense);
      _sensed.add(player);
    }
    if (effects.any((e) => e.$2 == KroneAbility.dragon)) _shatter(player);
    _trick.add(played);
    // Der Basilisk kommt nie zurück, und um den Namenlosen wird gewürfelt.
    _table.addAll(play.cards.where((c) => !_isBeyond(c)));
    _seen.addAll([
      for (final c in play.cards)
        // Die Eilbotin zählt erst, wenn sie genutzt wird.
        if (_own(c) case final ability? when ability != KroneAbility.courier)
          ability,
    ]);
    _first([
      if (_stillPlaying > 1) ...[
        () => _pull(player, effects),
        () => _mutiny(player, effects),
        for (final card in play.cards)
          if (now.abilityOf(card) case final ability?
              when ability.use == KroneUse.counts)
            () => _offerLesson(
                  player,
                  card,
                  ability,
                  used: play.used.contains(card),
                ),
        for (final (card, ability) in effects)
          () => _offerLesson(
                player,
                card,
                ability,
                used: _Abilities._done.contains(ability),
                use: () => _perform(played, card, ability),
              ),
        if (beaten != null) ...[
          // Mit dem Nachbeben sticht man vielleicht seine eigenen Karten.
          if (beaten.player != player) ...[
            () => _spring(beaten.player, player),
            () => _stab(player, beaten.player),
            () => _readMind(player, beaten.player),
            () => _conquer(played, beaten),
            () => _toll(player, beaten.player),
          ],
          () => _crash(player, earlier),
        ],
        for (final card in cursed) () => _curse(player, card),
        if (sense != null && sense.uses <= 0)
          () => _trample(player, sense.card),
      ],
      () => _settle(player),
      () => _wallUp(player),
      () => _advance(player),
    ]);
  }

  int get _stillPlaying => [
        for (var p = 0; p < playerCount; p++)
          if (isPlaying(p) || _swimmers.contains(p)) p,
      ].length;

  void _pass(int player) {
    _acted.add(player);
    _quaking = null;
    _events.add(KronePassed(player));
    _first([() => _advance(player)]);
  }

  /// Verbraucht die Fähigkeiten, die schon das Legen nutzt, und liefert die,
  /// die danach wirken. Vor dem Zug war es [now].
  List<(Card, KroneAbility)> _spendOn(KronePlay play, KroneSituation now) {
    final effects = <(Card, KroneAbility)>[];
    // Neben dem Basilisken wirkt keine andere Fähigkeit.
    if (play.cards
            .where((c) => now.abilityOf(c) == KroneAbility.basilisk)
            .firstOrNull
        case final card?) {
      return [(card, KroneAbility.basilisk)];
    }
    for (final card in play.used) {
      final own = _own(card);
      if (own == KroneAbility.necromancer) {
        if (_forNecromancer()) _spent.add(card);
      } else if (own != KroneAbility.doppelganger) {
        _spent.add(card);
      }
      _note(card);
      final used = switch (own) {
        KroneAbility.shifter when play.copied != null => _own(play.copied!),
        KroneAbility.doppelganger when play.mimicked != null =>
          kroneAbilityOf(play.mimicked!),
        _ => own,
      };
      if (used == KroneAbility.giant) _retireGiant();
    }
    for (final card in play.cards) {
      var ability = now.abilityOf(card);
      // Kommen sie zurück, sind sie Karten wie jede andere.
      if (kronePurelyNegative(card) && ability?.use == KroneUse.held ||
          _isTreasure(card)) {
        _spent.add(card);
      }
      if (ability == KroneAbility.shifter) {
        if (play.copied == null) continue;
        _spent.add(card);
        ability = _own(play.copied!);
      } else if (ability == KroneAbility.doppelganger) {
        ability = play.mimicked == null ? null : kroneAbilityOf(play.mimicked!);
      }
      for (final one in _learned[card] ?? [if (ability != null) ability]) {
        if (ability != null && one.use == KroneUse.acts) {
          effects.add((card, one));
        }
      }
    }
    return effects;
  }

  /// Zählt eine Nutzung des Totenbeschwörers. Ob es die letzte war.
  bool _forNecromancer() => ++_necromancerUses >= 2;

  /// Merkt sich für den Doppelgänger, dass die Fähigkeit von [card] genutzt
  /// wurde, bei geborgten die [ability].
  void _note(Card card, [KroneAbility? ability]) {
    ability ??= _own(card);
    var original = card;
    if (kroneAbilityOf(card) != ability) {
      // Von einer anderen Karte geborgt.
      original = kroneDeck.firstWhere((c) => kroneAbilityOf(c) == ability);
    }
    if (kroneAbilityOf(original) == KroneAbility.doppelganger) return;
    if (_lastUsedIn != _moves) {
      _lastUsed.clear();
      _lastUsedIn = _moves;
    }
    if (!_lastUsed.any((c) => kroneAbilityOf(c) == kroneAbilityOf(original))) {
      _lastUsed.add(original);
    }
  }

  /// Wer seine letzte Karte los ist, ist fertig, außer er ist noch gesperrt.
  /// Bei mehreren zugleich geht es ab [from] reihum.
  void _settle(int from) {
    for (final p in [from, ..._after(from)]) {
      if (isPlaying(p) ||
          hasFinished(p) ||
          _waiting.contains(p) ||
          _swimmers.contains(p)) {
        continue;
      }
      _effects.removeWhere((e) => e.jailed && e.owner == p);
      if (_puppet?.owner == p) _puppet = null;
      _weights.removeWhere((w) => w.owner == p);
      _loans.where((l) => l.player == p).toList().forEach(_repay);
      _prophecies.removeWhere((o) => o.owner == p);
      for (final l in _laid.toList()) {
        if (l.player != p ||
            !const {KroneAbility.stringPuller, KroneAbility.mutineer}
                .contains(l.ability)) {
          continue;
        }
        _laid.remove(l);
        _events.add(KroneGone(p, l.card));
      }
      _waiting.add(p);
    }
    _release();
    if (_stillPlaying > 1) return;
    // Nur noch einer hat Karten. Wer am kürzesten gesperrt ist, kommt zuerst.
    int until(int p) => _effects
        .where((e) => e.target == p && e.mark == KroneMark.locked)
        .fold(0, (most, e) => max(most, e.until));
    final last = _waiting.toList();
    final order = {for (final (i, p) in last.indexed) p: i};
    last.sort((a, b) {
      final byTime = until(a).compareTo(until(b));
      return byTime != 0 ? byTime : order[a]!.compareTo(order[b]!);
    });
    _waiting.clear();
    last.forEach(_finish);
    for (var p = 0; p < playerCount; p++) {
      if (!hasFinished(p)) _finish(p);
    }
  }

  /// Wessen Sperre abgelaufen ist, der hat seinen Platz sicher.
  void _release() {
    for (final p in _waiting.toList()) {
      final locked = _effects.any(
        (e) => e.target == p && e.mark == KroneMark.locked && e.until > _time,
      );
      if (locked) continue;
      _waiting.remove(p);
      _finish(p);
    }
  }

  void _finish(int player) {
    _events.add(KroneFinished(player, _finishOrder.length));
    _finishOrder.add(player);
  }

  /// Nach einem Zug von [player]: Der Nächste, der im Stich noch nicht dran
  /// war, oder das Ende des Stichs. Wer nicht stechen kann, passt von selbst.
  void _advance(int player) {
    for (final next in _after(player)) {
      if (!isPlaying(next) || hasActed(next)) continue;
      if (_offerDog(next, () => _advance(player))) return;
      final resting = _isResting(next);
      if (!resting && situation(next).canPlay(_hands[next])) {
        _turnTo(next);
        return;
      }
      _acted.add(next);
      if (_skipped.contains(next)) continue;
      _events.add(
        resting || _isLocked(next)
            ? KroneSatOut(next, resting: resting)
            : KronePassed(next, automatic: true),
      );
    }
    // Der Geheimrat hat dem Einzigen, der anspielen konnte, die Karten
    // zurückgegeben.
    if (_trick.isEmpty) return _skipTrick(player);
    _wrapUp();
  }

  /// Alle waren dran. Manche können jetzt noch einmal.
  void _wrapUp() {
    if (_offerQuake()) return;
    if (_offerDuel()) return;
    if (_offerShoes()) return;
    _finishTrick();
  }

  void _finishTrick() {
    // Die Diebin hat Vorrang vor dem Wiedergänger, der Hehler kommt zuletzt.
    // Orte liegen da schon: Niemand kann sie aus dem Stich nehmen.
    // Der Seebär bleibt wie die Schwarzmagierin, bevor jemand verteilt.
    int order(Claim c) => switch (c.ability) {
          final a when a.isPlace => a.index - 2000,
          KroneAbility.shipRat => -1000,
          KroneAbility.seaDog => KroneAbility.darkMage.index,
          final a => a.index,
        };
    _first([
      _fulfill,
      _loseGhost,
      () {
        _claims.sort((a, b) => order(a).compareTo(order(b)));
        _endTrick();
      },
    ]);
  }

  /// Wer im Stich gelegt hat und Flügelschuhe besitzt, kann ihn sich damit
  /// holen, egal wer gestochen hat. Ob jemand gefragt wird.
  bool _offerShoes() {
    for (final p in _after(_trickWinner)) {
      if (!isPlaying(p) || _keepsShoes.contains(p)) continue;
      if (!_trick.any((play) => play.player == p)) continue;
      final shoes = _ready(p, KroneAbility.wingedShoes).firstOrNull;
      if (shoes == null) continue;
      _ask(
        KroneQuestion(
          _decider(p),
          KroneAsk.option,
          KroneAbility.wingedShoes,
          on: p,
          options: const [
            [1],
          ],
        ),
        (choices) {
          if (choices.isEmpty) {
            _keepsShoes.add(p);
          } else {
            _useItem(shoes);
            _shoesWinner = p;
            // Der Stich gehört jetzt jemand anderem: Das ist eine neue Frage.
            _keepsShoes.clear();
          }
          if (!_offerShoes()) _finishTrick();
        },
      );
      return true;
    }
    return false;
  }

  /// Fragt der Reihe nach, wer Karten zurücknimmt, und räumt dann ab.
  void _endTrick() {
    if (_claims.isNotEmpty) {
      final claim = _claims.removeAt(0);
      _first([() => _redeem(claim), _endTrick]);
      return;
    }
    if (_swimmers.isNotEmpty) {
      _swimmers.clear();
      _first([() => _settle(_trickWinner), _endTrick]);
      return;
    }
    // An der Poststation gibt es, was die anderen übrig lassen.
    if (_offerMail()) return;
    _collected = null;
    final last = _trickWinner;
    _events.add(KroneTrickWon(last));
    _count(last);
    final beaten = {
      for (final e in _trick.takeWhile(
        (e) => !identical(e, _trick.lastWhere((o) => o.player == last)),
      ))
        if (e.player != last) e.player,
    }.length;
    for (var p = 0; p < playerCount; p++) {
      if (isPlaying(p) && _isLocked(p)) (_missed[p] ??= []).addAll(_table);
    }
    _lastPlays.addAll(_trick);
    if (_side == null) _mainPlays.addAll(_trick);
    _trick.clear();
    _pile.addAll(_table);
    _table.clear();
    _deeds.clear();
    _sensed.clear();
    _tolled.clear();
    _keepsDuel.clear();
    _acted.clear();
    _skipped.clear();
    _quelled.clear();
    _keepsShoes.clear();
    _shoesWinner = null;
    _quaked = false;
    _forced = null;
    _traps.removeWhere((t) => !isPlaying(t.owner));
    _abandon();
    // Nach einer Nebenrunde zählt, wer den eigentlichen Stich gewonnen hat.
    final winner = _side == null ? last : _winner;
    final prizes = [
      _fulfill,
      _passMask,
      if (_side == null) () => _doom(winner),
      () => _offerVein(last, beaten),
    ];
    if (_side == null && _openSide(winner)) return _first(prizes);
    _side = null;
    _switched.clear();
    _stowed.clear();
    _fed.clear();
    _first([
      ...prizes,
      _tick,
      () {
        final order = [winner, ..._after(winner)];
        _interlude(order, 0, first: true, quiet: 0);
      },
      () => _closeRound(winner),
    ]);
  }

  /// Die Runde aus Stich und Zwischenrunde ist um.
  void _closeRound(int winner) {
    var next = winner;
    _first([
      for (final p in [winner, ..._after(winner)])
        () => _offerLift(p, () => next = _winnerWithout(p, winner)),
      _passKlabauter,
      _tick,
      () {
        final usurper = _usurper;
        _usurper = null;
        final leads = usurper != null &&
            isPlaying(usurper) &&
            !_isLocked(usurper) &&
            !_isResting(usurper);
        _openTrick(leads ? usurper : next);
      },
    ]);
  }

  void _passKlabauter() {
    final holder = _handsOn;
    _handsOn = null;
    if (holder == null) return;
    final klabauter = _hands[holder].where(_isKlabauter).firstOrNull;
    final heirs = _klabauterHeirs(holder);
    if (klabauter == null || heirs.isEmpty) return;
    _ask(
      KroneQuestion(
        _decider(holder),
        KroneAsk.player,
        KroneAbility.klabauter,
        on: holder,
        players: heirs,
        optional: false,
      ),
      (choices) {
        final heir = heirs[choices.single];
        _move([klabauter], holder, heir);
        _klabauterFrom = holder;
        _events.add(
          KroneHanded(holder, heir, 1, [klabauter], KroneAbility.klabauter),
        );
        _first([() => _settle(holder)]);
      },
    );
  }

  /// Eine halbe Runde vergeht.
  void _tick() {
    _time++;
    for (final MapEntry(key: card, value: at) in _rising.entries.toList()) {
      if (at > _time) continue;
      _rising.remove(card);
      _risen.add(card);
      _events.add(KroneRisen(card));
      for (final hand in _hands) {
        hand.sort(_byRank);
      }
    }
    _effects.removeWhere((e) {
      if (e.until > _time) return false;
      // Mit dem Schutz ist auch die Galionsfigur fort.
      if (e.mark == KroneMark.shielded) {
        _laid.removeWhere(
          (l) => l.card == e.source && l.ability == KroneAbility.figurehead,
        );
        _events.add(KroneGone(e.target, e.source));
      }
      // Seine Runden sind um.
      if (e.mark == KroneMark.conjuring && _isLaid(e.source)) {
        _laid.removeWhere((l) => l.card == e.source);
        _events.add(KroneGone(e.target, e.source));
      }
      if (e.mark == KroneMark.shackled) _due.add(e.card!);
      return true;
    });
    _loans.where((l) => l.until <= _time).toList().forEach(_repay);
    _first([
      for (final frost in _frosts.toList())
        if (frost.until <= _time) () => _freeze(frost),
      _release,
    ]);
  }

  /// Die Zwischenrunde: Ab dem Gewinner darf jeder reihum eine Fähigkeit
  /// nutzen, bis [quiet] zeigt, dass niemand mehr will. Fordern darf nur, wer
  /// als Erster dran ist.
  void _interlude(
    List<int> order,
    int at, {
    required bool first,
    required int quiet,
  }) {
    if (quiet >= order.length) return;
    final p = order[at % order.length];
    final locked = _isLocked(p);
    void next({required bool used}) => _interlude(
          order,
          at + 1,
          first: first && locked,
          quiet: used ? 0 : quiet + 1,
        );
    // Auch wer für den Klabautermann aussetzt, darf nichts tun.
    if (!isPlaying(p) || _handsOn == p) {
      return _interlude(order, at + 1, first: first, quiet: quiet + 1);
    }
    final puppet = _puppetOf(p);
    final cards = puppet?.acted ?? false
        ? const <(Card, KroneAbility)>[]
        : locked
            // Gesperrt darf man noch an seine Orte.
            ? _places(p)
            : _interludeCards(p, first: first);
    if (cards.isEmpty) return next(used: false);
    puppet?.acted = true;
    _moves++;
    var used = false;
    void done() => used = true;
    _first([
      () {
        if (cards.length == 1) {
          return _actBetween(p, cards.single.$1, cards.single.$2, done);
        }
        _ask(
          KroneQuestion(
            _decider(p),
            KroneAsk.cards,
            null,
            on: p,
            cards: [for (final (c, _) in cards) c],
            single: {for (final (c, _) in cards) c},
            options: [
              for (final (_, ability) in cards) [ability.index],
            ],
          ),
          (choices) {
            if (choices.isEmpty) return;
            final (card, ability) = cards[choices.single];
            _actBetween(p, card, ability, done, chosen: true);
          },
        );
      },
      () {
        _acting = null;
        next(used: used);
      },
    ]);
  }

  void _necromancerLeaves(Iterable<Card> cards) {
    if (cards.any((c) => _own(c) == KroneAbility.necromancer)) {
      _necromancerClaims = false;
    }
  }

  int _byRank(Card a, Card b) {
    int height(Card c) => (_risen.contains(c) ? Rank.joker : c.rank).index;
    final byRank = height(a).compareTo(height(b));
    return byRank != 0 ? byRank : a.compareTo(b);
  }

  Rank _rankOf(Card card) => _risen.contains(card) ? Rank.joker : card.rank;

  void _move(List<Card> cards, int from, int to) {
    _record(cards, from, to);
    if (_begun) _necromancerLeaves(cards);
    _hands[from].removeWhere(cards.contains);
    _unstore(cards);
    _due.removeAll(cards);
    _hands[to] = [..._hands[to], ...cards]..sort(_byRank);
  }
}
