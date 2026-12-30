import 'package:schnapsen_core/schnapsen_core.dart';

import 'card_sounds.dart' show CardSound;
import 'card_table_controller.dart';
import 'hosted_table_controller.dart';
import 'schnapsen_controller.dart' show pairMeld;
import 'widgets/playing_card.dart' show suitName;

/// Ein Tisch mit Schnapsen mit Ansagen, zu dritt oder zu viert.
class ContractController extends HostedTableController<ContractSnapshot> {
  ContractController({
    required super.first,
    required super.send,
    super.onNextRound,
    super.onRoundEnd,
    super.pace,
    super.watching,
  });

  /// Der abgespielte Stand der Runde.
  late ContractBoard board;

  /// So viele Karten auf dem Tisch gehören zu fertigen Stichen. Nur beim
  /// offenen Bettler bleiben sie liegen.
  int settled = 0;

  /// Die eigene Hand, wie sie gerade zu sehen ist.
  List<Card> _hand = const [];

  /// Das Spiel, das der Mensch gleich ansagen will.
  ContractCall? chosen;

  /// Ob er gerade ein höheres Spiel aussucht, statt abzulegen.
  bool raising = false;

  /// Ob er gerade gefragt wird, ob er wirklich 66 melden will.
  bool confirmingClaim = false;

  /// Ob er gerade gefragt wird, ob er wirklich auflegen will.
  bool confirmingLayDown = false;

  List<int> get scores => shown.scores;
  int get dealer => received.dealer;

  /// Zu viert spielen zwei Paare.
  bool get pairs => board.seats.pairs;

  /// Die eigene Seite: 0 beim Alleinspieler, sonst 1. Für Zuschauer die des
  /// Alleinspielers oder zu viert die von Platz 0.
  int get ownSide =>
      watching && !pairs || board.withDeclarer(watching ? 0 : human) ? 0 : 1;

  bool get _yours => stage == TableStage.yourTurn;

  /// Was der Mensch gerade zu tun hat, sonst `null`.
  ContractStep? get task => _yours ? board.step : null;

  @override
  List<Card> get hand => _hand;

  @override
  List<Card> get sortedHand => schnapsenSorted(hand);

  @override
  Object handGroup(Card card) => card.suit;

  @override
  bool get canSelect => switch (task) {
    ContractStep.nameTrump || ContractStep.discard || ContractStep.play => true,
    _ => false,
  };

  @override
  Set<Card> get playableCards => switch (task) {
    ContractStep.play =>
      board.contract.legal(hand, board.trickCards, board.trump).toSet(),
    ContractStep.discard => contractDiscardable(board, hand).toSet(),
    ContractStep.nameTrump ||
    ContractStep.bid ||
    ContractStep.kontra => hand.toSet(),
    ContractStep.done || null => const {},
  };

  /// Was der Mensch ansagen oder worauf er nach dem Talon erhöhen darf.
  List<ContractCall> get biddable =>
      _yours ? contractBiddable(board, human, hand) : const [];

  bool get canRaise => task == ContractStep.discard && biddable.isNotEmpty;

  /// Ob sich das gewählte Spiel mit und ohne Talon ansagen lässt.
  bool get canSwitchTalon =>
      chosen != null &&
      biddable.where((c) => c.contract == chosen!.contract).length == 2;

  /// Ob 66 gemeldet werden darf, ob es stimmt oder nicht. Mit einem gewählten
  /// Paar zählt dessen Ansage schon mit.
  bool get canClaim =>
      _yours && board.canClaim(human) && (selected.isEmpty || selectedMeld > 0);

  /// Ob der Mensch „Aufgelegt“ rufen darf, ob es stimmt oder nicht.
  bool get canLayDown => _yours && board.canLayDown(human);

  /// Die Karte, die den Stich gerade gewinnt.
  TablePlay? get winning {
    if (board.laidDown != null) return null;
    final trick = pile.sublist(settled);
    if (trick.isEmpty) return null;
    final cards = [for (final p in trick) p.cards.single];
    return trick[board.contract.winner(cards, board.trump)];
  }

