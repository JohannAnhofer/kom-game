import 'package:card_core/card_core.dart';

import 'cards.dart';
import 'result.dart';
import 'rules.dart';

/// Ein Ereignis beim Königrufen.
sealed class TarockEvent {
  const TarockEvent(this.player);
  final int player;
}

/// Hat ein Spiel angesagt; `null` heißt „Weiter“.
class TarockBid extends TarockEvent {
  const TarockBid(super.player, this.contract);
  final TarockContract? contract;
}

/// Hat den König von [suit] gerufen.
class TarockCalled extends TarockEvent {
  const TarockCalled(super.player, this.suit);
  final Suit suit;
}

/// Der Talon liegt offen, zuerst die eine Hälfte, dann die andere.
class TarockTalonShown extends TarockEvent {
  const TarockTalonShown(super.player, this.cards);
  final List<TarockCard> cards;
}

/// Hat die Hälfte [half] des offenen Talons genommen, oder beim Sechserdreier
/// (`null`) den ganzen verdeckten.
class TarockTaken extends TarockEvent {
  const TarockTaken(super.player, this.half);
  final int? half;
}

/// Hat aufgegeben, weil der gerufene König im Talon liegt.
class TarockGaveUp extends TarockEvent {
  const TarockGaveUp(super.player);
}

/// Hat verlegt. In [cards] stehen nur die Karten, die man sehen darf: Tarock
/// werden offen verlegt.
class TarockDiscarded extends TarockEvent {
  const TarockDiscarded(super.player, this.cards);
  final List<TarockCard> cards;

  TarockDiscarded get open => TarockDiscarded(player, [
        for (final c in cards)
          if (c.isTarock) c,
      ]);
}

class TarockPlayed extends TarockEvent {
  const TarockPlayed(super.player, this.card);
  final TarockCard card;
}

/// Alle legen ihre Karten auf, siehe [TarockContract.open].
class TarockOpened extends TarockEvent {
  const TarockOpened(super.player, this.hands);

  /// Die Hände nach Plätzen.
  final List<List<TarockCard>> hands;
}

class TarockTrickWon extends TarockEvent {
  const TarockTrickWon(super.player);
}

/// Die Runde ist ausgezählt.
class TarockCounted extends TarockEvent {
  TarockCounted(this.result) : super(result.declarer);
  final TarockResult result;
}

enum TarockStep {
  bid,
  callKing,

  /// Eine Hälfte des offenen Talons wählen oder aufgeben.
  takeTalon,
  discard,
  play,
  done,
}

/// Der offene Stand einer Runde: alles, was jeder sieht. Entsteht aus den
/// Ereignissen, auf jedem Gerät gleich. Wer der Partner ist, steht erst hier,
/// wenn es alle wissen.
class TarockBoard {
  TarockBoard({required this.dealer}) : toMove = (dealer + 2) % tarockPlayers;

  factory TarockBoard.after(int dealer, Iterable<TarockEvent> events) =>
      events.fold(TarockBoard(dealer: dealer), (board, e) => board..apply(e));

  final int dealer;

  /// Sitzt rechts vom Geber, spielt meist aus und darf als Einzige die kleinen
  /// Spiele spielen. Sie sagt am Anfang „Vorhand“, deshalb beginnt der Nächste
  /// mit dem Bieten.
  int get forehand => (dealer + 1) % tarockPlayers;

  TarockStep step = TarockStep.bid;

  /// Wer dran ist; `null`, wenn der Stich voll oder die Runde vorbei ist.
  int? toMove;

  /// Das höchste Gebot und danach das Spiel.
  TarockContract? contract;
  int? declarer;
  final Set<int> passed = {};

  /// Was jeder zuletzt geboten hat.
  final List<TarockContract?> bids = List.filled(tarockPlayers, null);

  /// Die Farbe des gerufenen Königs.
  Suit? called;

  /// Der offene Talon; leer, wenn er verdeckt ist.
  List<TarockCard> talon = const [];

  /// Die Hälfte, die der Spieler genommen hat.
  int? half;

  /// Offen verlegte Karten.
  List<TarockCard> discarded = const [];

  /// Alle fertigen Stiche.
  final List<TarockTrick> tricks = [];

  /// Der laufende Stich.
  final List<TarockPlayed> trick = [];

  /// Was jeder noch auf der Hand hat, sobald alle aufgelegt haben.
  List<List<TarockCard>>? open;

  /// Wer den gerufenen König hatte, sobald er gefallen ist.
  int? partner;

  /// Ob alle wissen, wer zu wem gehört.
  bool partnerKnown = false;

  TarockResult? result;

