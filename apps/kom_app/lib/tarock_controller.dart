import 'package:tarock_core/tarock_core.dart';

import 'card_sounds.dart' show CardSound;
import 'card_table_controller.dart';
import 'trick_table_controller.dart';
import 'widgets/playing_card.dart' show cardName;

/// „Pagat“, „Kontra“ oder „Kontra Pagat“.
String tarockSayName(TarockSay say) => [
  if (say.level > 0) tarockRaises[say.level - 1],
  ?say.bonus?.label,
].join(' ');

/// So heißen die Verdopplungen, auch auf Englisch.
const tarockRaises = ['Kontra', 'Rekontra', 'Subkontra'];

/// Ein Tisch mit Königrufen.
class TarockController
    extends TrickTableController<TarockSnapshot, TarockCard> {
  TarockController({
    required super.first,
    required super.send,
    super.onNextRound,
    super.onRoundEnd,
    super.pace,
    super.quickSelect,
    super.watching,
  });

  /// Der abgespielte Stand der Runde.
  late TarockBoard board;

  /// Die eigene Hand, wie sie gerade zu sehen ist.
  List<TarockCard> _hand = const [];

  // Was der Mensch gerade ausgesucht, aber noch nicht bestätigt hat.
  TarockContract? chosenContract;
  Suit? chosenKing;
  int? chosenHalf;
  final Set<TarockSay> chosenSays = {};

  TarockRules get rules => received.rules;
  List<int> get scores => shown.scores;
  int get dealer => received.dealer;

  /// Was der Mensch gerade zu tun hat, sonst `null`.
  TarockStep? get task => stage == TableStage.yourTurn ? board.step : null;

  /// Gespielt wird gegen den Uhrzeigersinn: Der Nächste sitzt rechts.
  @override
  List<int> get seating => const [0, 3, 2, 1];

  @override
  List<TarockCard> get hand => _hand;

  @override
  List<TarockCard> get sortedHand => tarockSorted(_hand);

  @override
  bool get canSelect => task == TarockStep.play || task == TarockStep.discard;

  @override
  Set<TarockCard> get playableCards => switch (task) {
    TarockStep.play => board.legalFor(_hand).toSet(),
    TarockStep.discard => tarockDiscardable(
      _hand,
      _exchange,
      keepBird: _keepBird,
    ).toSet(),
    // Beim Bieten soll man die Hand in Ruhe ansehen können.
    TarockStep.bid ||
    TarockStep.callKing ||
    TarockStep.takeTalon ||
    TarockStep.announce => _hand.toSet(),
    TarockStep.done || null => const {},
  };

  int get _exchange => board.contract!.exchange;
  bool get _keepBird => board.contract == TarockContract.besserrufer;

  /// Tarock sticht jede Farbe, außer beim Farbensolo.
  @override
  Suit? get trump => board.contract?.suitsOnly ?? false ? null : Suit.none;

  @override
  TablePlay<TarockCard>? get winning => pile.isEmpty
      ? null
      : pile[tarockWinner([
          for (final p in pile) p.cards.single,
        ], suitsOnly: board.contract!.suitsOnly)];

  /// Ob [player] zum Spieler gehört, so weit man es von diesem Platz aus wissen
  /// kann. `null` heißt: noch geheim, oder jeder spielt für sich.
  bool? attacks(int player) {
    if (!(board.contract?.hasDeclarer ?? false)) return null;
    if (player == board.declarer) return true;
    if (board.attacks(player) case final known?) return known;
    if (watching) return null;
    // Wer den gerufenen König selbst hat, kennt alle Seiten.
    final king = board.calledKing;
    if (_hand.contains(king)) return player == human;
    return player == human ? false : null;
  }

  /// Ob [player] mit dem Menschen zusammen spielt; `null`, solange man es nicht
  /// weiß.
  bool? isFriend(int player) => switch ((attacks(player), attacks(human))) {
    (final a?, final b?) when !watching => a == b,
    _ => null,
  };

  // --- Eigene Züge ---------------------------------------------------------

  /// Was der Mensch ansagen darf.
  List<TarockContract> get biddable => task == TarockStep.bid
      ? [
          for (final c in board.options)
            if (c != null && tarockCanBid(c, _hand)) c,
        ]
      : const [];

  /// Ob er auch „Weiter“ sagen darf. Als Vorhand muss er am Ende etwas spielen.
  bool get canPass => task == TarockStep.bid && board.options.contains(null);

  void chooseContract(TarockContract contract) {
    if (!biddable.contains(contract)) return;
    chosenContract = chosenContract == contract ? null : contract;
    notifyListeners();
  }

  /// Sagt das gewählte Spiel an, ohne Wahl „Weiter“.
  void bid() {
    if (chosenContract != null || canPass) {
      _submit(TarockMove.bid(chosenContract));
    }
  }

  void chooseKing(Suit suit) {
    if (task != TarockStep.callKing) return;
    chosenKing = chosenKing == suit ? null : suit;
    notifyListeners();
  }

  void callKing() {
    if (chosenKing case final suit?) _submit(TarockMove.callKing(suit));
  }

  void chooseHalf(int half) {
    if (task != TarockStep.takeTalon) return;
    chosenHalf = chosenHalf == half ? null : half;
    notifyListeners();
  }

  void takeHalf() {
    if (chosenHalf case final half?) _submit(TarockMove.takeHalf(half));
  }

  bool get canGiveUp => task == TarockStep.takeTalon && board.kingInTalon;

  void giveUp() {
    if (canGiveUp) _submit(const TarockMove.giveUp());
  }

  /// Was der Mensch ansagen kann. Ein Gegner, den noch niemand kennt, sieht
  /// Prämien erst, wenn er ein Kontra gewählt hat.
  List<TarockSay> get sayable => task == TarockStep.announce
      ? board.saysOf(human, _hand, says: chosenSays)
      : const [];

  void toggleSay(TarockSay say) {
    if (!sayable.contains(say)) return;
    if (!chosenSays.remove(say)) chosenSays.add(say);
    chosenSays.retainAll(sayable);
    notifyListeners();
  }

  bool get canAnnounce =>
      task == TarockStep.announce &&
      (!board.needsBird || chosenSays.any((s) => s.bonus?.isBird ?? false));

  /// Sagt das Gewählte an, ohne Wahl „Weiter“.
  void announce() {
    if (canAnnounce) _submit(TarockMove.announce(chosenSays.toList()));
  }

  /// Wie viele Karten noch zum Verlegen fehlen.
  int get discardsLeft =>
      task == TarockStep.discard ? _exchange - selected.length : 0;

  bool get canDiscard =>
      task == TarockStep.discard &&
      tarockDiscardError(
            _hand,
            selected.toList(),
            _exchange,
            keepBird: _keepBird,
          ) ==
          null;

  void discard() {
    if (canDiscard) _submit(TarockMove.discard(selected.toList()));
  }

  @override
  void toggle(TarockCard card) {
    if (task != TarockStep.discard) {
      if (canSelect) super.toggle(card);
      return;
    }
    if (!playableCards.contains(card)) return;
    if (!selected.remove(card)) {
      if (selected.length == _exchange) selected.remove(selected.first);
      selected.add(card);
    }
    notifyListeners();
  }

  @override
  void submitCard(TarockCard card) => _submit(TarockMove.play(card));

  void _submit(TarockMove move) {
    _clearChoice();
    submit((at) => MoveMessage(at, move.action, move.cards));
  }

  void _clearChoice() {
    selected.clear();
    chosenContract = null;
    chosenKing = null;
    chosenHalf = null;
    chosenSays.clear();
  }

  // --- Was die Tischleitung schickt ----------------------------------------

  @override
  TarockSnapshot parse(Map<String, Object?> body) =>
      TarockSnapshot.fromJson(body);

  /// Alle Karten, die der Mensch in dieser Runde schon hatte.
  Set<TarockCard> get _everHeld => {
    ...received.hand,
    for (final e in received.events)
      if (e.player == human)
        ...switch (e) {
          TarockPlayed(:final card) => [card],
          TarockDiscarded(:final cards) => cards,
          _ => const [],
        },
  };

  @override
  void setUpRound(TarockSnapshot table) {
    board = TarockBoard(dealer: table.dealer);
    _clearChoice();
    // Was aus dem offenen Talon kam, hatte er am Anfang noch nicht.
    final later = TarockBoard.after(table.dealer, table.events);
    final taken = later.declarer == human && later.half != null
        ? later.halfOf(later.half!)
        : const <TarockCard>[];
    _hand = [
      for (final c in _everHeld)
        if (!taken.contains(c)) c,
    ];
    dealtHandSize = tarockTricks;
    handSizes = List.filled(tarockPlayers, tarockTricks);
  }

  @override
  void introduceRound(TarockSnapshot table) {
    active = board.forehand;
    message = does(
      board.forehand,
      tr('bist Vorhand', 'are forehand'),
      tr('ist Vorhand', 'is forehand'),
    );
  }

  @override
  void awaitMove(int? player) {
    super.awaitMove(player);
    if (task != TarockStep.discard) return;
    // Was auf jeden Fall wegmuss, ist schon gewählt.
    final plain = [
      for (final c in playableCards)
        if (!c.isTarock) c,
    ];
    if (plain.length <= _exchange) selected.addAll(plain);
  }

  @override
  void enqueue(TarockEvent event) {
    final p = event.player;
    final time = tarockShowTime(event).inMilliseconds;
    switch (event) {
      case TarockBid(:final contract):
        addStep(time, () {
          board.apply(event);
          active = p;
          message = '${nameOf(p)}: ${contract?.label ?? tr('weiter', 'pass')}';
          if (board.step == TarockStep.bid) return;
          final what = board.contract!.label;
          message = does(
            board.declarer!,
            tr('spielst $what', 'play $what'),
            tr('spielt $what', 'plays $what'),
          );
        });
      case TarockCalled(:final suit):
        addStep(time, () {
          board.apply(event);
          active = p;
          final king = cardName(tarockCard(suit, 8));
          message = does(
            p,
            tr('rufst $king', 'call the $king'),
            tr('ruft $king', 'calls the $king'),
          );
        });
      case TarockTalonShown():
        addStep(time, () {
          board.apply(event);
          active = p;
          makeSound(CardSound.draw);
          message = board.kingInTalon
              ? tr(
                  'Der gerufene König liegt im Talon',
                  'The called king is in the talon',
                )
              : tr('Der Talon liegt offen', 'The talon is face up');
        });
      case TarockTaken():
        addStep(time, () {
          board.apply(event);
          active = p;
          final count = _exchange;
          handSizes[p] += count;
          if (p == human) {
            final had = _hand.toSet();
            freshCards = _everHeld.difference(had);
            _hand = [..._hand, ...freshCards];
            dealtHandSize = tarockTricks + count;
          }
          makeSound(CardSound.draw);
          message = does(
            p,
            tr('nimmst $count Karten', 'take $count cards'),
            tr('nimmt $count Karten', 'takes $count cards'),
          );
        });
      case TarockGaveUp():
        addStep(time, () {
          board.apply(event);
          active = p;
          message = does(
            p,
            tr('gibst auf', 'give up'),
            tr('gibt auf', 'gives up'),
          );
        });
      case TarockDiscarded(:final cards):
        addStep(time, () {
          board.apply(event);
          freshCards = const {};
          handSizes[p] = tarockTricks;
          dealtHandSize = tarockTricks;
          if (p == human) {
            _hand = [
              for (final c in _hand)
                if (!cards.contains(c)) c,
            ];
          }
          makeSound(CardSound.play);
          // Tarock muss man herzeigen.
          final open = board.discarded.map(cardName).join(', ');
          message = open.isEmpty
              ? null
              : does(
                  p,
                  tr('verlegst offen: $open', 'discard face up: $open'),
                  tr('verlegt offen: $open', 'discards face up: $open'),
                );
        });
      case TarockAnnounced(:final says):
        addStep(time, () {
          board.apply(event);
          active = p;
          final what = says.isEmpty
              ? tr('weiter', 'pass')
              : says.map(tarockSayName).join(', ');
          message = '${nameOf(p)}: $what';
        });
      case TarockPlayed(:final card):
        addStep(time, () {
          final before = led;
          board.apply(event);
          active = p;
          if (p == human) _hand = [..._hand]..remove(card);
          addToPile(p, [card]);
          notePlay([card]);
          message = card != board.calledKing
              ? null
              : p == board.declarer
              ? does(
                  p,
                  tr('spielst allein', 'play alone'),
                  tr('spielt allein', 'plays alone'),
                )
              : tr(
                  '${nameOf(p)} und ${nameOf(board.declarer!)}: Partner',
                  '${nameOf(p)} and ${nameOf(board.declarer!)}: partners',
                );
          remarkOnTrump(p, card, led: before);
        });
      case TarockOpened():
        addStep(time, () {
          board.apply(event);
          makeSound(CardSound.play);
          message = tr('Alle legen ihre Karten auf', 'All hands are laid open');
        });
      case TarockTrickWon():
        addStep(time - TrickTableController.trickSweepTime, () {
          board.apply(event);
          active = null;
          message = trickMessage(
            p,
            shared: !watching && (isFriend(p) ?? false),
          );
          if (board.step != TarockStep.done) {
            remark(TauntOccasion.trickWon, [p]);
          }
        });
        addSweepSteps(p);
      case TarockCounted(:final result):
        addStep(time, () {
          board.apply(event);
          for (final occasion in [
            TauntOccasion.wonAlone,
            TauntOccasion.duelLost,
          ]) {
            final wins = occasion == TauntOccasion.wonAlone;
            remark(occasion, [
              for (final (p, n) in result.points.indexed)
                if (wins ? n > 0 : n < 0) p,
            ]);
          }
        });
    }
  }
}