  /// Was die gewählte Karte beim Ausspielen ansagt: 0, 20 oder 40.
  int get selectedMeld => task != ContractStep.play || selected.isEmpty
      ? 0
      : contractMeld(board, selected.single, hand);

  /// Ob die Auswahl für den nächsten Zug reicht.
  bool get canConfirm => switch (task) {
    ContractStep.discard => selected.length == board.seats.talonSize,
    ContractStep.nameTrump || ContractStep.play => selected.length == 1,
    _ => false,
  };

  @override
  void toggle(Card card) {
    if (!canSelect || !playableCards.contains(card)) return;
    confirmingClaim = confirmingLayDown = raising = false;
    chosen = null;
    if (task == ContractStep.discard) {
      if (!selected.remove(card)) {
        if (canConfirm) selected.remove(selected.first);
        selected.add(card);
      }
    } else if (selected.contains(card)) {
      // Der zweite Tipp auf eine Karte legt sie.
      if (task == ContractStep.play) {
        confirm();
        return;
      }
      selected.clear();
    } else {
      selected
        ..clear()
        ..add(card);
    }
    notifyListeners();
  }

  /// Führt den Zug mit den gewählten Karten aus. Bei einer Ansage kommt vorher
  /// die Frage, ob damit auch 66 gemeldet wird: Danach wären schon die anderen
  /// dran.
  void confirm() {
    if (selectedMeld > 0 && canClaim) {
      askToClaim(true);
    } else {
      _confirm();
    }
  }

  /// Sagt das gewählte Paar an, ohne 66 zu melden.
  void onlyMeld() {
    confirmingClaim = false;
    _confirm();
  }

  void _confirm() {
    if (!canConfirm) return;
    final cards = selected.toList();
    _submit(switch (task!) {
      ContractStep.nameTrump => ContractMove.trump(cards.single),
      ContractStep.discard => ContractMove.discard(cards),
      _ => ContractMove.play(cards.single),
    });
  }

  /// Lässt die vierte Karte den Trumpf bestimmen.
  void turnUp() {
    if (task == ContractStep.nameTrump) _submit(ContractMove.trump());
  }

  /// Wählt ein Spiel oder nimmt die Wahl zurück. Überbietet es nur ohne Talon,
  /// gilt es gleich so.
  void choose(Contract contract) {
    chosen = chosen?.contract == contract
        ? null
        : biddable.where((c) => c.contract == contract).firstOrNull;
    notifyListeners();
  }

  /// Wechselt beim gewählten Spiel zwischen mit und ohne Talon.
  void switchTalon() {
    if (!canSwitchTalon) return;
    chosen = ContractCall(chosen!.contract, fromHand: !chosen!.fromHand);
    notifyListeners();
  }

  /// Sagt das gewählte Spiel an, ohne Wahl „weiter“.
  void bid() {
    if (task == ContractStep.bid || raising && chosen != null) {
      _submit(ContractMove.bid(chosen));
    }
  }

  /// Öffnet oder schließt die Auswahl der höheren Spiele.
  void askToRaise(bool ask) {
    raising = ask && canRaise;
    chosen = null;
    notifyListeners();
  }

  /// Spritzt oder spritzt zurück; ohne [said] „weiter“.
  void kontra({required bool said}) {
    if (task == ContractStep.kontra) _submit(ContractMove.kontra(said: said));
  }

  /// Fragt nach, ob wirklich 66 gemeldet werden sollen, oder lässt es bleiben.
  void askToClaim(bool ask) {
    confirmingClaim = ask && canClaim;
    notifyListeners();
  }

  void claim() {
    if (canClaim && confirmingClaim) {
      _submit(ContractMove.claim(selected.firstOrNull));
    }
  }

  /// Fragt nach, ob wirklich aufgelegt werden soll, oder lässt es bleiben.
  void askToLayDown(bool ask) {
    confirmingLayDown = ask && canLayDown;
    notifyListeners();
  }

