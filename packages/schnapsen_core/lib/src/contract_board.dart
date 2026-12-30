import 'package:card_core/card_core.dart';

import 'contract.dart';
import 'contract_proof.dart';
import 'rules.dart';

/// Ein Ereignis in einer Runde mit Ansagen.
sealed class ContractEvent {
  const ContractEvent(this.player);
  final int player;
}

/// Der Rufer hat den Trumpf bestimmt; [turned] ist die Karte, falls er
/// aufgeschlagen hat.
class ContractTrumpNamed extends ContractEvent {
  const ContractTrumpNamed(super.player, this.suit, {this.turned});
  final Suit suit;
  final Card? turned;
}

/// Eine Ansage oder, ohne [call], „weiter“. Nach dem Aufnehmen des Talons
/// erhöht der Alleinspieler damit sein Spiel.
class ContractBid extends ContractEvent {
  const ContractBid(super.player, [this.call]);
  final ContractCall? call;
}

/// Hat den Talon genommen; [cards] sieht nur der Spieler selbst.
class ContractTalonTaken extends ContractEvent {
  const ContractTalonTaken(super.player, this.cards);
  final List<Card>? cards;
}

/// Hat zwei Karten abgelegt; [cards] sieht nur der Spieler selbst.
class ContractDiscarded extends ContractEvent {
  const ContractDiscarded(super.player, this.cards);
  final List<Card>? cards;
}

class ContractPlayed extends ContractEvent {
  const ContractPlayed(super.player, this.card, {this.meld = 0});
  final Card card;

  /// Augen der Ansage mit dieser Karte: 0, 20 oder 40.
  final int meld;
}

class ContractTrickWon extends ContractEvent {
  const ContractTrickWon(super.player);
}

/// Antwort auf die Frage nach Spritzen oder Zurückspritzen, bevor ausgespielt
/// wird.
class ContractDoubled extends ContractEvent {
  const ContractDoubled(super.player, {required this.said});

  /// Hat gespritzt; sonst „weiter“.
  final bool said;
}

/// Hat gemeldet, 66 Augen zu haben.
class ContractClaimed extends ContractEvent {
  const ContractClaimed(super.player);
}

/// Hat „Aufgelegt“ gerufen und die Karten offen hingelegt, weil das Spiel nicht
/// mehr zu verlieren sei. Damit ist die Runde vorbei.
class ContractLaidDown extends ContractEvent {
  const ContractLaidDown(
    super.player,
    this.hands, {
    required this.holds,
    this.beatenBy,
  });

  /// Was jeder Spieler noch auf der Hand hatte.
  final List<List<Card>> hands;

  /// Ob es stimmt, siehe [ContractProof].
  final bool holds;

  /// Wer sonst mit welcher Karte einen Stich macht; `null`, wenn nur die Augen
  /// nicht reichen.
  final (int, Card)? beatenBy;
}

/// Was in einer Runde gerade ansteht.
enum ContractStep { nameTrump, bid, discard, kontra, play, done }

/// Der Tisch für ein Spiel mit Ansagen: zu dritt mit Talon, zu viert in zwei
/// festen Paaren ohne Talon.
enum ContractSeats {
  three(players: 3, handSize: 6, talonSize: 2, quickTricks: 4),
  four(players: 4, handSize: 5, talonSize: 0, quickTricks: 3);

  const ContractSeats({
    required this.players,
    required this.handSize,
    required this.talonSize,
    required this.quickTricks,
  });

  /// Wirft [ArgumentError], wenn es das Spiel zu [players] nicht gibt.
  factory ContractSeats.of(int players) => values.firstWhere(
        (s) => s.players == players,
        orElse: () => throw ArgumentError.value(players, 'players'),
      );

  /// Karten, aus denen der Rufer den Trumpf wählt.
  static const int firstCards = 3;

  final int players;
  final int handSize;
  final int talonSize;

  /// In so vielen Stichen muss ein Schnapser ohne Ansage gelingen.
  final int quickTricks;

  /// Bis zu so vielen Stichen zählt [meld] bei einem Schnapser mit: Ein
  /// Zwanziger kostet einen Stich, ein Vierziger zwei.
  int quickTricksWith(int meld) => quickTricks - meld ~/ 20;

