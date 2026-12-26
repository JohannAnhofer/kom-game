import 'dart:math';

import 'package:card_core/card_core.dart';

import 'abilities.dart';
import 'dice.dart';
import 'events.dart';
import 'moves.dart';
import 'question.dart';
import 'rules.dart';
import 'situation.dart';

/// Eine Runde: Tribut und Almosen, die Frage, wer beginnt, und Stiche, bis nur
/// noch einer Karten hat.
///
/// Die Zeit zählt in halben Runden: Gerade ist ein Stich, ungerade die
/// Zwischenrunde danach. Eine Sperre von n Runden trifft einen Spieler n-mal in
/// einem Stich und n-mal in einer Zwischenrunde, ab dem nächsten Mal, wo er
/// dran wäre.
///
/// Plätze sind 0..n-1 im Uhrzeigersinn; „links“ ist der nächste Index.
class KroneRound {
  /// [lastFinishOrder] ist die Platzierung der vorigen Runde; ohne sie gibt es
  /// weder Tribut noch Almosen.
  KroneRound({
    required List<List<Card>> hands,
    required List<int>? lastFinishOrder,
    required Random random,
  })  : _hands = [for (final h in hands) sortedCards(h)],
        _random = random {
    if (lastFinishOrder case final order?) {
      final [king, prince, ..., jester, outcast] = order;
      _payTribute(from: outcast, to: king, count: 2);
      _payTribute(from: jester, to: prince, count: 1);
      _proceed(() {
        _almsDue.addAll([(king, outcast), (prince, jester)]);
        _toMove = king;
      });
    } else {
      _begin();
    }
  }

  final List<List<Card>> _hands;
  final Random _random;
  final List<KroneEvent> _events = [];

  /// Offene Almosen: Wer gibt wem?
  final List<(int, int)> _almsDue = [];

  late int _toMove;

  /// Wer im laufenden Stich schon dran war.
  final Set<int> _acted = {};
  final List<int> _finishOrder = [];

  /// Halbe Runden seit Beginn, siehe oben.
  int _time = 0;
  final List<_Lock> _locks = [];
  final List<_Ban> _bans = [];

  /// Wen die Jägerin im laufenden Stich übersprungen hat.
  final Set<int> _skipped = {};

  /// Karten, deren Fähigkeit verbraucht ist.
  final Set<Card> _spent = {};

  /// Die Züge des laufenden Stichs und was davon noch auf dem Tisch liegt.
  final List<KronePlayed> _trick = [];
  final List<Card> _table = [];

  /// Wer am Ende des Stichs Karten zurücknehmen darf.
  final List<_Claim> _claims = [];

  /// Offene Fragen und was die Antwort bewirkt.
  final List<(KroneQuestion, void Function(List<int> choices))> _questions = [];

  /// Geht weiter, sobald keine Frage mehr offen ist.
  late void Function() _resume;

  int get playerCount => _hands.length;

  /// Wer am Zug ist; `null`, wenn die Runde vorbei ist.
  int? get toMove => isOver ? null : _toMove;

  /// Wer gerade Almosen geben muss.
  bool get awaitsAlms => _almsDue.isNotEmpty;

  /// Die zu stechenden Karten; `null`, wenn neu angespielt wird.
  KronePlayed? get toBeat => kroneToBeat(_events);

  List<Card> hand(int player) => List.unmodifiable(_hands[player]);

  bool hasActed(int player) => _acted.contains(player);

  bool hasFinished(int player) => _finishOrder.contains(player);

  /// Wer in welcher Reihenfolge fertig wurde. Vollständig, sobald [isOver].
  List<int> get finishOrder => List.unmodifiable(_finishOrder);

  List<KroneEvent> get events => List.unmodifiable(_events);

  bool get isOver => _finishOrder.length == playerCount;

