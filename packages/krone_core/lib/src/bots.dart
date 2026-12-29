import 'dart:math';

import 'package:card_core/card_core.dart';

import 'abilities.dart';
import 'match.dart';
import 'moves.dart';
import 'question.dart';
import 'round.dart';
import 'situation.dart';

/// Was die KI auf ihrem Platz wissen darf.
class KroneView {
  KroneView({
    required this.hand,
    required this.awaitsAlms,
    required this.question,
    required this.situation,
    required this.othersToAct,
    required this.handSizes,
    required this.lockedFor,
    required this.smallestOpponentHand,
    this.hasPlace = false,
    this.sketch,
  });

  factory KroneView.of(KroneMatch match, int seat, {bool sketched = false}) =>
      KroneView.ofRound(match.round, seat, sketched: sketched);

  /// Nur mit [sketched] kann die KI „Schwer“ damit rechnen.
  factory KroneView.ofRound(
    KroneRound round,
    int seat, {
    bool sketched = false,
  }) {
    final players = round.playerCount;
    final others = [
      for (var p = 0; p < players; p++)
        if (p != seat && !round.hasFinished(p)) p,
    ];
    return KroneView(
      hand: round.hand(seat),
      awaitsAlms: round.awaitsAlms,
      question: round.question,
      situation: round.situation(seat),
      othersToAct: others.where((p) => !round.hasActed(p)).length,
      handSizes: [
        for (var p = 0; p < players; p++) round.hand(p).length,
      ],
      lockedFor: [for (var p = 0; p < players; p++) round.lockedFor(p)],
      smallestOpponentHand: others.map((p) => round.hand(p).length).reduce(min),
      hasPlace: round.hasPlace(seat),
      sketch: sketched ? round.sketch(seat) : null,
    );
  }

  final List<Card> hand;

  /// Es sind Almosen zu geben, statt zu spielen.
  final bool awaitsAlms;

  /// Es ist etwas zu entscheiden, statt zu spielen.
  final KroneQuestion? question;
  final KroneSituation situation;

  /// Was man legen könnte, siehe [KroneSituation.plays].
  late final List<KronePlay> plays = situation.plays(hand);

  /// Wie viele in diesem Stich noch nach dem eigenen Zug dran sind.
  final int othersToAct;

  /// Handkarten und Sperren aller Plätze.
  final List<int> handSizes;
  final List<int> lockedFor;
  final int smallestOpponentHand;

  /// Ob schon ein aktiver Ort vor einem liegt.
  final bool hasPlace;

  /// Damit lässt sich die Runde zur Probe weiterspielen.
  final KroneSketch? sketch;
}

/// Gemeinsame Schnittstelle aller KI-Stufen.
abstract class KroneBot {
  /// Ob sie eine [KroneView] mit [KroneView.sketch] braucht.
  bool get looksAhead => false;

  KroneMove chooseMove(KroneView view);
}

/// Stufe „Leicht“: legt irgendetwas Erlaubtes und passt manchmal ohne Grund.
class KroneEasyBot extends KroneBot {
  KroneEasyBot({Random? random}) : _random = random ?? Random();

  final Random _random;

  @override
  KroneMove chooseMove(KroneView view) {
    if (view.awaitsAlms) {
      final cards = view.hand.where((c) => !kronePurelyNegative(c)).toList();
      return KroneGiveAlms(cards[_random.nextInt(cards.length)].rank);
    }
    if (view.question case final question?) {
      if (question.optional && _random.nextDouble() < 0.4) {
        return const KroneAnswer([]);
      }
      return KroneAnswer(kroneAnyAnswer(question, _random));
    }
    final situation = view.situation;
    final options = view.plays;
    if (situation.toBeat != null &&
        !situation.mustBeat &&
        _random.nextDouble() < 0.25) {
      return const KronePass();
    }
    return options[_random.nextInt(options.length)];
  }
}

