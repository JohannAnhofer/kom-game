import 'dart:math';

import 'package:card_core/card_core.dart';

import 'rules.dart';

/// Karte als Zahl: Farbe mal 13 plus Stärke.
int whistCode(Card c) => c.suit.index * 13 + whistStrength(c.rank);

final List<Card> whistDeckByCode = List.unmodifiable(
  [...whistDeck]..sort((a, b) => whistCode(a) - whistCode(b)),
);

/// Kompakter Spielstand zu viert für schnelle Simulationen: je Spieler und
/// Farbe eine Bitmaske der Stärken. Dazu die Faustregeln, die in allen
/// Spielarten gelten.
abstract class TrickState {
  TrickState({required this.trump, required this.toMove});

  TrickState.copy(TrickState o)
      : trump = o.trump,
        toMove = o.toMove,
        played = o.played,
        led = o.led,
        best = o.best,
        winner = o.winner {
    hands.setAll(0, o.hands);
    gone.setAll(0, o.gone);
  }

  /// −1 heißt ohne Trumpf.
  int trump;
  int toMove;

  /// Hand von Spieler p in Farbe s an Stelle `p * 4 + s`.
  final List<int> hands = List.filled(16, 0);

  /// Schon ausgespielte Karten je Farbe.
  final List<int> gone = List.filled(4, 0);

  /// Karten im laufenden Stich.
  int played = 0;
  int led = -1;
  int best = -1;
  int winner = -1;

  void give(int player, int code) =>
      hands[player * 4 + code ~/ 13] |= 1 << code % 13;

  void setHand(int player, List<Card> cards) {
    for (final c in cards) {
      give(player, whistCode(c));
    }
  }

  void markGone(int code) => gone[code ~/ 13] |= 1 << code % 13;

  void addToTrick(int player, int code) {
    if (played == 0) led = code ~/ 13;
    if (played == 0 || _beats(code)) {
      best = code;
      winner = player;
    }
    played++;
  }

  bool _beats(int code) =>
      code ~/ 13 == best ~/ 13 ? code > best : code ~/ 13 == trump;

  /// Der Spieler am Zug legt die Karte [code].
  void play(int code) {
    hands[toMove * 4 + code ~/ 13] &= ~(1 << code % 13);
    markGone(code);
    addToTrick(toMove, code);
    if (played < whistPlayers) {
      toMove = (toMove + 1) % whistPlayers;
      return;
    }
    countTrick(winner);
    toMove = winner;
    played = 0;
    led = best = winner = -1;
  }

  /// [winner] hat den Stich gewonnen.
  void countTrick(int winner);

  // --- Faustregeln ---------------------------------------------------------

  /// Die Karten des Spielers am Zug in der Farbe [suit].
  int hand(int suit) => hands[toMove * 4 + suit];

  /// Karten der Farbe, die weder gespielt noch auf der eigenen Hand sind.
  int others(int suit) => allRanks & ~gone[suit] & ~hand(suit);

  /// Niemand sonst hat in dieser Farbe eine höhere Karte.
  bool isMaster(int suit, int rank) => others(suit) >> rank == 0;

  /// Was von [cards], einer Farbe, über der besten Karte im Stich liegt.
  int above(int cards) => cards & ~((1 << best % 13 + 1) - 1);

  /// Die niedrigste eigene Karte, die genauso viel wert ist wie [rank]:
  /// Dazwischen hat niemand sonst eine Karte.
  int lowestEqual(int suit, int rank) {
    final mine = hand(suit);
    final others = this.others(suit);
    final beatsFrom = played > 0 && best ~/ 13 == suit ? best % 13 + 1 : 0;
    var result = rank;
    for (var r = rank - 1; r >= beatsFrom; r--) {
      if (others >> r & 1 == 1) break;
      if (mine >> r & 1 == 1) result = r;
    }
    return result;
  }

  /// Wer nicht bedienen kann, trumpft mit der kleinsten Karte, außer die
  /// eigene Seite hat den Stich mit [friendWins] schon. Kommt niemand mehr,
  /// der ihn noch nehmen will, ist er mit [last] sicher.
  int cannotFollow({required bool friendWins, required bool last}) {
    final trumps = trump < 0 ? 0 : hand(trump);
    if (led != trump && trumps != 0) {
      final safe = friendWins &&
          (last || best ~/ 13 == trump || isMaster(best ~/ 13, best % 13));
      if (!safe) {
        final usable = best ~/ 13 == trump ? above(trumps) : trumps;
        if (usable != 0) return trump * 13 + lowestBit(usable);
      }
    }
    return discard();
  }