  /// König oder Prinz geben alle Karten der Höhe [rank] her.
  void giveAlms(int player, Rank rank) {
    _checkTurn(player);
    if (!awaitsAlms) throw IllegalMoveException('Es gibt keine Almosen');
    final cards = _hands[player].where((c) => c.rank == rank).toList();
    if (cards.isEmpty) {
      throw IllegalMoveException('Keine Karte dieser Höhe auf der Hand');
    }
    final (_, to) = _almsDue.removeAt(0);
    _move(cards, player, to);
    _events.add(KroneAlms(player, to, cards.length, cards));
    if (awaitsAlms) {
      _toMove = _almsDue.first.$1;
    } else {
      _begin();
    }
  }

  /// Die offene Entscheidung, meist über eine Fähigkeit.
  KroneQuestion? get question => _questions.firstOrNull?.$1;

  /// Karten, deren Fähigkeit verbraucht ist.
  Set<Card> get spent => Set.unmodifiable(_spent);

  /// So viele Stiche muss [player] noch aussetzen.
  int lockedFor(int player) => _locks
      .where((l) => l.target == player)
      .fold(0, (most, l) => max(most, _tricksLeft(player, l.from, l.until)));

  /// Karten, die [player] nicht legen darf, und für wie viele Stiche noch.
  Map<Card, int> bansFor(int player) {
    final result = <Card, int>{};
    for (final b in _bans) {
      final left = _tricksLeft(player, b.from(player), b.until(player));
      if (left > (result[b.card] ?? 0)) result[b.card] = left;
    }
    return result;
  }

  /// Wie oft [player] zwischen [from] und [until] noch in einem Stich an der
  /// Reihe wäre.
  int _tricksLeft(int player, int from, int until) {
    var left = 0;
    for (var t = max(from, _time); t < until; t++) {
      if (t.isEven && !(t == _time && _acted.contains(player))) left++;
    }
    return left;
  }

  bool _isLocked(int player) => _locks.any(
        (l) => l.target == player && l.from <= _time && _time < l.until,
      );

  /// Was [player] gerade legen darf.
  KroneSituation situation(int player) => KroneSituation(
        toBeat: toBeat,
        spent: spent,
        bans: [
          for (final b in _bans)
            if (b.from(player) <= _time && _time < b.until(player)) b.card,
        ],
        copyable: kroneCopyable(_events),
        dragonOnly: _isLocked(player) || _skipped.contains(player),
      );

  void play(int player, KronePlay play) {
    _checkPlaying(player);
    if (!play.cards.every(_hands[player].contains)) {
      throw IllegalMoveException('Karte ist nicht auf der Hand');
    }
    if (!situation(player).allows(play)) {
      throw IllegalMoveException('$play darf hier nicht gelegt werden');
    }
    final effects = _spendOn(play);
    _hands[player].removeWhere(play.cards.contains);
    _acted.add(player);
    final played = KronePlayed(
      player,
      List.unmodifiable(play.cards),
      rank: play.rank,
      size: play.size,
      copied: play.copied,
      unbeatable: effects.any((e) => e.$2 == KroneAbility.guard),
    );
    _events.add(played);
    if (effects.any((e) => e.$2 == KroneAbility.dragon)) _shatter(player);
    _trick.add(played);
    _table.addAll(play.cards);
    if (_hands[player].isEmpty) {
      _finish(player);
      if (_finishOrder.length == playerCount - 1) {
        _finish(_nextWithCards(player));
        return;
      }
    }
    for (final (card, ability) in effects) {
      switch (ability) {
        case KroneAbility.thief || KroneAbility.revenant:
          _claims.add(_Claim(ability, card, played));
        case KroneAbility.huntress || KroneAbility.jailer || KroneAbility.judge:
          if (_ask(player, ability) case final question?) {
            _enqueue(question, card);
          }
        default:
      }
    }
    _proceed(() => _advance(player));
  }

  void pass(int player) {
    _checkPlaying(player);
    if (toBeat == null) {
      throw IllegalMoveException('Beim Ausspielen kann man nicht passen');
    }
    _acted.add(player);
    _events.add(KronePassed(player));
    _advance(player);
  }