/// Irgendeine erlaubte Antwort auf [question], die etwas bewirkt.
List<int> kroneAnyAnswer(KroneQuestion question, Random random) {
  List<int> mixed(int n) => [for (var i = 0; i < n; i++) i]..shuffle(random);
  final cards = mixed(question.cards.length);
  List<int> onePerOwner() {
    final owners = <int>{};
    return cards.where((i) => owners.add(question.owners[i])).toList();
  }

  switch (question.ask) {
    case KroneAsk.player:
      return [random.nextInt(question.players.length)];
    case KroneAsk.option:
      return [random.nextInt(question.options.length)];
    case KroneAsk.cards || KroneAsk.discard:
      return cards.take(1 + random.nextInt(max(1, question.limit))).toList();
    case KroneAsk.gift:
      if (question.need.isNotEmpty) {
        final needed = cards.firstWhere(
          (i) => question.need.contains(question.cards[i]),
        );
        cards
          ..remove(needed)
          ..insert(0, needed);
      }
      return cards.sublist(0, question.count);
    case KroneAsk.loot || KroneAsk.oneEach:
      return onePerOwner();
    case KroneAsk.pair:
      final rank = question.cards[cards.first].rank;
      return cards
          .where((i) => question.cards[i].rank == rank)
          .take(2)
          .toList();
    case KroneAsk.look:
      return const [];
    case KroneAsk.play:
      return question.sets[random.nextInt(question.sets.length)];
    case KroneAsk.deal:
      final result = [
        for (final o in question.owners) question.players.indexOf(o),
      ];
      final most = question.limit == 0 ? cards.length : question.limit;
      for (final i in cards.take(most)) {
        result[i] = random.nextInt(question.players.length);
      }
      return result;
    case KroneAsk.order:
      return mixed(question.players.length);
  }
}

/// Stufe „Mittel“: Faustregeln eines soliden Gelegenheitsspielers.
///
/// - Beim Ausspielen die niedrigste Höhe ganz loswerden.
/// - Beim Stechen die niedrigsten passenden Karten nehmen und keine Gruppe
///   auseinanderreißen.
/// - Zweier und Joker aufsparen, außer das Ende ist nah oder sie gewinnen den
///   Stich sicher.
/// - Fähigkeiten nutzen, wenn sie dran sind, und damit den treffen, der am
///   weitesten vorn liegt.
class KroneMediumBot extends KroneBot {
  static const _endgame = 5;

  @override
  KroneMove chooseMove(KroneView view) {
    if (view.question case final question?) {
      return KroneAnswer(_answer(view, question));
    }
    final sizes = <Rank, int>{};
    for (final c in view.hand) {
      sizes[c.rank] = (sizes[c.rank] ?? 0) + 1;
    }
    if (view.awaitsAlms) {
      // Niedrige einzelne Karten wird man am schwersten los.
      final ranks = {
        for (final c in view.hand)
          if (!kronePurelyNegative(c)) c.rank,
      }.toList()
        ..sort((a, b) => (a.index + sizes[a]!).compareTo(b.index + sizes[b]!));
      return KroneGiveAlms(ranks.first);
    }

    final situation = view.situation;
    final options = view.plays;
    for (final play in options) {
      if (play.cards.length == view.hand.length) return play;
    }
    final hurry =
        view.hand.length <= _endgame || view.smallestOpponentHand <= _endgame;
    bool isStrong(KronePlay play) =>
        play.cards.any((c) => c.rank.index >= Rank.two.index);
    bool breaks(KronePlay play) => play.cards.any(
          (c) =>
              play.cards.where((o) => o.rank == c.rank).length < sizes[c.rank]!,
        );
    int cost(KronePlay play) =>
        play.rank.index * 10 +
        (breaks(play) ? 60 : 0) +
        (isStrong(play) ? (hurry ? 40 : 400) : 0) +
        (play.cards.any(situation.isBurden) ? 25 : 0) +
        // Zauberspiegel und Kraftgürtel nur, wenn es sonst nicht geht.
        play.items.length * 45 +
        // Der Siebte Sinn hilft nur zweimal.
        (play.sense == null ? 0 : 200) -
        // Bei gleichen Karten die größere Anzahl: Sie ist schwerer zu stechen.
        play.size;

    final best = options.reduce((a, b) => cost(b) < cost(a) ? b : a);
    if (situation.toBeat != null && !situation.mustBeat && !hurry) {
      // Wer als Letzter sticht, spielt sicher als Nächster an.
      final wins = view.othersToAct == 0 ||
          best.cards.any((c) => situation.abilityOf(c) == KroneAbility.guard);
      if (isStrong(best) && !wins) return const KronePass();
      if (breaks(best) && !wins) return const KronePass();
    }
    return best;
  }