  void layDown() {
    if (canLayDown && confirmingLayDown) _submit(const ContractMove.layDown());
  }

  void _submit(ContractMove move) {
    selected.clear();
    chosen = null;
    confirmingClaim = confirmingLayDown = raising = false;
    submit((at) => ContractMoveMessage(at, move));
  }

  @override
  ContractSnapshot parse(Map<String, Object?> body) =>
      ContractSnapshot.fromJson(body);

  @override
  List<SeatInfo> seatsOf(ContractSnapshot table) => table.seats;

  @override
  int roundOf(ContractSnapshot table) => table.roundNumber;

  @override
  List<ContractEvent> eventsOf(ContractSnapshot table) => table.events;

  @override
  void clearTable() {
    super.clearTable();
    settled = 0;
  }

  @override
  void setUpRound(ContractSnapshot table) {
    final seats = table.format;
    board = ContractBoard(seats, caller: table.caller);
    _hand = [...table.dealt.take(ContractSeats.firstCards)];
    chosen = null;
    confirmingClaim = confirmingLayDown = raising = false;
    dealtHandSize = seats.handSize + seats.talonSize;
    handSizes = List.filled(seats.players, seats.handSize);
  }

  @override
  void introduceRound(ContractSnapshot table) {
    active = table.caller;
    message = _does(
      table.caller,
      tr('bestimmst den Trumpf', 'name trumps'),
      tr('bestimmt den Trumpf', 'names trumps'),
    );
  }

  /// „Resi spielt Gang“.
  String get _playsContract {
    final what = switch (board.call) {
      ContractCall(contract: Contract.normal, :final fromHand) =>
        pairs
            ? tr('normal', 'a normal game')
            : fromHand
            ? tr('allein ohne Talon', 'alone without talon')
            : tr('allein', 'alone'),
      final call => call.label,
    };
    return _does(
      board.declarer,
      tr('spielst $what', 'play $what'),
      tr('spielt $what', 'plays $what'),
    );
  }

  /// „Du sagst“ oder „Resi sagt“.
  String _does(int player, String you, String other) =>
      player == human ? tr('Du $you', 'You $you') : '${nameOf(player)} $other';