  /// Beantwortet die offene Frage, siehe [KroneAnswer].
  void answer(int player, List<int> choices) {
    _checkTurn(player);
    final question = this.question;
    if (question == null) throw IllegalMoveException('Es gibt keine Frage');
    if (!question.allows(choices)) {
      throw IllegalMoveException('$choices steht nicht zur Wahl');
    }
    final (_, carryOut) = _questions.removeAt(0);
    if (choices.isEmpty) {
      _events.add(KroneDeclined(player));
    } else {
      carryOut(choices);
    }
    _proceed(_resume);
  }

  /// Reiht die [question] zur Fähigkeit von [card] ein.
  void _enqueue(KroneQuestion question, Card card) => _questions
      .add((question, (List<int> choices) => _use(question, card, choices)));

  /// Stellt die nächste offene Frage oder macht mit [then] weiter.
  void _proceed(void Function() then) {
    _resume = then;
    if (question case final question?) {
      _toMove = question.player;
    } else {
      then();
    }
  }

  /// Verbraucht die Fähigkeiten, die schon das Legen nutzt, und liefert die,
  /// die danach wirken.
  List<(Card, KroneAbility)> _spendOn(KronePlay play) {
    final effects = <(Card, KroneAbility)>[];
    final goblins = <Card>[];
    for (final card in play.cards) {
      var ability = _spent.contains(card) ? null : kroneAbilityOf(card);
      if (ability == KroneAbility.shifter) {
        if (play.copied == null) continue;
        _spent.add(card);
        ability = kroneAbilityOf(play.copied!);
      }
      switch (ability) {
        case null || KroneAbility.shifter || KroneAbility.collector:
          break;
        case KroneAbility.goblin:
          goblins.add(card);
        case KroneAbility.juggler:
          if (play.rank != card.rank) _spent.add(card);
        case KroneAbility.giant:
          if (play.size > play.cards.length) _spent.add(card);
        case KroneAbility.guard || KroneAbility.dragon:
          _spent.add(card);
          effects.add((card, ability));
        case KroneAbility.huntress ||
              KroneAbility.thief ||
              KroneAbility.judge ||
              KroneAbility.revenant ||
              KroneAbility.jailer:
          effects.add((card, ability));
      }
    }
    if (play.rank == Rank.jack) {
      _spent.addAll(goblins.take(play.size - play.cards.length));
    }
    return effects;
  }

  /// Der Drache von [player] beendet, was die anderen in diesem Stich bewirkt
  /// haben.
  void _shatter(int player) {
    final before = _locks.length + _bans.length + _claims.length;
    _locks.removeWhere((l) => l.owner != player && l.start == _time);
    _bans.removeWhere((b) => b.owner != player && b.start == _time);
    _claims.removeWhere((c) => c.owner != player);
    final after = _locks.length + _bans.length + _claims.length;
    if (after < before || _skipped.isNotEmpty) {
      _events.add(KroneShattered(player));
    }
    _skipped.clear();
  }

  /// Die Frage zu [ability]; `null`, wenn es nichts zu wählen gibt.
  KroneQuestion? _ask(int player, KroneAbility ability) {
    final others = [
      for (var i = 1; i < playerCount; i++)
        if ((player + i) % playerCount case final p when !hasFinished(p)) p,
    ];
    switch (ability) {
      case KroneAbility.huntress:
        final next = [
          for (final p in others)
            if (!hasActed(p) && !_skipped.contains(p)) p,
        ];
        return next.isEmpty
            ? null
            : KroneQuestion.players(player, ability, next);
      case KroneAbility.jailer:
        // Ohne Karten auf der Hand endet die Wirkung sofort.
        return hasFinished(player)
            ? null
            : KroneQuestion.players(player, ability, others);
      case KroneAbility.judge:
        final cards = <Card>[];
        for (final c in sortedCards(_hands.expand((h) => h))) {
          if (!cards.any((other) => kroneSameCard(other, c))) cards.add(c);
        }
        // Nicht verraten, aus welchem Pack die Zahl ist.
        final open = [
          for (final c in cards)
            kroneDeck.firstWhere((other) => kroneSameCard(other, c)),
        ];
        return KroneQuestion.cards(
          player,
          ability,
          open,
          single: open.toSet(),
        );
      case KroneAbility.collector:
        return KroneQuestion.players(player, ability, others);
      default:
        throw ArgumentError.value(ability);
    }
  }