  /// Nummern der gewählten Möglichkeiten; keine, wenn die Fähigkeit nichts
  /// bringt.
  static List<int> _answer(KroneView view, KroneQuestion question) {
    // Wer für einen anderen entscheidet, trifft damit den, der am weitesten vorn
    // liegt, und lässt ihn sonst möglichst nichts tun.
    if (question.on != question.player) {
      if (question.ask == KroneAsk.player &&
          (question.ability?.kinds.contains(KroneKind.attack) ?? false)) {
        final others = [
          for (final (i, p) in question.players.indexed)
            if (p != question.player) i,
        ]..sort(
            (a, b) => view.handSizes[question.players[a]]
                .compareTo(view.handSizes[question.players[b]]),
          );
        if (others.isNotEmpty) return [others.first];
      }
      if (question.optional) return const [];
      return question.ask == KroneAsk.play
          ? question.sets.first
          : kroneAnyAnswer(question, Random(0));
    }
    final situation = view.situation;
    final players = question.players;
    final cards = question.cards;
    int worth(int i) =>
        cards[i].rank.index * 2 +
        (situation.abilityOf(cards[i]) == null ? 0 : 1);

    /// Alle [numbers], die mit dem kleinsten Wert zuerst.
    List<int> sorted(Iterable<int> numbers, int Function(int) value) {
      final keyed = {for (final i in numbers) i: value(i)};
      return keyed.keys.toList()
        ..sort((a, b) {
          final byValue = keyed[a]!.compareTo(keyed[b]!);
          return byValue != 0 ? byValue : a.compareTo(b);
        });
    }

    List<int> byWorth([Iterable<int>? some]) =>
        sorted(some ?? Iterable.generate(cards.length), worth);

    /// Wer am weitesten vorn liegt und noch mitspielt, zuerst.
    final ahead = sorted(
      Iterable.generate(players.length),
      (i) => view.handSizes[players[i]] + 100 * view.lockedFor[players[i]],
    );

    /// Der Erste davon, außer es bleibt nur man selbst.
    late final rival = ahead.firstWhere(
      (i) => players[i] != question.player,
      orElse: () => ahead.first,
    );

    /// Wer viele Karten hat, hat am ehesten eine gute.
    List<int> richest() => [
          sorted(
            Iterable.generate(players.length),
            (i) => -view.handSizes[players[i]],
          ).first,
        ];

    // Kurz vor dem Ende ist jede Karte eine zu viel.
    final nearlyDone = view.hand.length < _endgame;
    bool isStrong(int i) => cards[i].rank > Rank.ace;

    if (question.isGift) {
      // Karten mit Fähigkeit behält man lieber.
      final all = byWorth();
      if (question.need.isNotEmpty) {
        final needed = all.firstWhere((i) => question.need.contains(cards[i]));
        all
          ..remove(needed)
          ..insert(0, needed);
      }
      return all.sublist(0, question.count);
    }
    // Wer vorn liegt, kommt zuletzt dran.
    if (question.ask == KroneAsk.order) return ahead.reversed.toList();
    if (question.ask == KroneAsk.discard) {
      final all = byWorth();
      final byRank = <Rank, List<int>>{};
      for (final i in all) {
        (byRank[cards[i].rank] ??= []).add(i);
      }
      final biggest = byRank.values.reduce(
        (a, b) => b.length > a.length && !isStrong(b.first) ? b : a,
      );
      return biggest.length > question.limit
          ? biggest
          : all.take(question.limit).toList();
    }
    // Einen verdeckten Ort öffnet man nur, wenn man keinen aktiven hat.
    if (question.ask == KroneAsk.option &&
        (question.ability?.isPlace ?? false) &&
        question.options.length == 1 &&
        question.options.single.first == 1) {
      return view.hasPlace ? const [] : const [0];
    }
    if (question.isSecret && question.cause!.isStatue) {
      // Den Goldzwerg der anderen kann man verschmerzen.
      return question.cause == KroneAbility.goldDwarf ? const [] : const [0];
    }
    switch (question.ability) {
      case null when question.options.isNotEmpty:
        // Nach einem Stich geht mehreres: zuerst, was keine Orte braucht.
        int rank(int i) =>
            KroneAbility.values[question.options[i].single].isPlace ? 1 : 0;
        final first = sorted(Iterable.generate(cards.length), rank).first;
        final ability = KroneAbility.values[question.options[first].single];
        return !ability.isPlace ||
                ability == KroneAbility.treasury ||
                !view.hasPlace
            ? [first]
            : const [];
      case KroneAbility.courier:
        // Sind andere gesperrt, soll das so bleiben.
        return view.lockedFor.any((n) => n > 0) ? const [] : const [0];
      case KroneAbility.treasury:
        return byWorth([
          for (final (i, c) in cards.indexed)
            if (question.single.contains(c) && isStrong(i)) i,
        ]).reversed.take(question.limit).toList();
      case KroneAbility.monastery || KroneAbility.schemer:
        return byWorth([
          for (final (i, c) in cards.indexed)
            if (!view.hand.contains(c)) i,
        ]).reversed.take(question.limit).toList();
      case KroneAbility.postStation:
        // Jede Karte mehr muss man auch wieder loswerden.
        return const [];
      case KroneAbility.tavern when question.options.first.length > 1:
        return question.options.single.last == 1 ? const [0] : const [];
      case KroneAbility.cook:
        return byWorth().take(question.limit).toList();
      case KroneAbility.masterBuilder:
        if (question.ask == KroneAsk.cards) {
          final foreign = [
            for (final (i, p) in question.owners.indexed)
              if (p != question.on) i,
          ];
          return foreign.isEmpty
              ? const [0]
              : foreign.take(question.limit).toList();
        }
        // Den eigenen Ort reißt man nicht ab.
        return question.options.first.single == 1 && view.hasPlace
            ? const []
            : const [0];
      case KroneAbility.lookout ||
              KroneAbility.boatswain ||
              KroneAbility.gunner ||
              KroneAbility.anchorWatch ||
              KroneAbility.captain
          when question.ask == KroneAsk.option:
        // Den Schatz müsste man auch wieder loswerden.
        return nearlyDone ? const [] : const [0];
      case KroneAbility.seaDog:
        // Er hilft nur einmal, also nicht umsonst.
        return question.options.single.single == 1 ? const [0] : const [];
      case KroneAbility.navigator when question.ask == KroneAsk.cards:
        final mine = question.owners.indexOf(question.player);
        return [max(0, mine)];
      case KroneAbility.navigator:
        // Eigenes soll länger dauern, Fremdes kürzer, und wer den Unglücksring
        // hat, will das Gegenteil.
        final longer = (question.owners.single == question.player) !=
            kronePurelyNegative(cards.single);
        return [longer ? 0 : 1];
      case KroneAbility.mutineer:
        final attack = [
          for (final (i, c) in cards.indexed)
            if (kroneAbilityOf(c)!.kinds.contains(KroneKind.attack)) i,
        ];
        return [attack.firstOrNull ?? 0];
      case KroneAbility.mineLift:
        // Er will seine Karten ja loswerden.
        return const [];
      case KroneAbility.mineRescue:
        return nearlyDone
            ? const []
            : byWorth().reversed.take(question.limit).toList();
      case KroneAbility.silverDwarf when question.to != null:
        if (nearlyDone) return const [];
        return question.ask == KroneAsk.option
            ? [question.options.length - 1]
            : byWorth().reversed.where(isStrong).take(question.limit).toList();
      case KroneAbility.huntress:
        // Wer alle überspringt, gewinnt den Stich.
        return [players.length - 1];
      case KroneAbility.poltergeist:
        // Sich selbst sperrt man lieber erst zum Schluss.
        return [rival];
      case KroneAbility.collector:
        return richest();
      case KroneAbility.fishmonger:
        return nearlyDone ? const [] : richest();
      case KroneAbility.necromancer when question.ask == KroneAsk.player:
        return richest();
      case KroneAbility.judge ||
            KroneAbility.breakwater ||
            KroneAbility.necromancer:
        final foreign = byWorth([
          for (final (i, c) in cards.indexed)
            if (!view.hand.any((own) => kroneSameCard(c, own))) i,
        ]);
        return foreign.reversed.take(question.limit).toList();
      case KroneAbility.thief || KroneAbility.revenant:
        if (nearlyDone) return const [];
        final strong = byWorth([
          for (final (i, c) in cards.indexed)
            if (question.single.contains(c) && isStrong(i)) i,
        ]);
        return [
          for (final (i, c) in cards.indexed)
            // Den gestochenen Wiedergänger kann man noch einmal brauchen. Hat
            // er gewonnen, käme man so nie zum Ende.
            if (question.ability == KroneAbility.revenant &&
                !question.single.contains(c) &&
                !situation.toBeat!.cards.contains(c) &&
                situation.abilityOf(c) == KroneAbility.revenant)
              i,
          ...strong.reversed.take(question.limit),
        ];
      case KroneAbility.kraken:
        if (nearlyDone) return const [];
        final taken = <int>[];
        for (final i in byWorth().reversed.where(isStrong)) {
          final same =
              taken.where((t) => question.owners[t] == question.owners[i]);
          if (same.length < question.limit) taken.add(i);
        }
        return taken;
      case KroneAbility.reaper:
        final from = <int>{};
        return [
          for (final i in byWorth().reversed)
            if (from.add(question.owners[i])) i,
        ];
      case KroneAbility.messageBottle:
        // Die niedrigsten Karten bekommt, wer vorn liegt.
        final gone = byWorth().take(question.limit).toSet();
        final self = players.indexOf(question.player);
        return [
          for (var i = 0; i < cards.length; i++)
            gone.contains(i) ? rival : self,
        ];
      case KroneAbility.maelstrom when question.ask == KroneAsk.deal:
        // Die besten behält man, den Rest bekommen reihum die anderen.
        final best = byWorth().reversed.take(nearlyDone ? 0 : 2).toSet();
        final others = [
          for (final i in ahead)
            if (players[i] != question.player) i,
        ];
        final self = players.indexOf(question.player);
        return [
          for (var i = 0; i < cards.length; i++)
            best.contains(i) ? self : others[i % others.length],
        ];
      case KroneAbility.curseWeaver || KroneAbility.warlock
          when question.ask == KroneAsk.option:
        final options = question.options;
        return [
          sorted(
            Iterable.generate(options.length),
            (i) => -10 * options[i][0] * options[i][1] - options[i][0],
          ).first,
        ];
      case KroneAbility.willOWisp:
        // Als Ass gelegt kostet sie die anderen eine 2 oder einen Joker.
        return [question.options.length - 1];
      case KroneAbility.vampire:
        return nearlyDone || view.smallestOpponentHand < 8
            ? const []
            : const [0];
      case KroneAbility.shellGamer || KroneAbility.spy:
        return const [];
      case KroneAbility.coiner:
        // Die Farbe, von der man selbst am wenigsten hat, haben die anderen.
        int mine(int i) => view.hand
            .where((c) => c.suit.index == question.options[i].single)
            .length;
        return [sorted(Iterable.generate(question.options.length), mine).first];
      case KroneAbility.banSeal:
        // Ohne ihre Zweier kommen die anderen schwer an den Stich.
        return [
          question.options.indexWhere((o) => o.single == Rank.two.index),
        ];
      case KroneAbility.stringPuller:
        final attack = question.options.indexWhere(
          (o) => KroneAbility.values[o.single].kinds.contains(KroneKind.attack),
        );
        return [if (attack >= 0) attack];
      case KroneAbility.graveRobber:
        return nearlyDone
            ? const []
            : byWorth().reversed.take(question.limit).toList();
      case KroneAbility.fence:
        // Schwache Karten bekommt, wer vorn liegt. Der Rest bleibt liegen.
        final self = players.indexOf(question.player);
        return [
          for (final (i, c) in cards.indexed)
            isStrong(i) || kroneAbilityOf(c) != null ? self : rival,
        ];
      case KroneAbility.cornucopia:
        return [
          if (!nearlyDone)
            for (var i = 0; i < cards.length; i++)
              if (isStrong(i)) i,
        ];
      case KroneAbility.lodestone:
        // Zuerst geht es darum, wer eine andere zeigen soll.
        if (nearlyDone || question.single.isEmpty) return const [];
        return byWorth().reversed.where(isStrong).take(question.limit).toList();
      case KroneAbility.shackle:
        // Niedrige Karten wird man am schwersten los.
        return [byWorth().first];
      case KroneAbility.goldenScepter:
        // Den anderen hilft man damit nicht.
        return byWorth()
            .where((i) => view.hand.contains(cards[i]))
            .take(1)
            .toList();
      case KroneAbility.twinBlade:
        // Danach verlangen die anderen immer die höchste.
        return question.to == null
            ? byWorth().reversed.take(question.limit).toList()
            : const [];
      case KroneAbility.snakeDagger:
        return [question.options.length - 1];
      case KroneAbility.runeShield:
        final me = question.player;
        final cause = question.cause!;
        final hits = question.to == me
            ? cause.isPurelyNegative
            : cause.isHostile && (players.isEmpty || players.single == me);
        return [if (hits) 0];
      case KroneAbility.klabauter when question.ask == KroneAsk.option:
        return nearlyDone ? const [] : const [0];
      case KroneAbility.nameless:
        // Nur was schadet, tauscht man.
        final mask = KroneAbility.values[question.options.single.single];
        return mask.isNegative ? const [0] : const [];
      case KroneAbility.phantom:
        return nearlyDone ? const [1] : const [0];
      case KroneAbility.sphinx:
        return [question.options.length - 1];
      case KroneAbility.midnight:
        // Es lohnt sich, solange nur andere gesperrt sind.
        final locked = view.lockedFor;
        return locked.any((n) => n > 0) && locked[question.player] == 0
            ? const [0]
            : const [];
      case KroneAbility.mindReader || KroneAbility.seer:
        if (nearlyDone) return const [];
        return question.ask == KroneAsk.option
            ? const [0]
            : byWorth().reversed.take(question.limit).toList();
      case KroneAbility.secretSociety:
        // Mit einer niedrigen Karte ist es am schwersten zu stechen.
        return byWorth().take(question.limit).toList();
      case KroneAbility.privyCouncil:
        // Zurücknehmen muss, wer hoch sticht oder gleich fertig ist.
        final left = view.handSizes[question.to!] - cards.length;
        final high = question.options.single.first >= Rank.two.index;
        return high || left <= 1 ? const [0] : const [];
      case KroneAbility.sunTemple when question.ask == KroneAsk.option:
        if (nearlyDone) return const [];
        // Am liebsten eine hohe, sonst eine, von der man schon mehrere hat.
        if (question.options.last.single < 0) {
          return [question.options.length - 1];
        }
        int mine(int i) => view.hand
            .where((c) => c.rank.index == question.options[i].single)
            .length;
        return [
          sorted(Iterable.generate(question.options.length), mine).last,
        ];
      case KroneAbility.sunTemple:
        return nearlyDone ? const [] : richest();
      case KroneAbility.conqueror || KroneAbility.archmage:
        KroneAbility ability(int i) => question.options.isEmpty
            ? kroneAbilityOf(cards[i])!
            : KroneAbility.values[question.options[i].single];
        final attack = [
          for (var i = 0; i < cards.length; i++)
            if (ability(i).kinds.contains(KroneKind.attack)) i,
        ];
        return [attack.firstOrNull ?? 0];
      case KroneAbility.tyrant when cards.isNotEmpty:
        // Gutes behält man selbst, den Rest wird der andere nicht los.
        final keeps = isStrong(0) && !nearlyDone;
        return [players.indexOf(keeps ? question.player : question.to!)];
      case KroneAbility.duelist:
        return situation.toBeat?.player == question.player
            ? const []
            : const [0];
      default:
        return question.ask == KroneAsk.player ? [ahead.first] : const [0];
    }
  }
}