  /// Wirft die wertloseste Karte ab, am liebsten aus einer kurzen Farbe.
  int discard() {
    var bestCost = 1 << 20;
    var result = -1;
    for (var s = 0; s < 4; s++) {
      final mine = hand(s);
      if (mine == 0) continue;
      final rank = lowestBit(mine);
      final cost = rank * 10 +
          countBits(mine) +
          (s == trump ? 1000 : 0) +
          (isMaster(s, rank) ? 200 : 0);
      if (cost < bestCost) {
        bestCost = cost;
        result = s * 13 + rank;
      }
    }
    return result;
  }

  /// Zieht mit langem Trumpf den Gegnern die Trümpfe; `null`, wenn sich das
  /// nicht lohnt. Ab der Stärke [boldFrom] geht es auch mit einer Karte, die
  /// noch zu schlagen ist.
  int? drawTrumps({int boldFrom = 13}) {
    final trumps = hand(trump);
    final count = countBits(trumps);
    final out = countBits(others(trump));
    if (out == 0 || count < 4 || count * 2 < out) return null;
    final top = highestBit(trumps);
    return trump * 13 +
        (isMaster(trump, top) || top >= boldFrom
            ? lowestEqual(trump, top)
            : lowestBit(trumps));
  }

  /// Nimmt sichere Stiche mit, kurze Farben zuerst, und spielt sonst die
  /// längste Farbe an.
  int leadSafely() {
    var result = -1;
    var shortest = 14;
    var longest = 0;
    var longSuit = -1;
    for (var s = 0; s < 4; s++) {
      final mine = hand(s);
      if (s == trump || mine == 0) continue;
      final length = countBits(mine);
      final top = highestBit(mine);
      if (isMaster(s, top) && length < shortest) {
        shortest = length;
        result = s * 13 + top;
      }
      if (length > longest) {
        longest = length;
        longSuit = s;
      }
    }
    if (result >= 0) return result;
    if (longSuit < 0) {
      final trumps = hand(trump);
      final top = highestBit(trumps);
      return trump * 13 + (isMaster(trump, top) ? top : lowestBit(trumps));
    }
    final mine = hand(longSuit);
    final top = highestBit(mine);
    // Von König und Dame (oder Dame und Bube) die höchste anspielen.
    final sequence = top >= 10 && lowestEqual(longSuit, top) != top;
    return longSuit * 13 + (sequence ? top : lowestBit(mine));
  }
}

/// Verteilt die Karten [unseen] zufällig auf Spieler, die noch so viele
/// brauchen, wie in [needed] steht.
///
/// [start] liefert jedes Mal einen neuen Stand ohne diese Karten. [mayHold]
/// sagt, wer eine Farbe überhaupt haben kann; [isVoid], wer sie nachweislich
/// nicht mehr hat. Geht es damit nicht auf, zählt [isVoid] nicht mehr.
S dealUnseen<S extends TrickState>({
  required S Function() start,
  required List<int> unseen,
  required List<int> needed,
  required bool Function(int player, List<int> needed) mayHold,
  required List<List<bool>> isVoid,
  required Random random,
}) {
  S? attempt({required bool respectVoids}) => _tryDeal(
        start(),
        unseen..shuffle(random),
        [...needed],
        mayHold,
        respectVoids ? isVoid : null,
        random,
      );
  for (var i = 0; i < 30; i++) {
    if (attempt(respectVoids: true) case final state?) return state;
  }
  return attempt(respectVoids: false)!;
}

/// Verteilt zuerst Farben, die nur wenige haben können; `null`, wenn es nicht
/// aufgeht.
S? _tryDeal<S extends TrickState>(
  S state,
  List<int> unseen,
  List<int> needed,
  bool Function(int player, List<int> needed) mayHold,
  List<List<bool>>? isVoid,
  Random random,
) {
  bool fits(int p, int suit) =>
      mayHold(p, needed) && !(isVoid != null && isVoid[p][suit]);
  final holders = [
    for (var s = 0; s < 4; s++)
      [
        for (var p = 0; p < whistPlayers; p++)
          if (fits(p, s)) p,
      ].length,
  ];
  for (var count = 0; count <= whistPlayers; count++) {
    for (final code in unseen) {
      final suit = code ~/ 13;
      if (holders[suit] != count) continue;
      var room = 0;
      for (var p = 0; p < whistPlayers; p++) {
        if (fits(p, suit)) room += needed[p];
      }
      if (room == 0) return null;
      var pick = random.nextInt(room);
      for (var p = 0; p < whistPlayers; p++) {
        if (!fits(p, suit)) continue;
        pick -= needed[p];
        if (pick < 0) {
          state.give(p, code);
          needed[p]--;
          break;
        }
      }
    }
  }
  return state;
}
