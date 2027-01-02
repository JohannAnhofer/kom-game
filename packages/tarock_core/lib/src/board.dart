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

/// Hat in der Ansagerunde etwas gesagt; leer heißt „Weiter“.
class TarockAnnounced extends TarockEvent {
  const TarockAnnounced(super.player, this.says);
  final List<TarockSay> says;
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

  /// Prämien ansagen und Kontra geben, reihum ab dem Spieler.
  announce,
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

  /// Was angesagt und kontriert wurde.
  final List<TarockClaim> claims = [];

  /// Was jeder in der Ansagerunde zuletzt gesagt hat; leer heißt „Weiter“.
  final List<List<TarockSay>?> said = List.filled(tarockPlayers, null);

  /// So viele haben hintereinander nichts angesagt.
  int _quiet = 0;

  /// Wer durch eine Ansage als Gegner des Spielers bekannt ist.
  final Set<int> defenders = {};

  /// Alle fertigen Stiche.
  final List<TarockTrick> tricks = [];

  /// Der laufende Stich.
  final List<TarockPlayed> trick = [];

  /// Was jeder noch auf der Hand hat, sobald alle aufgelegt haben.
  List<List<TarockCard>>? open;

  /// Wer den gerufenen König hat oder hatte, sobald es alle wissen.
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

  /// Auf welcher Seite [player] steht: `true` beim Spieler, `null`, wenn es
  /// noch nicht alle wissen.
  bool? attacks(int player) {
    if (player == declarer || player == partner) return true;
    return partnerKnown || defenders.contains(player) ? false : null;
  }

  TarockClaim? claimOf(TarockBonus? bonus) =>
      claims.where((c) => c.bonus == bonus).firstOrNull;

  /// Angesagte Karten und die Stiche, für die sie bestimmt sind, siehe
  /// [tarockKeepReserved].
  Map<TarockCard, int> get reserved => {
        for (final c in claims)
          if (c.bonus case final bonus?)
            if (bonus.isBird)
              bonus.card: bonus.trick
            else if (bonus == TarockBonus.kingUltimo)
              calledKing!: tarockTricks - 1,
      };

  /// Ob der Spieler noch einen Vogel ansagen muss.
  bool get needsBird =>
      step == TarockStep.announce &&
      contract == TarockContract.besserrufer &&
      toMove == declarer &&
      said[declarer!] == null;

  /// Was [player] mit dieser [hand] ansagen kann. Ein Gegner darf eine Prämie
  /// erst ansagen, wenn alle wissen, dass er einer ist, aber mit [says] auch
  /// gleich nach einem Kontra.
  List<TarockSay> saysOf(
    int player,
    List<TarockCard> hand, {
    Iterable<TarockSay> says = const [],
  }) {
    final attacks = this.attacks(player) ?? hand.contains(calledKing);
    final known =
        attacks || this.attacks(player) != null || says.any((s) => s.level > 0);
    return [
      for (final s in _raises(attacks)) s,
      if (known)
        for (final b in contract!.bonuses)
          if (claimOf(b) == null &&
              (!b.isBird || hand.contains(b.card)) &&
              (b != TarockBonus.kingUltimo || attacks && !kingInTalon))
            TarockSay(b, 0),
    ];
  }

  /// Worauf eine Seite Kontra, Rekontra oder Subkontra sagen kann.
  List<TarockSay> _raises(bool attacks) => [
        for (final c in [
          if (claimOf(null) == null)
            TarockClaim(null, declarer!, attacks: true),
          ...claims,
        ])
          if (c.level < TarockSay.maxLevel &&
              (c.attacks == attacks) == c.level.isOdd)
            TarockSay(c.bonus, c.level + 1),
      ];

  /// Was der Spieler am Zug von seiner [hand] legen darf.
  List<TarockCard> legalFor(List<TarockCard> hand) => tarockKeepReserved(
        tarockLegal(hand, [for (final p in trick) p.card], contract!),
        reserved,
        tricks.length,
      );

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
        _startAnnouncing();
      case TarockAnnounced(:final says):
        _announce(p, says);
      case TarockPlayed(:final card):
        trick.add(event);
        open?[p].remove(card);
        if (card == calledKing) {
          _know(p != declarer ? p : null);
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
      _startAnnouncing();
    } else {
      step = TarockStep.takeTalon;
      toMove = declarer;
    }
  }

  void _know(int? partner) {
    partnerKnown = true;
    this.partner = partner;
  }

  void _startAnnouncing() {
    if (!contract!.hasDeclarer) {
      _startPlay();
      return;
    }
    step = TarockStep.announce;
    _askFrom(declarer!);
  }

  void _announce(int p, List<TarockSay> says) {
    said[p] = says;
    _quiet = says.isEmpty ? _quiet + 1 : 0;
    for (final say in says) {
      final old = claimOf(say.bonus);
      // Wer etwas sagt, zeigt damit, auf welcher Seite er steht.
      final attacks = this.attacks(p) ??
          switch (old) {
            null => say.level == 0,
            final claim => claim.attacks == say.level.isEven,
          };
      if (this.attacks(p) == null) attacks ? _know(p) : defenders.add(p);
      if (old != null) {
        claims[claims.indexOf(old)] = old.raised();
      } else if (say.level == 0) {
        claims.add(TarockClaim(say.bonus, p, attacks: attacks));
      } else {
        claims.insert(0, TarockClaim(null, declarer!, attacks: true, level: 1));
      }
    }
    _askFrom((p + 1) % tarockPlayers);
  }

  /// Fragt ab [p] den Nächsten, der etwas ansagen könnte. Haben alle seit der
  /// letzten Ansage nichts mehr gesagt, beginnt das Spiel.
  void _askFrom(int p) {
    while (_quiet < tarockPlayers - (claims.isEmpty ? 0 : 1)) {
      // Ohne eine Seite, die alle kennen, kann jeder etwas sagen.
      final side = attacks(p);
      if (side == null ||
          _raises(side).isNotEmpty ||
          contract!.bonuses.any((b) => claimOf(b) == null)) {
        toMove = p;
        return;
      }
      _quiet++;
      p = (p + 1) % tarockPlayers;
    }
    _startPlay();
  }

  void _startPlay() {
    step = TarockStep.play;
    toMove = contract!.declarerLeads ? declarer : forehand;
  }
}