  bool get pairs => this == four;

  int next(int player) => (player + 1) % players;

  /// Ob [a] und [b] gemeinsam gewinnen. Zu viert sitzen Partner einander
  /// gegenüber, zu dritt spielt jeder für sich.
  bool together(int a, int b) => pairs ? (a - b).isEven : a == b;
}

/// Wie eine Runde ausgegangen ist.
class ContractResult {
  const ContractResult({
    required this.declarerWon,
    required this.points,
    required this.lastTrick,
  });
  final bool declarerWon;

  /// Für den Alleinspieler und seinen Partner oder für jeden Gegner.
  final int points;

  /// Niemand hat 66 gemeldet, der letzte Stich hat entschieden.
  final bool lastTrick;
}

/// Der offene Stand einer Runde Schnapsen mit Ansagen, auf jedem Gerät gleich
/// aus den Ereignissen berechnet.
class ContractBoard {
  ContractBoard(this.seats, {required this.caller}) : _turn = caller;

  factory ContractBoard.after(
    ContractSeats seats,
    int caller,
    Iterable<ContractEvent> events,
  ) =>
      events.fold(ContractBoard(seats, caller: caller), (b, e) => b..apply(e));

  final ContractSeats seats;

  /// Sitzt links vom Geber, bestimmt den Trumpf und spielt das normale Spiel.
  final int caller;

  ContractStep step = ContractStep.nameTrump;
  int _turn;

  /// Die Farbe des Rufers, auch wenn ein Spiel ohne Trumpf läuft.
  Suit? calledSuit;

  /// Hat der Rufer aufgeschlagen, liegt diese Karte offen vor ihm, bis die
  /// erste Karte ausgespielt wird. Sie gehört zu seiner Hand.
  Card? turnedUp;

  /// Das geltende Spiel. Ohne Ansage ist es das normale des Rufers.
  ContractCall call = Contract.normal.plain;
  Contract get contract => call.contract;
  late int declarer = caller;

  /// Letzte Äußerung jedes Spielers beim Ansagen: fehlt, solange er noch
  /// nichts gesagt hat; `null` ist „weiter“.
  final Map<int, ContractCall?> bids = {};

  /// Wer noch spritzen oder zurückspritzen darf, der Nächste zuerst.
  List<int> _mayDouble = const [];

  /// 1, nach dem Spritzen 2, nach dem Zurückspritzen 4.
  int factor = 1;

  /// Wer 66 gemeldet hat. Damit ist die Runde vorbei.
  int? claimedBy;

  /// Ob sich [claimedBy] verzählt hat.
  bool get claimFailed => switch (claimedBy) {
        null => false,
        final p => eyes(sideOf(p)) < schnapsenGoal,
      };

  /// Gesetzt, wenn der Alleinspieler aufgelegt hat. Damit ist die Runde vorbei.
  ContractLaidDown? laidDown;

  final List<ContractPlayed> trick = [];

  /// Stiche je Spieler.
  late final List<int> tricks = List.filled(seats.players, 0);
  final List<int> _eyes = [0, 0];

  /// Die Stiche jeder Seite der Reihe nach. Einsehbar sind alle eigenen, von der
  /// Gegenseite nur der erste.
  final List<List<List<Card>>> taken = [[], []];
  final List<List<int>> _melds = [[], []];

  ContractResult? result;

  Suit? get trump => contract.trumps ? calledSuit : null;

  /// Wer am Zug ist.
  int? get toMove => step == ContractStep.done ? null : _turn;

  /// Für wen die Stiche von [player] zählen: 0 ist der Alleinspieler, 1 sind
  /// alle, deren Stiche ihm schaden. Im normalen Spiel zu viert hilft ihm sein
  /// Partner; die Ansagen muss er selbst schaffen.
  int sideOf(int player) => player == declarer ||
          contract == Contract.normal && seats.together(player, declarer)
      ? 0
      : 1;

  /// Ob [player] mit dem Alleinspieler gewinnt und verliert.
  bool withDeclarer(int player) => seats.together(player, declarer);

