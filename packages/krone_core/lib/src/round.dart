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
        _random = random {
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

  final List<List<Card>> _hands;
  final Random _random;
  final List<KroneEvent> _events = [];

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

  /// Wen die Jägerin im laufenden Stich übersprungen hat.
  final Set<int> _skipped = {};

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
  List<int> get seating => List.unmodifiable(_seating);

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
  Set<Card> get spent => {..._spent, ..._stripped.keys};

  /// Vampirinnen, die schon Joker sind.
  Set<Card> get risen => Set.unmodifiable(_risen);

  /// Karten, deren Fähigkeit der Doppelgänger gerade hat.
  List<Card> get lastUsed => List.unmodifiable(_lastUsed);

  /// Karten, die offen vor [player] liegen.
  List<Card> laidBy(int player) => [
        for (final l in _laid)
          if (l.player == player) l.card,
        ..._hands[player].where(_isKlabauter),
      ];

  /// So viele Stiche muss [player] noch aussetzen.
  int lockedFor(int player) => _longest(player, KroneMark.locked);

  int _longest(int player, KroneMark mark) => _effects
      .where((e) => e.target == player && e.mark == mark)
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
            if (mark != KroneMark.banned)
              if (_longest(p, mark) case final left when left > 0)
                KroneStatus(p, mark, left, _strongest(p, mark)),
      ];

  /// Wie oft [player] unter [effect] noch in einem Stich an der Reihe wäre.
  int _tricksLeft(int player, Effect effect) {
    var left = 0;
    for (var t = max(effect.from, _time); t < effect.until; t++) {
      if (t.isEven && !(t == _time && _acted.contains(player))) left++;
    }
    return left;
  }

  bool _has(int player, KroneMark mark) => _effects.any(
        (e) => e.target == player && e.mark == mark && e.activeAt(_time),
      );

  /// Von mehreren Erhöhungen zählt nur die stärkste, ebenso beim Erniedrigen.
  int _strongest(int player, KroneMark mark) => _effects
      .where((e) => e.target == player && e.mark == mark && e.until > _time)
      .fold(0, (most, e) => max(most, e.amount));

  int _amount(int player, KroneMark mark) => _effects
      .where((e) => e.target == player && e.mark == mark && e.activeAt(_time))
      .fold(0, (most, e) => max(most, e.amount));

  bool _isShielded(int player) => _has(player, KroneMark.shielded);

  bool _isLocked(int player) =>
      _has(player, KroneMark.locked) && !_isShielded(player);

  /// Um so viel sind die Karten von [player] gerade höher.
  int _shift(int player) {
    if (_isShielded(player)) return _amount(player, KroneMark.raised);
    final plagued =
        !_has(player, KroneMark.immune) && _hands[player].any(_isKlabauter);
    return _amount(player, KroneMark.raised) -
        max(_amount(player, KroneMark.lowered), plagued ? 1 : 0);
  }

  /// Was [player] gerade legen darf.
  KroneSituation situation(int player) => KroneSituation(
        toBeat: toBeat,
        spent: spent,
        bans: [
          if (!_isShielded(player))
            for (final e in _effects)
              if (e.target == player &&
                  e.mark == KroneMark.banned &&
                  e.activeAt(_time))
                e.card!,
          ...kroneStuck(_hands[player], _spent),
        ],
        copyable: kroneCopyable(_events),
        lastUsed: _lastUsed,
        risen: _risen,
        shift: _shift(player),
        dragonOnly: _isLocked(player) || _skipped.contains(player),
        silenced: _has(player, KroneMark.silenced) && !_isShielded(player),
        mustBeat: _forced != null &&
            _forced!.$1 != player &&
            toBeat != null &&
            !_isShielded(player),
      );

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
    final (_, to) = _almsDue.removeAt(0);
    _move(cards, player, to);
    _events.add(KroneAlms(player, to, cards.length, cards));
    _nextAlms();
    _run();
  }

  void play(int player, KronePlay play) {
    _checkPlaying(player);
    if (!play.cards.every(_hands[player].contains)) {
      throw IllegalMoveException('Karte ist nicht auf der Hand');
    }
    final reading = situation(player).find(play);
    if (reading == null) {
      throw IllegalMoveException('$play darf hier nicht gelegt werden');
    }
    _lay(player, reading);
    _run();
  }

  void pass(int player) {
    _checkPlaying(player);
    if (toBeat == null) {
      throw IllegalMoveException('Beim Ausspielen kann man nicht passen');
    }
    if (situation(player).mustBeat) {
      throw IllegalMoveException('Wer stechen kann, muss');
    }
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
    _open = null;
    if (choices.isEmpty && question.ask != KroneAsk.play) {
      _events.add(KroneDeclined(player));
    }
    carryOut(choices);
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

  /// Bestimmt, wer anspielt: wer die Startkarte hat, sonst der höchste Wurf.
  void _begin() {
    _begun = true;
    for (final (player, hand) in _hands.indexed) {
      final card = hand.where(isStartCard).firstOrNull;
      if (card == null) continue;
      hand.remove(card);
      _events.add(KroneStartCard(player, card));
      _showKlabauter();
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
    _showKlabauter();
    _openTrick(rolling.single);
  }

  void _showKlabauter() {
    for (final (player, hand) in _hands.indexed) {
      final klabauter = hand.where(kroneLiesOpen).firstOrNull;
      if (klabauter != null) _events.add(KroneLaid(player, klabauter));
    }
  }

  /// Alle außer [player] in der Reihenfolge, in der sie nach ihm dran sind.
  List<int> _after(int player) {
    final at = _seating.indexOf(player);
    return [
      for (var i = 1; i < playerCount; i++) _seating[(at + i) % playerCount],
    ];
  }

  /// Wer von ihnen noch Karten hat.
  List<int> _rivals(int player) => _after(player).where(isPlaying).toList();

  /// Ein neuer Stich: Es spielt [winner] an oder links von ihm der Erste, der
  /// kann. Vorher kann jemand den Klabautermann loswerden wollen.
  void _openTrick(int winner) {
    if (_puppet case final puppet?) {
      puppet.acted = false;
      if (--puppet.tricks <= 0) _puppet = null;
    }
    _first([_offerKlabauter, () => _lead(winner)]);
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

  void _lead(int winner) {
    for (final p in [winner, ..._after(winner)]) {
      if (!isPlaying(p) || _isLocked(p) || _isResting(p)) continue;
      if (situation(p).plays(_hands[p]).isEmpty) continue;
      _turnTo(p);
      return;
    }
    _events.add(const KroneIdle());
    _first([_tick, () => _closeRound(winner)]);
  }

  /// [player] ist am Zug, oder die Sirene für ihn.
  void _turnTo(int player) {
    if (_puppet case final puppet? when puppet.target == player) {
      _playFor(puppet);
    } else {
      _toMove = player;
    }
  }

  /// Legt die Karten von [play], das hier erlaubt sein muss.
  void _lay(int player, KronePlay play) {
    _moves++;
    final effects = _spendOn(play);
    _hands[player].removeWhere(play.cards.contains);
    _acted.add(player);
    final played = KronePlayed(
      player,
      List.unmodifiable(play.cards),
      rank: play.rank,
      size: play.size,
      copied: play.copied,
      mimicked: play.mimicked,
      unbeatable: effects.any((e) => e.$2 == KroneAbility.guard),
    );
    _events.add(played);
    if (effects.any((e) => e.$2 == KroneAbility.dragon)) _shatter(player);
    _trick.add(played);
    _table.addAll(play.cards);
    _first([
      if (_stillPlaying > 1)
        for (final (card, ability) in effects)
          () => _act(played, card, ability),
      () => _settle(player),
      () => _advance(player),
    ]);
  }

  int get _stillPlaying => _hands.where((h) => h.isNotEmpty).length;

  void _pass(int player) {
    _acted.add(player);
    _events.add(KronePassed(player));
    _first([() => _advance(player)]);
  }

  /// Verbraucht die Fähigkeiten, die schon das Legen nutzt, und liefert die,
  /// die danach wirken.
  List<(Card, KroneAbility)> _spendOn(KronePlay play) {
    final effects = <(Card, KroneAbility)>[];
    for (final card in play.used) {
      final own = kroneAbilityOf(card);
      if (own == KroneAbility.necromancer) {
        if (_forNecromancer()) _spent.add(card);
      } else if (own != KroneAbility.doppelganger) {
        _spent.add(card);
      }
      _note(card);
    }
    final gone = spent;
    for (final card in play.cards) {
      // Kommt der Klabautermann zurück, ist er eine Karte wie jede andere.
      if (kroneLiesOpen(card)) _spent.add(card);
      var ability = gone.contains(card) ? null : kroneAbilityOf(card);
      if (ability == KroneAbility.shifter) {
        if (play.copied == null) continue;
        _spent.add(card);
        ability = kroneAbilityOf(play.copied!);
      } else if (ability == KroneAbility.doppelganger) {
        ability = play.mimicked == null ? null : kroneAbilityOf(play.mimicked!);
      }
      if (ability?.use == KroneUse.acts) effects.add((card, ability!));
    }
    return effects;
  }

  /// Zählt eine Nutzung des Totenbeschwörers. Ob es die letzte war.
  bool _forNecromancer() => ++_necromancerUses >= 2;

  /// Merkt sich für den Doppelgänger, dass die Fähigkeit von [card] genutzt
  /// wurde, bei geborgten die [ability].
  void _note(Card card, [KroneAbility? ability]) {
    var original = card;
    if (ability != null && kroneAbilityOf(card) != ability) {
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
      if (isPlaying(p) || hasFinished(p) || _waiting.contains(p)) continue;
      _effects.removeWhere((e) => e.jailed && e.owner == p);
      if (_puppet?.owner == p) _puppet = null;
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
      if (isPlaying(p)) _finish(p);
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
      final resting = _isResting(next);
      if (!resting && situation(next).plays(_hands[next]).isNotEmpty) {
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
    // Die Diebin hat Vorrang vor dem Wiedergänger.
    _claims.sort((a, b) => a.ability.index.compareTo(b.ability.index));
    _endTrick();
  }

  /// Fragt der Reihe nach, wer Karten zurücknimmt, und räumt dann ab.
  void _endTrick() {
    if (_claims.isNotEmpty) {
      final claim = _claims.removeAt(0);
      _first([() => _redeem(claim), _endTrick]);
      return;
    }
    final winner = _trick.last.player;
    _events.add(KroneTrickWon(winner));
    _trick.clear();
    _table.clear();
    _acted.clear();
    _skipped.clear();
    _forced = null;
    _first([
      _tick,
      () {
        final order = [winner, ..._after(winner)];
        _interlude(order, 0, first: true, quiet: 0);
      },
      () => _closeRound(winner),
    ]);
  }

  /// Die Runde aus Stich und Zwischenrunde ist um.
  void _closeRound(int winner) => _first([
        _passKlabauter,
        _tick,
        () => _openTrick(winner),
      ]);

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
        _laid.removeWhere((l) => l.card == e.source);
        _events.add(KroneGone(e.target, e.source));
      }
      return true;
    });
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
    void next({required bool used}) => _interlude(
          order,
          at + 1,
          first: false,
          quiet: used ? 0 : quiet + 1,
        );
    // Auch wer für den Klabautermann aussetzt, darf nichts tun.
    if (!isPlaying(p) || _isLocked(p) || _handsOn == p) {
      return _interlude(order, at + 1, first: first, quiet: quiet + 1);
    }
    final puppet = _puppet?.target == p ? _puppet : null;
    final cards = puppet?.acted ?? false
        ? const <(Card, KroneAbility)>[]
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
            _actBetween(p, card, ability, done);
          },
        );
      },
      () => next(used: used),
    ]);
  }

  void _necromancerLeaves(Iterable<Card> cards) {
    if (cards.any((c) => kroneAbilityOf(c) == KroneAbility.necromancer)) {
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
    if (_begun) _necromancerLeaves(cards);
    _hands[from].removeWhere(cards.contains);
    _hands[to] = [..._hands[to], ...cards]..sort(_byRank);
  }
}
