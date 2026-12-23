import 'dart:math';

import 'package:card_core/card_core.dart';

import '../combination.dart';
import '../round.dart';
import '../settings.dart';

/// Was ein Spieler am Tisch sehen darf. Die KI bekommt nie fremde Karten.
class PlayerView {
  PlayerView.fromRound(RoundState round, this.seat)
      : hand = round.hand(seat),
        current = round.currentCombination,
        handSizes = [
          for (var p = 0; p < round.playerCount; p++) round.handSize(p)
        ],
        playedCards = round.playedCards,
        legalPlays = round.legalPlays(),
        canPass = round.canPass,
        passed = [
          for (var p = 0; p < round.playerCount; p++) round.hasPassed(p)
        ],
        acted = [for (var p = 0; p < round.playerCount; p++) round.hasActed(p)],
        lastPlayer = round.lastPlayer,
        consecutivePasses = round.consecutivePasses,
        settings = round.settings;

  final int seat;
  final List<Card> hand;
  final Combination? current;
  final List<int> handSizes;
  final List<Card> playedCards;
  final List<Combination> legalPlays;
  final bool canPass;

  /// Wer im laufenden Stich schon gepasst hat.
  final List<bool> passed;

  /// Wer im laufenden Stich schon gelegt oder gepasst hat.
  final List<bool> acted;

  /// Wer zuletzt gelegt hat; `null`, wenn neu angespielt wird.
  final int? lastPlayer;

  /// Wie oft seit der letzten gelegten Kombination gepasst wurde.
  final int consecutivePasses;
  final RuleSettings settings;

  /// Die erlaubten Züge ohne solche, die nie sinnvoll sind.
  ///
  /// Mit reinen Jokern anzuspielen beendet den Stich sofort: Man spielt danach
  /// wieder an und hat nur Joker verloren, mit denen man später einen Stich
  /// übernehmen könnte. Bleibt danach aber höchstens eine Gruppe übrig, ist es
  /// der sichere Weg zum Ausmachen.
  List<Combination> get sensiblePlays {
    if (current != null) return legalPlays;
    for (final play in legalPlays) {
      if (play.size == hand.length) return [play];
    }
    final jokers = hand.where((c) => c.isJoker).length;
    final otherRanks = {
      for (final c in hand)
        if (!c.isJoker) c.rank
    };
    if (jokers > 0 && otherRanks.length == 1) {
      return [
        for (final play in legalPlays)
          if (play.endsTrick && play.size == jokers) play
      ];
    }
    final others = [
      for (final play in legalPlays)
        if (!play.endsTrick) play
    ];
    return others.isEmpty ? legalPlays : others;
  }

  /// Kleinste Kartenzahl eines noch spielenden Gegners.
  int get smallestOpponentHand {
    var smallest = 1 << 30;
    for (var p = 0; p < handSizes.length; p++) {
      if (p == seat || handSizes[p] == 0) continue;
      smallest = min(smallest, handSizes[p]);
    }
    return smallest;
  }
}

/// Entscheidung eines Spielers: Karten legen oder passen ([cards] == null).
class BotMove {
  const BotMove.play(List<Card> this.cards);
  const BotMove.pass() : cards = null;
  final List<Card>? cards;
  bool get isPass => cards == null;
}

/// Gemeinsame Schnittstelle aller KI-Stufen.
abstract class Bot {
  String get name;

  BotMove chooseMove(PlayerView view);

  /// Welche [count] Karten gibt der Bot als Präsident/Vize zurück?
  List<Card> chooseReturnCards(List<Card> hand, int count);

  /// Führt den Zug des Bots in [round] aus.
  void playTurn(RoundState round) {
    final seat = round.toMove;
    final move = chooseMove(PlayerView.fromRound(round, seat));
    if (move.isPass) {
      round.pass(seat);
    } else {
      round.play(seat, move.cards!);
    }
  }
}

/// Gibt die schwächsten Karten zurück, bevorzugt einzelne Karten,
/// damit Paare und Drillinge erhalten bleiben.
List<Card> weakestReturnCards(List<Card> hand, int count) {
  final counts = <Rank, int>{};
  for (final c in hand) {
    counts[c.rank] = (counts[c.rank] ?? 0) + 1;
  }
  // Joker und Zweier nie freiwillig hergeben, solange es anders geht.
  int strong(Card c) => c.rank.index >= Rank.two.index ? 1 : 0;
  int grouped(Card c) => counts[c.rank] == 1 ? 0 : 1;
  final candidates = hand.toList()
    ..sort((a, b) {
      final byStrong = strong(a) - strong(b);
      if (byStrong != 0) return byStrong;
      final byGroup = grouped(a) - grouped(b);
      if (byGroup != 0) return byGroup;
      return a.compareTo(b);
    });
  return candidates.take(count).toList();
}