  /// Der Partner des Alleinspielers setzt beim Bettler aus.
  bool sitsOut(int player) =>
      contract.goal == ContractGoal.noTrick &&
      player != declarer &&
      withDeclarer(player) &&
      step.index >= ContractStep.kontra.index;

  /// Karten in einem vollen Stich.
  int get trickSize => seats.pairs && contract.goal == ContractGoal.noTrick
      ? seats.players - 1
      : seats.players;

  int tricksOf(int side) => [
        for (var p = 0; p < seats.players; p++)
          if (sideOf(p) == side) tricks[p],
      ].fold(0, (a, b) => a + b);

  /// Ob [player] beim Anspielen 66 melden darf. Ohne Stich zählt noch nichts,
  /// und einen Schnapser meldet nur, wer ihn spielt.
  bool canClaim(int player) =>
      step == ContractStep.play &&
      trick.isEmpty &&
      contract.melds &&
      (contract == Contract.normal || player == declarer) &&
      tricksOf(sideOf(player)) > 0;

  /// Ob [player] „Aufgelegt“ rufen darf: der Alleinspieler, sooft er dran ist,
  /// auch mitten im Stich.
  bool canLayDown(int player) =>
      step == ContractStep.play &&
      player == _turn &&
      player == declarer &&
      contract.canLayDown;

  /// Augen aus Stichen und Ansagen. Ansagen zählen erst mit einem Stich und bei
  /// einem Schnapser nur, solange [meldCounts] gilt.
  /// Während der Runde zählt jeder selbst mit, das Spiel zeigt sie nicht.
  int eyes(int side) => tricksOf(side) == 0
      ? 0
      : _melds[side].where(meldCounts).fold(_eyes[side], (a, b) => a + b);

  /// Augen nur aus Stichen.
  int trickEyes(int side) => _eyes[side];

  /// Die Ansagen einer Seite, auch solche, die nicht mehr zählen.
  List<int> meldsOf(int side) => List.unmodifiable(_melds[side]);

  /// Ob eine Ansage von [meld] Augen beim jetzigen Stand der Stiche zählt.
  /// Bei einem Schnapser muss es zu dritt mit einem Vierziger in zwei, mit
  /// einem Zwanziger in drei und sonst in vier Stichen reichen, zu viert
  /// jeweils in einem weniger.
  bool meldCounts(int meld) =>
      contract.goal != ContractGoal.quick ||
      tricksOf(0) + tricksOf(1) <= seats.quickTricksWith(meld);

  /// Angesagte Augen, die noch auf den ersten Stich warten.
  int waitingMeld(int side) =>
      tricksOf(side) == 0 ? _melds[side].fold(0, (a, b) => a + b) : 0;

  /// Ob [player] noch ansagen oder erhöhen darf. Wer „weiter“ oder das normale
  /// Spiel gesagt hat, ist für diese Runde draußen.
  bool mayBid(int player) {
    if (!bids.containsKey(player)) return true;
    final last = bids[player];
    return last != null && last.contract != Contract.normal;
  }

  bool outbids(ContractCall c) => c.value > call.value;

  List<Card> get trickCards => [for (final p in trick) p.card];

  int _next(int player) {
    final p = seats.next(player);
    return sitsOut(p) ? seats.next(p) : p;
  }

  /// Der Reihe nach dürfen erst die Gegner spritzen.
  void _startDoubling() {
    step = ContractStep.kontra;
    _askToDouble([
      for (var i = 1; i < seats.players; i++)
        if (!withDeclarer((declarer + i) % seats.players))
          (declarer + i) % seats.players,
    ]);
  }

  void _askToDouble(List<int> players) {
    _mayDouble = players;
    if (players.isEmpty) {
      step = ContractStep.play;
      _turn = contract.trumps ? caller : declarer;
    } else {
      _turn = players.first;
    }
  }