  @override
  void enqueue(ContractEvent event) {
    final p = event.player;
    final time = contractShowTime(event).inMilliseconds;
    switch (event) {
      case ContractTrumpNamed(:final suit, :final turned):
        addStep(time, () {
          board.apply(event);
          active = p;
          // Erst jetzt bekommen alle den Rest ihrer Karten.
          _hand = [...received.dealt];
          makeSound(CardSound.deal);
          final name = suitName(suit);
          message = turned == null
              ? _does(
                  p,
                  tr('rufst $name', 'call $name'),
                  tr('ruft $name', 'calls $name'),
                )
              : _does(
                  p,
                  tr('schlägst auf: $name', 'turn up: $name'),
                  tr('schlägt auf: $name', 'turns up: $name'),
                );
        });
      case ContractBid(:final call):
        addStep(time, () {
          final raises = board.step == ContractStep.discard;
          board.apply(event);
          active = p;
          if (raises) {
            message = _does(
              p,
              tr('erhöhst auf ${call!.label}', 'raise to ${call.label}'),
              tr('erhöht auf ${call.label}', 'raises to ${call.label}'),
            );
            return;
          }
          // Mit Talon sagt das erst, wer ihn nimmt.
          message = switch (board.step) {
            ContractStep.bid || ContractStep.discard =>
              '${nameOf(p)}: ${call?.label ?? tr('weiter', 'pass')}',
            _ => _playsContract,
          };
          _remarkOnResult();
        });
      case ContractTalonTaken(:final cards):
        addStep(time, () {
          board.apply(event);
          active = p;
          // Nach der Runde sind auch die Karten der anderen dabei.
          if (p == human && cards != null) {
            _hand = [..._hand, ...cards];
            freshCards = cards.toSet();
          }
          makeSound(CardSound.draw);
          message = _playsContract;
        });
      case ContractDiscarded(:final cards):
        addStep(time, () {
          board.apply(event);
          freshCards = const {};
          message = null;
          makeSound(CardSound.play);
          if (p != human || cards == null) return;
          _hand = [
            for (final c in _hand)
              if (!cards.contains(c)) c,
          ];
        });
      case ContractDoubled(:final said):
        addStep(time, () {
          board.apply(event);
          active = p;
          if (!said) return;
          final what = board.factor == 2
              ? tr(
                  'spritzt: doppelt',
                  '${p == human ? 'double' : 'doubles'}: counts ×2',
                )
              : tr(
                  'spritzt zurück: vierfach',
                  '${p == human ? 'redouble' : 'redoubles'}: counts ×4',
                );
          message = '${nameOf(p)} $what';
        });
      case ContractClaimed():
        addStep(time, () {
          board.apply(event);
          active = p;
          message = _does(
            p,
            tr('meldest 66', 'claim 66'),
            tr('meldet 66', 'claims 66'),
          );
          _remarkOnResult();
        });
      case ContractLaidDown(:final hands):
        addStep(time, () {
          board.apply(event);
          active = p;
          if (p == human) _hand = const [];
          // Die offenen Karten kommen an die Stelle des angefangenen Stichs.
          pile.clear();
          addToPile(p, schnapsenSorted(hands[p]));
          message = tr('${nameOf(p)}: Aufgelegt!', '${nameOf(p)}: laid down!');
          _remarkOnResult();
        });
      case ContractPlayed(:final card, :final meld):
        addStep(time, () {
          final led = board.trick.firstOrNull?.card;
          board.apply(event);
          active = p;
          if (p == human) _hand = [..._hand]..remove(card);
          addToPile(p, [card], meld: pairMeld(card, meld));
          message = meld == 0
              ? null
              : _does(
                  p,
                  tr('sagst $meld an', 'declare $meld'),
                  tr('sagt $meld an', 'declares $meld'),
                );
          notePlay([card]);
          if (meld > 0) {
            remark(TauntOccasion.melded, [p]);
          } else if (led != null &&
              led.suit != board.trump &&
              card.suit == board.trump &&
              winning!.player == p) {
            remark(TauntOccasion.trumped, [p]);
          }
          _remarkOnResult();
        });
      case ContractTrickWon():
        addStep(time - 600, () {
          board.apply(event);
          active = null;
          final helps = pairs && board.contract == Contract.normal;
          final partner = (p + 2) % 4;
          message = p == human
              ? tr('Dein Stich', 'Your trick')
              : helps && partner == human
              ? tr(
                  'Stich für euch durch ${nameOf(p)}',
                  'Trick for you both, won by ${nameOf(p)}',
                )
              : tr('Stich für ${nameOf(p)}', 'Trick for ${nameOf(p)}');
          if (board.result == null) {
            remark(TauntOccasion.trickWon, [p]);
            if (helps) remark(TauntOccasion.partnerTrick, [partner]);
          }
          _remarkOnResult();
        });
        // Erst beim Abspielen steht fest, welches Spiel läuft.
        addStep(480, () {
          if (!board.contract.open) sweepTo = p;
        });
        addStep(120, () {
          message = null;
          if (!board.contract.open) {
            pile.clear();
            sweepTo = null;
          } else if (board.result == null) {
            // Der letzte Stich bleibt hervorgehoben.
            settled = pile.length;
          }
        });
    }
  }

  void _remarkOnResult() {
    final result = board.result;
    if (result == null) return;
    bool won(int p) => board.withDeclarer(p) == result.declarerWon;
    final players = [for (var p = 0; p < playerCount; p++) p];
    remark(TauntOccasion.duelWon, players.where(won));
    remark(TauntOccasion.duelLost, players.where((p) => !won(p)));
  }

  @override
  void settle(ContractSnapshot table) {
    if (table.phase == SchnapsenPhase.playing) {
      awaitMove(board.toMove);
      if (table.events.isNotEmpty) message = null;
    } else {
      endRound(matchOver: table.phase == SchnapsenPhase.matchOver);
    }
  }
}