  TarockCard? get calledKing => called == null ? null : tarockCard(called!, 8);

  /// Ob der gerufene König im offenen Talon liegt.
  bool get kingInTalon => calledKing != null && talon.contains(calledKing);

  List<TarockCard> halfOf(int index) =>
      talon.sublist(index * tarockHalf, (index + 1) * tarockHalf);

  /// Was die Gegner vom offenen Talon bekommen haben.
  List<TarockCard> get leftTalon =>
      half == null || talon.isEmpty ? const [] : halfOf(1 - half!);

  int tricksOf(int player) => tricks.where((t) => t.winner == player).length;

  /// Wer den Stich gerade gewinnt.
  TarockPlayed? get winning => trick.isEmpty
      ? null
      : trick[tarockWinner(
          [for (final p in trick) p.card],
          suitsOnly: contract!.suitsOnly,
        )];

  /// Was der Spieler am Zug bieten darf; `null` heißt „Weiter“.
  List<TarockContract?> get options =>
      step == TarockStep.bid && toMove != null ? _optionsOf(toMove!) : const [];

  /// Alle anderen haben gepasst: Die Vorhand sucht sich ein Spiel aus.
  bool get isForehandsChoice =>
      declarer == null && passed.length == tarockPlayers - 1;

  List<TarockContract?> _optionsOf(int player) {
    if (isForehandsChoice) return TarockContract.values;
    final best = contract;
    // Wer weiter vorne sitzt, braucht nur gleich viel zu bieten.
    final ahead = declarer != null && _rank(player) < _rank(declarer!);
    return [
      null,
      for (final c in TarockContract.values)
        if (!c.forehandOnly &&
            (best == null ||
                c.index > best.index ||
                ahead && c.index == best.index))
          c,
    ];
  }

  int _rank(int player) => (player - forehand) % tarockPlayers;

  void apply(TarockEvent event) {
    final p = event.player;
    switch (event) {
      case TarockBid(:final contract):
        _bid(p, contract);
      case TarockCalled(:final suit):
        called = suit;
        _afterCall();
      case TarockTalonShown(:final cards):
        talon = cards;
        step = TarockStep.takeTalon;
        toMove = p;
        if (kingInTalon) partnerKnown = true;
      case TarockTaken(:final half):
        this.half = half;
        step = TarockStep.discard;
        toMove = p;
      case TarockGaveUp():
        step = TarockStep.done;
        toMove = null;
      case TarockDiscarded(:final cards):
        discarded = [
          for (final c in cards)
            if (c.isTarock) c,
        ];
        _startPlay();
      case TarockPlayed(:final card):
        trick.add(event);
        open?[p].remove(card);
        if (card == calledKing) {
          partnerKnown = true;
          if (p != declarer) partner = p;
        }
        toMove = trick.length < tarockPlayers ? (p + 1) % tarockPlayers : null;
      case TarockOpened(:final hands):
        open = [for (final h in hands) List.of(h)];
      case TarockTrickWon():
        tricks.add((
          cards: [for (final t in trick) (t.player, t.card)],
          winner: p,
        ));
        trick.clear();
        final over = tricks.length == tarockTricks ||
            contract!.isLostWith(tricksOf(declarer!));
        toMove = over ? null : p;
        if (toMove == null) step = TarockStep.done;
      case TarockCounted(result: final counted):
        result = counted;
        partner = counted.partner;
        partnerKnown = true;
        step = TarockStep.done;
        toMove = null;
    }
  }

  void _bid(int p, TarockContract? bid) {
    if (bid == null) {
      passed.add(p);
    } else {
      bids[p] = contract = bid;
      declarer = p;
    }
    if (declarer == null || passed.length < tarockPlayers - 1) {
      for (var i = 1; i < tarockPlayers; i++) {
        final next = (p + i) % tarockPlayers;
        if (passed.contains(next) || next == declarer) continue;
        if (_optionsOf(next).length > 1) {
          toMove = next;
          return;
        }
        // Höher geht es nicht mehr.
        passed.add(next);
      }
    }
    if (contract!.calls) {
      step = TarockStep.callKing;
      toMove = declarer;
    } else {
      partnerKnown = true;
      _afterCall();
    }
  }

  /// Nach Gebot und Ruf: Talon oder gleich ausspielen. Den Talon deckt erst das
  /// nächste Ereignis auf.
  void _afterCall() {
    if (contract!.exchange == 0) {
      _startPlay();
    } else {
      step = TarockStep.takeTalon;
      toMove = declarer;
    }
  }

  void _startPlay() {
    step = TarockStep.play;
    toMove = contract!.declarerLeads ? declarer : forehand;
  }
}