  void _use(KroneQuestion question, Card card, List<int> choices) {
    final player = question.player;
    final chosen = [
      if (question.players.isEmpty)
        for (final i in choices) question.cards[i],
    ];
    switch (question.ability) {
      case KroneAbility.huntress:
        final skipped = question.players.sublist(0, choices.single + 1);
        _skipped.addAll(skipped);
        for (final p in skipped) {
          _locks.add(
            _Lock(player, p, _time, _time + 2, _time + 4, jailed: false),
          );
        }
        _events.add(KroneSkipped(player, skipped));
      case KroneAbility.jailer:
        final target = question.players[choices.single];
        final roll = Die.d6.roll(_random);
        final from = _time + (hasActed(target) ? 1 : 0);
        _locks.add(
          _Lock(player, target, _time, from, from + 2 * roll, jailed: true),
        );
        _events.add(KroneJailed(player, target, roll));
      case KroneAbility.judge:
        final roll = Die.d8.roll(_random);
        _bans.add(_Ban(player, chosen.single, _time, {..._acted}, roll));
        _events.add(KroneBanned(player, chosen.single, roll));
      case KroneAbility.thief || KroneAbility.revenant:
        _table.removeWhere(chosen.contains);
        _hands[player] = sortedCards([..._hands[player], ...chosen]);
        _events.add(KroneTaken(player, question.ability!, chosen));
        // Der Wiedergänger erneuert sich selbst.
        if (question.ability == KroneAbility.revenant) return;
      case KroneAbility.collector:
        final victim = question.players[choices.single];
        _demandHighest(KroneAbility.collector, victim, player, 1, (best) {
          _move(best, victim, player);
          _move([card], player, victim);
          _spent.removeAll(best);
          _events.add(KroneDemanded(victim, player, 1, best, card));
        });
      default:
        throw ArgumentError.value(question.ability);
    }
    _spent.add(card);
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

  void _payTribute({required int from, required int to, required int count}) =>
      _demandHighest(null, from, to, count, (cards) {
        _move(cards, from, to);
        _events.add(KroneTribute(from, to, count, cards));
      });

  /// Ruft [then] mit den [count] höchsten Karten von [from] auf. Stehen gleich
  /// hohe zur Wahl, entscheidet vorher [from].
  void _demandHighest(
    KroneAbility? ability,
    int from,
    int to,
    int count,
    void Function(List<Card>) then,
  ) {
    final hand = sortedCards(_hands[from]).reversed.toList();
    if (hand.length <= count) return then(hand);
    final rank = hand[count - 1].rank;
    final sure = hand.where((c) => c.rank > rank).toList();
    final tied = hand.where((c) => c.rank == rank).toList();
    final open = count - sure.length;
    if (tied.length == open || tied.every((c) => kroneSameCard(tied[0], c))) {
      return then([...sure, ...tied.take(open)]);
    }
    _questions.add((
      KroneQuestion.gift(from, ability, tied, to: to, count: open),
      (choices) => then([...sure, for (final i in choices) tied[i]]),
    ));
  }

  void _move(List<Card> cards, int from, int to) {
    _hands[from].removeWhere(cards.contains);
    _hands[to] = sortedCards([..._hands[to], ...cards]);
  }

  /// Bestimmt, wer anspielt: wer die Startkarte hat, sonst der höchste Wurf.
  void _begin() {
    for (final (player, hand) in _hands.indexed) {
      final card = hand.where(isStartCard).firstOrNull;
      if (card == null) continue;
      hand.remove(card);
      _events.add(KroneStartCard(player, card));
      _toMove = player;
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
    _toMove = rolling.single;
  }

  void _finish(int player) {
    _events.add(KroneFinished(player, _finishOrder.length));
    _finishOrder.add(player);
    _locks.removeWhere((l) => l.jailed && l.owner == player);
  }

  /// Nach einem Zug von [player]: Der Nächste, der im Stich noch nicht dran
  /// war, oder das Ende des Stichs. Wer nicht stechen kann, passt von selbst.
  void _advance(int player) {
    for (var i = 1; i < playerCount; i++) {
      final next = (player + i) % playerCount;
      if (hasFinished(next) || hasActed(next)) continue;
      if (situation(next).plays(_hands[next]).isNotEmpty) {
        _toMove = next;
        return;
      }
      _acted.add(next);
      if (_skipped.contains(next)) continue;
      _events.add(
        _isLocked(next)
            ? KroneSatOut(next)
            : KronePassed(next, automatic: true),
      );
    }
    // Die Diebin hat Vorrang vor dem Wiedergänger.
    _claims.sort((a, b) => a.ability.index.compareTo(b.ability.index));
    _endTrick();
  }

  /// Fragt der Reihe nach, wer Karten zurücknimmt, und räumt dann ab.
  void _endTrick() {
    while (_claims.isNotEmpty) {
      final claim = _claims.removeAt(0);
      if (hasFinished(claim.owner)) continue;
      if (_claimable(claim) case final question?) {
        _enqueue(question, claim.card);
        _proceed(_endTrick);
        return;
      }
    }
    final winner = _trick.last.player;
    _events.add(KroneTrickWon(winner));
    _trick.clear();
    _table.clear();
    _acted.clear();
    _skipped.clear();
    _time++;
    _interlude(winner);
  }

  KroneQuestion? _claimable(_Claim claim) {
    final _Claim(:owner, :ability, :card, :play) = claim;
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
    return cards.isEmpty
        ? null
        : KroneQuestion.cards(owner, ability, cards, single: single);
  }

  /// Die Zwischenrunde. Bisher gibt es dafür nur den Zöllner, und den darf
  /// nur nutzen, wer als Erster dran ist.
  void _interlude(int winner) {
    for (var i = 0; i < playerCount; i++) {
      final p = (winner + i) % playerCount;
      if (hasFinished(p) || _isLocked(p)) continue;
      final now = situation(p);
      final collector = _hands[p]
          .where(
            (c) =>
                now.abilityOf(c) == KroneAbility.collector && !now.isBanned(c),
          )
          .firstOrNull;
      if (collector != null) {
        _enqueue(_ask(p, KroneAbility.collector)!, collector);
      }
      break;
    }
    _proceed(() => _lead(winner));
  }

  /// Beginnt den nächsten Stich: Es spielt [winner] an oder links von ihm der
  /// Erste, der kann.
  void _lead(int winner) {
    while (true) {
      _time++;
      for (var i = 0; i < playerCount; i++) {
        final p = (winner + i) % playerCount;
        if (hasFinished(p) || _isLocked(p)) continue;
        if (_hands[p].every(situation(p).isBanned)) continue;
        _toMove = p;
        return;
      }
      _events.add(const KroneIdle());
      _time++;
    }
  }

  int _nextWithCards(int from) {
    var p = (from + 1) % playerCount;
    while (hasFinished(p)) {
      p = (p + 1) % playerCount;
    }
    return p;
  }
}

/// [target] ist von [from] bis vor [until] gesperrt. Verhängt wurde das zur
/// Zeit [start].
class _Lock {
  const _Lock(
    this.owner,
    this.target,
    this.start,
    this.from,
    this.until, {
    required this.jailed,
  });

  final int owner;
  final int target;
  final int start;
  final int from;
  final int until;

  /// Vom Kerkermeister: endet, sobald [owner] fertig ist.
  final bool jailed;
}

/// Niemand darf [card] legen, [rounds] Runden lang ab [start].
class _Ban {
  const _Ban(this.owner, this.card, this.start, this.acted, this.rounds);

  final int owner;
  final Card card;
  final int start;

  /// Wer da im Stich schon dran war, für den zählt es erst danach.
  final Set<int> acted;
  final int rounds;

  int from(int player) => start + (acted.contains(player) ? 1 : 0);
  int until(int player) => from(player) + 2 * rounds;
}

/// Durch [card] darf nach dem Stich zurückgenommen werden.
class _Claim {
  const _Claim(this.ability, this.card, this.play);

  final KroneAbility ability;
  final Card card;
  final KronePlayed play;

  int get owner => play.player;
}
