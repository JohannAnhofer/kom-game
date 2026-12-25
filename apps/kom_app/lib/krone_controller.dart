import 'dart:math';

import 'package:krone_core/krone_core.dart';

import 'card_table_controller.dart';
import 'hosted_table_controller.dart';

/// Ein Tisch mit Kronenkampf.
class KroneController extends HostedTableController<KroneSnapshot> {
  KroneController({
    required super.first,
    required super.send,
    super.onNextRound,
    super.onRoundEnd,
    super.pace,
    this.quickSelect = _always,
  });

  static bool _always() => true;

  static const int human = CardTableController.human;

  /// Ein Tipp wählt gleich alle passenden Karten einer Höhe.
  final bool Function() quickSelect;

  final Set<int> passed = {};
  final Map<int, int> places = {};

  /// In dieser Runde wurde noch nichts gelegt.
  bool opening = true;

  /// Tribut und Almosen, an denen der Mensch in dieser Runde beteiligt ist.
  KroneTribute? tribute;
  KroneAlms? alms;

  /// Der Tausch ist gerade zu sehen.
  bool showsExchange = false;

  /// Der Wurf, der gerade zu sehen ist.
  KroneRolled? roll;

  /// Die Würfel sind liegen geblieben.
  bool rollSettled = false;

  /// So lange rollen die Würfel. Etwas kürzer als der Schritt, damit sie sicher
  /// liegen, wenn der höchste hervorgehoben wird.
  Duration get rollTime => scaled(const Duration(milliseconds: _rollMs - 200));
  static const _rollMs = 1300;

  // --- Stand der Partie ----------------------------------------------------

  KroneRules get rules => received.rules;

  List<int> get scores => shown.scores;

  /// Platzierung der letzten abgeschlossenen Runde (Platz 1 zuerst).
  List<int>? get lastFinishOrder => shown.lastFinishOrder;

  List<KroneTitle>? get titles => switch (lastFinishOrder) {
    final order? => kroneTitles(order),
    null => null,
  };

  /// Wer die meisten Punkte hat.
  List<int> get leaders {
    final best = scores.reduce(max);
    return [
      for (final (p, score) in scores.indexed)
        if (score == best) p,
    ];
  }

  @override
  List<Card> get hand => received.hand;

  @override
  List<Card> get sortedHand => sortedCards(hand);

  @override
  Object handGroup(Card card) => card.rank;

  bool get _yours => stage == TableStage.yourTurn;

  /// Der Mensch sucht aus, welche Höhe er als Almosen verschenkt.
  bool get givesAlms => stage == TableStage.returnCards;

  @override
  bool get canSelect => _yours || givesAlms;

  /// Die zu stechenden Karten; `null`, wenn neu angespielt wird.
  KronePlayed? get toBeat => kroneToBeat(received.events);

  @override
  Set<Card> get playableCards {
    if (!_yours) return const {};
    final ranks = {
      for (final cards in kroneOptions(hand, toBeat)) cards.first.rank,
    };
    return hand.where((c) => ranks.contains(c.rank)).toSet();
  }

  bool get canPlay => _yours && kroneMayPlay(selected.toList(), toBeat);

  bool get canPass => _yours && toBeat != null;

  // --- Was der Mensch tut --------------------------------------------------

  @override
  void toggle(Card card) {
    if (!canSelect) return;
    final group = hand.where((c) => c.rank == card.rank);
    final needed = givesAlms ? null : toBeat?.size;
    // Almosen sind immer alle Karten einer Höhe.
    final whole = givesAlms || (quickSelect() && needed != null);
    if (selected.contains(card)) {
      if (whole) {
        selected.clear();
      } else {
        selected.remove(card);
      }
    } else {
      selected.removeWhere((c) => c.rank != card.rank);
      if (selected.isEmpty && (givesAlms || quickSelect())) {
        final others = group.where((c) => c != card);
        selected.addAll(needed == null ? others : others.take(needed - 1));
      }
      selected.add(card);
    }
    notifyListeners();
  }

  void _submit(KroneMove move) {
    selected.clear();
    submit((at) => KroneMoveMessage(at, move));
  }

  void playSelected() {
    if (canPlay) _submit(KronePlay(selected.toList()));
  }

  void pass() {
    if (canPass) _submit(const KronePass());
  }

  void giveSelected() {
    if (givesAlms && selected.isNotEmpty) {
      _submit(KroneGiveAlms(selected.first.rank));
    }
  }

  // --- Abspielen -----------------------------------------------------------

  @override
  KroneSnapshot parse(Map<String, Object?> body) =>
      KroneSnapshot.fromJson(body);

  @override
  List<SeatInfo> seatsOf(KroneSnapshot table) => table.seats;

  @override
  int roundOf(KroneSnapshot table) => table.roundNumber;

  @override
  List<KroneEvent> eventsOf(KroneSnapshot table) => table.events;

  /// Tribut und Startwurf gehören schon zum ersten Stand einer Runde.
  @override
  bool isUnderWay(KroneSnapshot table) =>
      table.events.any((e) => e is KroneAlms || e is KronePlayed);

  @override
  void clearTable() {
    super.clearTable();
    passed.clear();
    places.clear();
    opening = true;
    tribute = null;
    alms = null;
    showsExchange = false;
    roll = null;
  }

  @override
  void setUpRound(KroneSnapshot table) {
    handSizes = List.of(table.dealtSizes);
    dealtHandSize = max(handSizes[human], table.hand.length);
  }

