import 'dart:math';

import 'package:krone_core/krone_core.dart';

import 'card_table_controller.dart';
import 'hosted_table_controller.dart';
import 'widgets/krone_figures.dart';
import 'widgets/playing_card.dart' show CardFigure, rankName;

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

  /// Wer in diesem Stich gesperrt oder übersprungen ist.
  final Set<int> satOut = {};

  /// Was in dieser Runde durch Fähigkeiten geschehen ist, das Neueste zuletzt.
  final List<String> log = [];

  /// Verschiedene Bedeutungen der gewählten Karten, von denen der Mensch eine
  /// aussuchen muss.
  List<KronePlay> readings = const [];

  /// Nummern der gewählten Möglichkeiten in [question].
  final Set<int> choices = {};

  /// Fähigkeit mit Würfel, die gerade zu sehen ist: [KroneJailed] oder
  /// [KroneBanned].
  KroneEvent? effect;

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

  /// Der Zöllner hat gerade mit dem Menschen getauscht.
  KroneDemanded? demand;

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

  bool get _yours => stage == TableStage.yourTurn && question == null;

  /// Die Entscheidung, die beim Menschen liegt, meist über eine Fähigkeit.
  KroneQuestion? get question =>
      stage == TableStage.yourTurn ? received.question : null;

  /// So viele Stiche muss [player] noch aussetzen.
  int lockedFor(int player) => shown.lockedFor[player];

  /// Karten, die der Mensch nicht legen darf, und wie viele Stiche noch.
  Map<Card, int> get bans => shown.bans;

  bool isSpent(Card card) => received.spent.contains(card);

  @override
  CardFigure? figureOf(Card card) => switch (kroneAbilityOf(card)) {
    null => null,
    final ability => CardFigure(
      name: ability.label,
      icon: kroneIcon(ability),
      spent: isSpent(card),
    ),
  };

  // Beides ist aufwendig und ändert sich nur mit dem Stand.
  KroneSnapshot? _known;
  late KroneSituation _situation;
  late List<KronePlay> _plays;

  void _learn() {
    if (identical(_known, received)) return;
    _known = received;
    _situation = received.situation;
    _plays = _situation.plays(hand);
  }

  KroneSituation get situation {
    _learn();
    return _situation;
  }

  List<KronePlay> get _possible {
    _learn();
    return _plays;
  }

  /// Der Mensch sucht aus, welche Höhe er als Almosen verschenkt.
  bool get givesAlms => stage == TableStage.returnCards;

  @override
  bool get canSelect => _yours || givesAlms;

  /// Die zu stechenden Karten; `null`, wenn neu angespielt wird.
  KronePlayed? get toBeat => kroneToBeat(received.events);

  @override
  Set<Card> get playableCards =>
      _yours ? {for (final play in _possible) ...play.cards} : const {};

  bool get canPlay =>
      _yours && situation.readings(selected.toList()).isNotEmpty;

  bool get canPass => _yours && toBeat != null;

  // --- Was der Mensch tut --------------------------------------------------

  @override
  void toggle(Card card) {
    if (!canSelect) return;
    readings = const [];
    if (givesAlms) {
      // Almosen sind immer alle Karten einer Höhe.
      final deselect = selected.contains(card);
      selected.clear();
      if (!deselect) selected.addAll(hand.where((c) => c.rank == card.rank));
    } else if (selected.contains(card)) {
      final complete = canPlay;
      selected.remove(card);
      // Der Rest einer Schnellauswahl bleibt nur liegen, wenn er für sich
      // sticht, z. B. einer von zwei Kobolden.
      if (quickSelect() && toBeat != null && complete && !canPlay) {
        selected.clear();
      }
    } else {
      // Gauklerin und Gestaltwandler passen auch zu anderen Höhen.
      if (!situation.isFlexible(card)) {
        selected.removeWhere(
          (c) => c.rank != card.rank && !situation.isFlexible(c),
        );
      }
      if (selected.isEmpty && quickSelect()) selected.addAll(_partners(card));
      selected.add(card);
    }
    notifyListeners();
  }

  /// Was die Schnellauswahl zu [card] dazunimmt.
  Iterable<Card> _partners(Card card) {
    if (toBeat == null) {
      return hand.where((c) => c.rank == card.rank && !situation.isBanned(c));
    }
    int borrowed(KronePlay play) =>
        play.cards.where((c) => c.rank != card.rank).length +
        (play.copied == null ? 0 : 1);
    final plays = _possible.where((p) => p.cards.contains(card)).toList()
      ..sort((a, b) => borrowed(a).compareTo(borrowed(b)));
    return plays.firstOrNull?.cards ?? const [];
  }

  void _submit(KroneMove move) {
    selected.clear();
    readings = const [];
    choices.clear();
    submit((at) => KroneMoveMessage(at, move));
  }

  /// Legt die gewählten Karten. Können sie Verschiedenes bedeuten, kommt
  /// zuerst die Frage, was gemeint ist.
  void playSelected() {
    if (!canPlay) return;
    final all = situation.readings(selected.toList());
    if (all.length == 1) {
      _submit(all.single);
    } else {
      readings = all;
      notifyListeners();
    }
  }

  void playAs(KronePlay reading) {
    if (_yours && readings.contains(reading)) _submit(reading);
  }

  /// Zurück zur Auswahl der Karten.
  void rethink() {
    readings = const [];
    notifyListeners();
  }

  /// Tipp auf die Möglichkeit [index] der offenen Frage.
  void choose(int index) {
    final question = this.question;
    if (question == null) return;
    if (!choices.remove(index)) {
      if (question.players.isNotEmpty) {
        choices.clear();
      } else if (question.single.contains(question.cards[index])) {
        choices.removeWhere((i) => question.single.contains(question.cards[i]));
      } else if (question.isGift && choices.length == question.count) {
        choices.remove(choices.first);
      }
      choices.add(index);
    }
    notifyListeners();
  }

  bool get canAnswer =>
      choices.isNotEmpty && (question?.allows(choices.toList()) ?? false);

  void answer() {
    if (canAnswer) _submit(KroneAnswer([...choices]..sort()));
  }

  /// Die Fähigkeit nicht nutzen.
  void decline() {
    if (question?.isGift == false) _submit(const KroneAnswer([]));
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
    satOut.clear();
    log.clear();
    readings = const [];
    choices.clear();
    effect = null;
    demand = null;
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

  /// „dich, Franz und Lisl“.
  String _them(Iterable<int> players) =>
      inWords([for (final p in players) p == human ? 'dich' : nameOf(p)]);

  static String inWords(List<String> words) => words.length < 2
      ? words.join()
      : '${words.take(words.length - 1).join(', ')} und ${words.last}';

  static String rounds(int count) =>
      count == 1 ? 'eine Runde' : '$count Runden';

  /// Sagt [text] an und merkt ihn sich für den Verlauf.
  void _announce(String text) {
    message = text;
    log.add(text);
  }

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
          message = _explain(event);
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
      case KroneSatOut(:final player):
        addStep(time, () {
          satOut.add(player);
          message = _does(player, 'bist gesperrt', 'ist gesperrt');
        });
      case KroneIdle():
        addStep(
          time,
          () => _announce('Niemand kann anspielen, eine Runde vergeht'),
        );
      case KroneDeclined():
        addStep(time, () {});
      case KroneSkipped(:final player, :final skipped):
        addStep(time, () {
          satOut.addAll(skipped);
          _announce(
            '${_does(player, 'überspringst', 'überspringt')} '
            '${_them(skipped)}',
          );
        });
      case KroneJailed(:final player, :final target, :final roll):
        _showEffect(
          event,
          time,
          '${_does(player, 'sperrst', 'sperrt')} ${_them([target])} '
          'für ${rounds(roll)}',
        );
      case KroneBanned(:final player, :final card, :final roll):
        _showEffect(
          event,
          time,
          '${_does(player, 'verbietest', 'verbietet')} '
          '${kroneCardName(card)} für ${rounds(roll)}',
        );
      case KroneShattered(:final player):
        addStep(time, () {
          _announce(
            player == human
                ? 'Dein Drache beendet die Fähigkeiten in diesem Stich'
                : 'Der Drache von ${nameOf(player)} beendet die Fähigkeiten in '
                      'diesem Stich',
          );
        });
      case KroneTaken(:final player, :final cards):
        addStep(time, () {
          _takeFromPile(player, cards);
          _announce(
            '${_does(player, 'nimmst', 'nimmt')} '
            '${inWords([for (final c in cards) kroneCardName(c)])} zurück',
          );
        });
        if (player == human) addStep(0, () => freshCards = const {});
      case KroneDemanded(:final from, :final to, :final cards):
        addStep(time, () {
          active = to;
          final involved = event.involves(human);
          if (involved) {
            demand = event;
            freshCards = {to == human ? cards!.single : event.collector};
          }
          _announce(
            '${_does(to, 'schickst', 'schickt')} ${_whom(from)} den Zöllner '
            'und ${to == human ? 'bekommst' : 'bekommt'} '
            '${involved ? kroneCardName(cards!.single) : 'eine Karte'}',
          );
        });
        addStep(0, () {
          demand = null;
          freshCards = const {};
          message = null;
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
          satOut.clear();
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

  /// Was gelegte Karten bedeuten, wenn man es ihnen nicht ansieht.
  static String? _explain(KronePlayed play) {
    final count = play.size == 1 ? '' : '${play.size} × ';
    final copied = play.copied;
    if (copied != null) {
      final ability = kroneAbilityOf(copied);
      return 'Der Gestaltwandler zählt als $count${rankName(play.rank)}'
          '${ability == null ? '' : ' mit ${ability.label}'}';
    }
    return play.size == play.cards.length &&
            play.cards.every((c) => c.rank == play.rank)
        ? null
        : 'Zählt als $count${rankName(play.rank)}';
  }

  /// Der Würfel rollt, dann steht fest, wie lange [event] wirkt.
  void _showEffect(KroneEvent event, int time, String text) {
    addStep(_rollMs, () {
      effect = event;
      rollSettled = false;
      message = null;
    });
    addStep(time - _rollMs, () {
      rollSettled = true;
      _announce(text);
    });
    addStep(0, () => effect = null);
  }

  void _takeFromPile(int player, List<Card> cards) {
    for (final (i, play) in pile.indexed.toList().reversed) {
      final left = play.cards.where((c) => !cards.contains(c)).toList();
      if (left.isEmpty) {
        pile.removeAt(i);
      } else {
        pile[i] = TablePlay(play.id, play.player, left);
      }
    }
    handSizes[player] += cards.length;
    if (player != human) return;
    dealtHandSize = max(dealtHandSize, handSizes[human]);
    freshCards = cards.toSet();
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
    if (_awaitsTribute(table)) {
      if (player != human) message = '${nameOf(player)} sucht den Tribut aus';
      return;
    }
    // Nach den letzten Almosen steht schon fest, wer beginnt.
    final last = table.events.last;
    if (last is! KroneTribute && last is! KroneAlms) return;
    if (player == human) {
      stage = TableStage.returnCards;
    } else {
      stage = TableStage.exchanging;
      message = '${nameOf(player)} sucht Almosen aus';
    }
  }

  /// Jemand sucht noch aus, welche von gleich hohen Karten er abgibt.
  static bool _awaitsTribute(KroneSnapshot table) =>
      table.lastFinishOrder != null &&
      table.events.whereType<KroneTribute>().length < 2;

  @override
  Duration scaled(Duration d) =>
      // Ist der Mensch schon fertig, läuft der Rest der Runde schneller.
      super.scaled(d) * (places.containsKey(human) ? 0.4 : 1);
}