  void apply(ContractEvent event) {
    final p = event.player;
    switch (event) {
      case ContractTrumpNamed(:final suit, :final turned):
        calledSuit = suit;
        turnedUp = turned;
        step = ContractStep.bid;
      case ContractBid(call: final c):
        bids[p] = c;
        if (step == ContractStep.discard) {
          call = c!;
          break;
        }
        if (c != null) {
          call = c;
          declarer = p;
        }
        final next = [
          for (var i = 1; i < seats.players; i++) (p + i) % seats.players,
        ].where((q) => q != declarer && mayBid(q)).firstOrNull;
        if (next != null) {
          _turn = next;
          break;
        }
        // Niemand kann die letzte Ansage noch überbieten.
        if (seats.talonSize > 0 && !call.fromHand) {
          step = ContractStep.discard;
          _turn = declarer;
        } else if (seats.pairs && contract.wholeSuit) {
          // Mit allen Karten einer Farbe gehen sicher alle Stiche ein.
          step = ContractStep.done;
          result = ContractResult(
            declarerWon: true,
            points: contract.points,
            lastTrick: false,
          );
        } else {
          _startDoubling();
        }
      case ContractTalonTaken():
        break;
      case ContractDiscarded():
        _startDoubling();
      case ContractDoubled(:final said):
        if (!said) {
          _askToDouble(_mayDouble.sublist(1));
          break;
        }
        factor *= 2;
        final partner = (declarer + 2) % seats.players;
        _askToDouble([
          if (factor == 2) ...[
            declarer,
            // Beim Bettler ist der Partner nicht dabei.
            if (seats.pairs && contract.goal != ContractGoal.noTrick) partner,
          ],
        ]);
      case ContractClaimed():
        claimedBy = p;
      case ContractLaidDown():
        laidDown = event;
      case ContractPlayed(:final meld):
        turnedUp = null;
        trick.add(event);
        if (meld > 0) _melds[sideOf(p)].add(meld);
        _turn = _next(p);
      case ContractTrickWon():
        for (final e in trick) {
          _eyes[sideOf(p)] += schnapsenEyes(e.card.rank);
        }
        taken[sideOf(p)].add(trickCards);
        trick.clear();
        tricks[p]++;
        _turn = p;
    }
    if (event is ContractClaimed ||
        event is ContractLaidDown ||
        event is ContractTrickWon ||
        contract.goal == ContractGoal.quick && event is ContractPlayed) {
      result = _decide(event);
      if (result != null) step = ContractStep.done;
    }
  }

  ContractResult? _decide(ContractEvent last) {
    final done = tricksOf(0) + tricksOf(1);
    final lost = tricksOf(1) > 0;
    ContractResult end(bool won, {int? points, bool lastTrick = false}) =>
        ContractResult(
          declarerWon: won,
          points: ((points ?? contract.points) + call.bonus) * factor,
          lastTrick: lastTrick,
        );
    if (last is ContractLaidDown) return end(last.holds);
    switch (contract.goal) {
      case ContractGoal.normal:
        final claimed = last is ContractClaimed;
        if (!claimed && done < seats.handSize) return null;
        final side = sideOf(last.player);
        final other = 1 - side;
        final enough = eyes(side) >= schnapsenGoal;
        if (claimed && !enough) {
          return end(side == 1, points: tricksOf(other) == 0 ? 3 : 2);
        }
        return end(
          side == 0,
          points: !enough
              ? 1
              : tricksOf(other) == 0
                  ? 3
                  : eyes(other) < 33
                      ? 2
                      : 1,
          lastTrick: !claimed,
        );
      case ContractGoal.noTrick:
        if (tricksOf(0) > 0) return end(false);
        return done == seats.handSize ? end(true) : null;
      case ContractGoal.quick:
        if (lost) return end(false);
        final enough = eyes(0) >= schnapsenGoal;
        if (last is ContractClaimed || done == seats.quickTricks) {
          return end(enough);
        }
        // Kann eine Ansage nach dem nächsten Stich nicht mehr zählen, gilt sie
        // auch ohne Melden.
        final lastChance =
            _melds[0].any((meld) => done == seats.quickTricksWith(meld));
        return enough && lastChance ? end(true) : null;
      case ContractGoal.allTricks:
        if (lost) return end(false);
        return done == seats.handSize ? end(true) : null;
    }
  }
}