  @override
  void introduceRound(KroneSnapshot table) {}

  /// „Du beginnst“ oder „Resi beginnt“.
  String _does(int p, String you, String other) =>
      p == human ? 'Du $you' : '${nameOf(p)} $other';

  String _whom(int p) => p == human ? 'dir' : nameOf(p);

  static String _cards(int count) => count == 1 ? '1 Karte' : '$count Karten';

  @override
  void enqueue(KroneEvent event) {
    final time = kroneShowTime(event).inMilliseconds;
    switch (event) {
      case KroneTribute():
        addStep(time, () {
          _hand(event);
          if (event.involves(human)) {
            tribute = event;
            showsExchange = true;
          }
        });
      case KroneAlms(:final from, :final to, :final count):
        addStep(time, () {
          _hand(event);
          active = from;
          message =
              '${_does(from, 'schenkst', 'schenkt')} ${_whom(to)} '
              '${_cards(count)}';
          if (event.involves(human)) {
            alms = event;
            // Wer selbst ausgesucht hat, muss es nicht noch einmal sehen.
            showsExchange = to == human;
          }
        });
      case KroneRolled(:final best):
        addStep(_rollMs, () {
          _beginPlay();
          roll = event;
          rollSettled = false;
          message = 'Wer am höchsten würfelt, beginnt';
        });
        addStep(time - _rollMs - 100, () {
          rollSettled = true;
          if (best.length > 1) {
            message = 'Gleichstand, die Besten würfeln noch einmal';
          } else {
            active = best.single;
            message = _does(best.single, 'beginnst', 'beginnt');
          }
        });
        addStep(100, () => roll = null);
      case KroneStartCard(:final player, :final card):
        addStep(time - 600, () {
          _beginPlay();
          active = player;
          addToPile(player, [card]);
          message = _does(
            player,
            'beginnst mit der Startkarte',
            'beginnt mit der Startkarte',
          );
        });
        addStep(480, () => sweepTo = player);
        addStep(120, () {
          pile.clear();
          sweepTo = null;
        });
      case KronePlayed(:final player, :final cards):
        addStep(time, () {
          opening = false;
          active = player;
          message = null;
          addToPile(player, cards);
          _remarkOnPlay(event);
        });
      case KronePassed(:final player, :final automatic):
        addStep(time, () {
          active = player;
          passed.add(player);
          if (player == human && automatic) message = 'Du kannst nicht stechen';
          if (!automatic) {
            remark(TauntOccasion.scaredOff, [pile.last.player]);
          }
        });
      case KroneTrickWon(:final player):
        addStep(time - 600, () => active = null);
        addStep(480, () {
          sweepTo = player;
          message = player == human
              ? 'Der Stich gehört dir'
              : 'Stich für ${nameOf(player)}';
          remark(TauntOccasion.trickWon, [player]);
        });
        addStep(120, () {
          pile.clear();
          passed.clear();
          sweepTo = null;
          message = null;
        });
      case KroneFinished(:final player, :final place):
        addStep(time, () {
          places[player] = place;
          if (player == human) message = 'Du bist fertig: Platz ${place + 1}';
          _remarkOnFinish(player, place);
        });
    }
  }

  /// Bucht die Karten von [gift] um.
  void _hand(KroneGift gift) {
    handSizes[gift.from] -= gift.count;
    handSizes[gift.to] += gift.count;
    if (!gift.involves(human)) return;
    dealtHandSize = handSizes[human];
    if (gift.to == human) freshCards = gift.cards!.toSet();
  }

  /// Der Tausch ist vorbei.
  void _beginPlay() {
    showsExchange = false;
    freshCards = const {};
    message = null;
  }

  void _remarkOnPlay(KronePlayed play) {
    final p = play.player;
    notePlay(play.cards);
    if (play.rank == Rank.joker) {
      remark(TauntOccasion.joker, [p]);
      remark(TauntOccasion.othersJoker, othersThan(p));
    } else if (play.size >= 3) {
      remark(TauntOccasion.bigPlay, [p]);
    } else if (play.rank == Rank.two) {
      remark(TauntOccasion.highPlay, [p]);
    }
    if (handSizes[p] == 1 || handSizes[p] == 2) {
      remark(TauntOccasion.almostDone, [p]);
    }
  }

  void _remarkOnFinish(int p, int place) {
    if (place == 0) {
      remark(TauntOccasion.finishedFirst, [p]);
      remark(TauntOccasion.othersFirst, othersThan(p));
    } else if (place == playerCount - 1) {
      remark(TauntOccasion.finishedLast, [p]);
      remark(TauntOccasion.othersLast, othersThan(p));
    } else {
      remark(TauntOccasion.finished, [p]);
    }
  }

  @override
  void settle(KroneSnapshot table) {
    if (table.phase != KronePhase.playing) {
      endRound(matchOver: table.phase == KronePhase.matchOver);
      return;
    }
    final player = table.toMove!;
    awaitMove(player);
    message = null;
    if (table.events.last is! KroneGift) return;
    if (player == human) {
      stage = TableStage.returnCards;
    } else {
      stage = TableStage.exchanging;
      message = '${nameOf(player)} sucht Almosen aus';
    }
  }

  @override
  Duration scaled(Duration d) =>
      // Ist der Mensch schon fertig, läuft der Rest der Runde schneller.
      super.scaled(d) * (places.containsKey(human) ? 0.4 : 1);
}
