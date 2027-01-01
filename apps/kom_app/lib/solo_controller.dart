import 'package:whist_core/whist_core.dart';

import 'card_table_controller.dart';
import 'trick_table_controller.dart';
import 'widgets/playing_card.dart' show suitName;
import 'widgets/solo_table.dart' show soloName;

/// Ein Tisch mit Solo-Whist.
class SoloController extends TrickTableController<SoloSnapshot, Card>
    with WhistTricks {
  SoloController({
    required super.first,
    required super.send,
    super.onNextRound,
    super.onRoundEnd,
    super.pace,
    super.quickSelect,
    super.watching,
  });

  /// Der abgespielte Stand der Runde.
  late SoloBoard board;

  /// Das Spiel, das der Mensch gerade ansagen will; `null` heißt passen.
  SoloCall? chosen;

  SoloRules get rules => received.rules;
  List<int> get scores => shown.scores;
  int get dealer => received.dealer;

  /// Die wievielte zählende Runde gerade läuft oder eben vorbei ist.
  int get countedRound =>
      shown.completedRounds +
      (shown.phase == MatchPhase.playing || board.isThrownIn ? 1 : 0);

  @override
  List<Card> get hand => received.hand;

  bool _can(SoloStep step) =>
      stage == TableStage.yourTurn && board.step == step;

  bool get canCall => _can(SoloStep.call);
  bool get canNameTrump => _can(SoloStep.nameTrump);

  /// Was der Mensch statt zu passen ansagen darf.
  List<SoloCall> get biddable =>
      canCall ? board.options.skip(1).toList() : const [];

  @override
  bool get canSelect => _can(SoloStep.play);

  @override
  Suit? get trump => board.trump;

  /// Die offene Hand bei der offenen Misère, so weit sie schon zu sehen ist.
  List<Card>? get openHand {
    final cards = received.openHand;
    if (cards == null || !board.isOpen) return null;
    // Was der Tisch noch nicht gezeigt hat, liegt noch auf der Hand.
    final played = received.events.whereType<SoloPlayed>().where(
      (e) => e.player == board.bidder,
    );
    return whistSorted([
      ...cards,
      for (final e in played.skip(_bidderPlayed)) e.card,
    ]);
  }

  int _bidderPlayed = 0;

  void _submit(SoloMove move) {
    selected.clear();
    chosen = null;
    submit((at) => SoloMoveMessage(at, move));
  }

  @override
  void submitCard(Card card) => _submit(SoloPlayMove(card));

  /// Wählt eine Ansage oder nimmt die Wahl zurück.
  void choose(SoloCall call) {
    if (!biddable.contains(call)) return;
    chosen = chosen == call ? null : call;
    notifyListeners();
  }

  /// Sagt das Gewählte an, ohne Wahl „passe“.
  void call() {
    if (canCall) _submit(SoloCallMove(chosen ?? SoloCall.pass));
  }

  void nameTrump(Suit suit) {
    if (canNameTrump) _submit(SoloTrumpMove(suit));
  }

  @override
  SoloSnapshot parse(Map<String, Object?> body) => SoloSnapshot.fromJson(body);

  @override
  void setUpRound(SoloSnapshot table) {
    board = SoloBoard(dealer: table.dealer, turnUp: table.turnUp);
    chosen = null;
    _bidderPlayed = 0;
    dealtHandSize = whistTricks;
    handSizes = List.filled(whistPlayers, whistTricks);
  }

  @override
  void introduceRound(SoloSnapshot table) {
    active = board.eldest;
    message = does(
      active!,
      tr('sagst zuerst an', 'bid first'),
      tr('sagt zuerst an', 'bids first'),
    );
  }

  @override
  void enqueue(SoloEvent event) {
    final p = event.player;
    final time = soloShowTime(event).inMilliseconds;
    switch (event) {
      case SoloCalled(:final call):
        addStep(time, () {
          board.apply(event);
          active = p;
          message = switch (call) {
            SoloCall.pass => does(
              p,
              tr('passt', 'pass'),
              tr('passt', 'passes'),
            ),
            SoloCall.cop => does(
              p,
              tr('gehst mit', 'accept'),
              tr('geht mit', 'accepts'),
            ),
            _ => does(
              p,
              tr('sagst ${soloName(call)} an', 'bid ${soloName(call)}'),
              tr('sagt ${soloName(call)} an', 'bids ${soloName(call)}'),
            ),
          };
        });
      case SoloTrumpNamed(:final suit):
        addStep(time, () {
          board.apply(event);
          active = p;
          final name = suitName(suit);
          message = does(
            p,
            tr('bestimmst $name als Trumpf', 'choose $name as trumps'),
            tr('wählt $name als Trumpf', 'chooses $name as trumps'),
          );
        });
      case SoloPlayed(:final card):
        addStep(time, () {
          board.apply(event);
          if (p == board.bidder) _bidderPlayed++;
          active = p;
          message = null;
          addToPile(p, [card]);
          notePlay([card]);
          remarkOnTrump(p, card, led: led);
        });
      case SoloTrickWon():
        addStep(time - TrickTableController.trickSweepTime, () {
          board.apply(event);
          active = null;
          message = trickMessage(
            p,
            shared: !watching && board.together(p, human),
          );
          _remarkOnTrick(p);
        });
        addSweepSteps(p);
    }
  }

  void _remarkOnTrick(int p) {
    final made = board.made;
    if (made == null) {
      remark(TauntOccasion.trickWon, [p]);
      return;
    }
    bool won(int p) => board.attacks(p) == made;
    final players = [for (var p = 0; p < playerCount; p++) p];
    remark(TauntOccasion.wonAlone, players.where(won));
    remark(TauntOccasion.duelLost, players.where((p) => !won(p)));
  }
}
