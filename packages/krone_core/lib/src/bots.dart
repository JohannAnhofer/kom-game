import 'dart:math';

import 'package:card_core/card_core.dart';

import 'events.dart';
import 'match.dart';
import 'round.dart';

/// Ein Zug in Kronenkampf.
sealed class KroneMove {
  const KroneMove();

  /// Führt den Zug von Platz [seat] in [match] aus.
  void applyTo(KroneMatch match, int seat);
}

class KronePlay extends KroneMove {
  const KronePlay(this.cards);
  final List<Card> cards;

  @override
  void applyTo(KroneMatch match, int seat) => match.play(seat, cards);
}

class KronePass extends KroneMove {
  const KronePass();

  @override
  void applyTo(KroneMatch match, int seat) => match.pass(seat);
}

/// Alle Karten der Höhe [rank] als Almosen geben.
class KroneGiveAlms extends KroneMove {
  const KroneGiveAlms(this.rank);
  final Rank rank;

  @override
  void applyTo(KroneMatch match, int seat) => match.giveAlms(seat, rank);
}

/// Was die KI auf ihrem Platz wissen darf.
class KroneView {
  KroneView({
    required this.hand,
    required this.awaitsAlms,
    required this.toBeat,
    required this.othersToAct,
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
      toBeat: round.toBeat,
      othersToAct: others.where((p) => !round.hasActed(p)).length,
      smallestOpponentHand: others.map((p) => round.hand(p).length).reduce(min),
    );
  }

  final List<Card> hand;

  /// Es sind Almosen zu geben, statt zu spielen.
  final bool awaitsAlms;
  final KronePlayed? toBeat;

  /// Wie viele in diesem Stich noch nach dem eigenen Zug dran sind.
  final int othersToAct;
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
    final options = kroneOptions(view.hand, view.toBeat);
    if (view.toBeat != null && _random.nextDouble() < 0.25) {
      return const KronePass();
    }
    return KronePlay(options[_random.nextInt(options.length)]);
  }
}

/// Stufe „Mittel“: Faustregeln eines soliden Gelegenheitsspielers.
///
/// - Beim Ausspielen die niedrigste Höhe ganz loswerden.
/// - Beim Stechen die niedrigsten passenden Karten nehmen und keine Gruppe
///   auseinanderreißen.
/// - Zweier und Joker aufsparen, außer das Ende ist nah oder sie gewinnen den
///   Stich sicher.
class KroneMediumBot extends KroneBot {
  static const _endgame = 5;

  @override
  KroneMove chooseMove(KroneView view) {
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

    final options = kroneOptions(view.hand, view.toBeat);
    for (final cards in options) {
      if (cards.length == view.hand.length) return KronePlay(cards);
    }
    final hurry =
        view.hand.length <= _endgame || view.smallestOpponentHand <= _endgame;
    bool isStrong(List<Card> cards) => cards.first.rank.index >= Rank.two.index;
    bool breaks(List<Card> cards) => cards.length < sizes[cards.first.rank]!;
    int cost(List<Card> cards) =>
        cards.first.rank.index * 10 +
        (breaks(cards) ? 60 : 0) +
        (isStrong(cards) ? (hurry ? 40 : 400) : 0);

    final best = options.reduce((a, b) => cost(b) < cost(a) ? b : a);
    if (view.toBeat != null && !hurry) {
      // Wer als Letzter sticht, spielt sicher als Nächster an.
      final wins = view.othersToAct == 0;
      if (isStrong(best) && !wins) return const KronePass();
      if (breaks(best) && !wins) return const KronePass();
    }
    return KronePlay(best);
  }
}
