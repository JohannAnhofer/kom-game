import 'dart:math';

import 'package:card_core/card_core.dart';

import 'abilities.dart';
import 'match.dart';
import 'moves.dart';
import 'question.dart';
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
  });

  factory KroneView.of(KroneMatch match, int seat) {
    final round = match.round;
    final others = [
      for (var p = 0; p < match.players; p++)
        if (p != seat && !round.hasFinished(p)) p,
    ];
    return KroneView(
      hand: round.hand(seat),
      awaitsAlms: round.awaitsAlms,
      question: round.question,
      situation: round.situation(seat),
      othersToAct: others.where((p) => !round.hasActed(p)).length,
      handSizes: [
        for (var p = 0; p < match.players; p++) round.hand(p).length,
      ],
      lockedFor: [for (var p = 0; p < match.players; p++) round.lockedFor(p)],
      smallestOpponentHand: others.map((p) => round.hand(p).length).reduce(min),
    );
  }

  final List<Card> hand;

  /// Es sind Almosen zu geben, statt zu spielen.
  final bool awaitsAlms;

  /// Es ist etwas zu entscheiden, statt zu spielen.
  final KroneQuestion? question;
  final KroneSituation situation;

  /// Wie viele in diesem Stich noch nach dem eigenen Zug dran sind.
  final int othersToAct;

  /// Handkarten und Sperren aller Plätze.
  final List<int> handSizes;
  final List<int> lockedFor;
  final int smallestOpponentHand;
}

/// Gemeinsame Schnittstelle aller KI-Stufen.
abstract class KroneBot {
  KroneMove chooseMove(KroneView view);
}

/// Stufe „Leicht“: legt irgendetwas Erlaubtes und passt manchmal ohne Grund.
class KroneEasyBot extends KroneBot {
  KroneEasyBot({Random? random}) : _random = random ?? Random();

  final Random _random;

  @override
  KroneMove chooseMove(KroneView view) {
    if (view.awaitsAlms) {
      return KroneGiveAlms(view.hand[_random.nextInt(view.hand.length)].rank);
    }
    if (view.question case final question?) {
      final count = max(question.players.length, question.cards.length);
      if (question.isGift) {
        final all = [for (var i = 0; i < count; i++) i]..shuffle(_random);
        return KroneAnswer(all.sublist(0, question.count));
      }
      return KroneAnswer([
        if (_random.nextDouble() < 0.6) _random.nextInt(count),
      ]);
    }
    final options = view.situation.plays(view.hand);
    if (view.situation.toBeat != null && _random.nextDouble() < 0.25) {
      return const KronePass();
    }
    return options[_random.nextInt(options.length)];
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
      final ranks = sizes.keys.toList()
        ..sort((a, b) => (a.index + sizes[a]!).compareTo(b.index + sizes[b]!));
      return KroneGiveAlms(ranks.first);
    }

    final situation = view.situation;
    final options = situation.plays(view.hand);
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
        (isStrong(play) ? (hurry ? 40 : 400) : 0) -
        // Bei gleichen Karten die größere Anzahl: Sie ist schwerer zu stechen.
        play.size;

    final best = options.reduce((a, b) => cost(b) < cost(a) ? b : a);
    if (situation.toBeat != null && !hurry) {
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
    final situation = view.situation;
    int worth(Card c) =>
        c.rank.index * 2 + (situation.abilityOf(c) == null ? 0 : 1);
    int indexOfBest(Iterable<int> all, int Function(int) value) =>
        all.reduce((a, b) => value(b) > value(a) ? b : a);
    if (question.isGift) {
      // Karten mit Fähigkeit behält man lieber.
      final all = [for (var i = 0; i < question.cards.length; i++) i]..sort(
          (a, b) =>
              worth(question.cards[a]).compareTo(worth(question.cards[b])),
        );
      return all.sublist(0, question.count);
    }
    final players = question.players;
    switch (question.ability) {
      case KroneAbility.huntress:
        // Wer alle überspringt, gewinnt den Stich.
        return [players.length - 1];
      case KroneAbility.jailer:
        return [
          indexOfBest(
            Iterable.generate(players.length),
            (i) =>
                -view.handSizes[players[i]] - 100 * view.lockedFor[players[i]],
          ),
        ];
      case KroneAbility.collector:
        // Wer viele Karten hat, hat am ehesten einen Joker.
        return [
          indexOfBest(
            Iterable.generate(players.length),
            (i) => view.handSizes[players[i]],
          ),
        ];
      case KroneAbility.judge:
        final foreign = [
          for (final (i, c) in question.cards.indexed)
            if (!view.hand.any((own) => kroneSameCard(c, own))) i,
        ];
        return [
          if (foreign.isNotEmpty)
            indexOfBest(foreign, (i) => worth(question.cards[i])),
        ];
      case KroneAbility.thief || KroneAbility.revenant:
        // Kurz vor dem Ende ist jede Karte eine zu viel.
        if (view.hand.length < _endgame) return const [];
        final strong = [
          for (final (i, c) in question.cards.indexed)
            if (question.single.contains(c) && c.rank > Rank.ace) i,
        ];
        return [
          for (final (i, c) in question.cards.indexed)
            // Den gestochenen Wiedergänger kann man noch einmal brauchen. Hat
            // er gewonnen, käme man so nie zum Ende.
            if (question.ability == KroneAbility.revenant &&
                !situation.toBeat!.cards.contains(c) &&
                situation.abilityOf(c) == KroneAbility.revenant)
              i,
          if (strong.isNotEmpty)
            indexOfBest(strong, (i) => worth(question.cards[i])),
        ];
      default:
        return const [];
    }
  }
}
