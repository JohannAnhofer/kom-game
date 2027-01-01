import 'dart:async';
import 'dart:math';

import 'package:krone_core/krone_core.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import 'card_sounds.dart' show CardSound;
import 'card_table_controller.dart';
import 'hosted_table_controller.dart';
import 'round_log.dart';
import 'widgets/card_pictures.dart';
import 'widgets/krone_figures.dart';
import 'widgets/playing_card.dart'
    show CardFigure, cardName, rankName, suitName;

part 'krone_texts.dart';

/// Karten, die eine Fähigkeit gerade zeigt.
class KroneReveal {
  const KroneReveal(this.title, this.text, this.cards);
  final String title;
  final String text;
  final List<Card> cards;
}

/// Ein Tisch mit Kingsrush.
class KroneController extends HostedTableController<KroneSnapshot, Card>
    with KeepsRoundLogs {
  KroneController({
    required super.first,
    required super.send,
    super.onNextRound,
    super.onRoundEnd,
    super.pace,
    super.quickSelect,
    super.watching,
  }) {
    unawaited(
      CardPictures.instance.prepare({
        for (final card in kroneDeck)
          if (rules.packs.contains(kronePackOf(card)))
            if (kroneAbilityOf(card) case final ability?) kronePicture(ability),
      }),
    );
  }

  final Set<int> passed = {};
  final Map<int, int> places = {};

  /// Wer in diesem Stich gesperrt oder übersprungen ist.
  final Set<int> satOut = {};

  /// Wer in diesem Stich freiwillig aussetzt.
  final Set<int> resting = {};

  /// Was in dieser Runde durch Fähigkeiten geschehen ist, das Neueste zuletzt.
  final List<String> log = [];

  /// Verschiedene Bedeutungen der gewählten Karten, von denen der Mensch eine
  /// aussuchen muss.
  List<KronePlay> readings = const [];

  /// Nummern der gewählten Möglichkeiten in [question], in der Reihenfolge, in
  /// der sie gewählt wurden. Beim Verteilen die Karten, die gleich jemand
  /// bekommt.
  final Set<int> choices = {};

  /// Fähigkeit mit Würfel, die gerade zu sehen ist.
  KroneEvent? effect;

  /// Karten, die gerade zu sehen sind.
  KroneReveal? reveal;

  /// Was gerade jemand nutzt, solange es der Runenschild noch verhindern kann.
  KroneAnnounced? announced;

  /// Der Mensch hat den Runenschild gerade gezogen oder die Zeit verstreichen
  /// lassen.
  bool _reacted = false;

  /// Karten aus dem Stich, die vor ihrem Spieler liegen bleiben.
  final List<Card> _staying = [];

  /// In dieser Runde wurde noch nichts gelegt.
  bool opening = true;

  /// Tribut und Almosen, an denen der Mensch in dieser Runde beteiligt ist.
  KroneTribute? tribute;
  KroneAlms? alms;

  /// Der Tausch ist gerade zu sehen.
  bool showsExchange = false;

  /// Der Wurf, der gerade zu sehen ist.
  KroneRolled? roll;

  /// Gewürfelt wird um den Namenlosen und nicht darum, wer beginnt.
  bool rollsForMask = false;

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

  List<int> get leaders => leadersByScore(scores);

  @override
  List<Card> get hand => received.hand;

  @override
  List<Card> get sortedHand => [...hand]
    ..sort((a, b) {
      final byRank = _rankOf(a).index.compareTo(_rankOf(b).index);
      return byRank != 0 ? byRank : a.compareTo(b);
    });

  @override
  Object handGroup(Card card) => _rankOf(card);

  /// Die Vampirin kann inzwischen Joker sein.
  Rank _rankOf(Card card) => situation.rankOf(card);

  bool get _yours =>
      stage == TableStage.yourTurn && question == null || canJumpIn;

  /// Jemand anderes ist am Zug, aber der Mensch kann die Jägerin legen.
  bool get canJumpIn =>
      stage == TableStage.watching &&
      isUpToDate &&
      situation.jumpsIn &&
      _possible.isNotEmpty;

  /// Die Entscheidung, die beim Menschen liegt, meist über eine Fähigkeit.
  KroneQuestion? get question =>
      stage == TableStage.yourTurn ? received.question : null;

  /// Der Mensch kann [announced] gerade mit dem Runenschild verhindern.
  bool get canPrevent =>
      announced != null && !_reacted && identical(_lastAnnounced, announced);

  /// Die Ankündigung, nach der im neuesten Stand der Mensch gefragt ist.
  KroneAnnounced? get _lastAnnounced => switch (received.events.lastOrNull) {
    final KroneAnnounced last
        when received.question?.ability == KroneAbility.runeShield =>
      last,
    _ => null,
  };

  /// So lange ist eine Ankündigung zu sehen: Auch bei schnellem Spiel bleiben
  /// drei Sekunden für den Runenschild.
  Duration get announceTime => scaled(Duration(milliseconds: _announceMs));
  int get _announceMs {
    final usual = kroneShowTime(const KroneAnnounced(0, KroneAbility.spy));
    final speed = scaled(usual).inMilliseconds / usual.inMilliseconds;
    return speed == 0 || speed > 1
        ? usual.inMilliseconds
        : usual.inMilliseconds ~/ speed;
  }

  /// So viele Stiche muss [player] noch aussetzen.
  int lockedFor(int player) => shown.lockedFor(player);

  /// Was gerade auf [player] wirkt.
  List<KroneStatus> statusesOf(int player) => [
    for (final s in shown.statuses)
      if (s.player == player) s,
  ];

  /// Karten, die offen vor [player] liegen.
  List<Card> laidBy(int player) => shown.laid[player];

  /// Wie oft sich [card], die offen liegt, noch nutzen lässt; siehe auch
  /// `KroneRound.uses`.
  int? usesOf(Card card) => shown.uses[card];

  /// Karten auf der Hand des Menschen, bei denen etwas mitzählt: wie lange das
  /// Phantom noch bleibt und wie viele Stiche die Sammlerin hat.
  Map<Card, int> get counting => {
    for (final MapEntry(key: card, value: n) in shown.uses.entries)
      if (hand.contains(card) &&
          const {
            KroneAbility.phantom,
            KroneAbility.tallier,
          }.contains(lookOf(card)))
        card: n,
  };

  /// Ob [card] ein Ort ist, der verdeckt neben dem aktiven liegt.
  bool isClosed(Card card) => shown.closed.contains(card);

  /// Die aktiven Orte des Menschen, mit der Schaluppe zwei.
  List<Card> get openPlaces => [
    for (final c in laidBy(human))
      if (!isClosed(c) && (situation.ownAbilityOf(c)?.isPlace ?? false)) c,
  ];

  /// Der aktive Ort des Menschen, den der Baumeister als Nächstes ausbaut.
  Card? get unbuiltPlace {
    final laid = laidBy(human);
    return openPlaces.reversed
        .where(
          (c) =>
              situation.ownAbilityOf(
                laid.elementAtOrNull(laid.indexOf(c) + 1) ?? c,
              ) !=
              KroneAbility.masterBuilder,
        )
        .firstOrNull;
  }

  /// Ob vor dem Menschen noch Platz für einen aktiven Ort ist.
  bool get hasRoom =>
      openPlaces.length <
      (laidBy(human)
              .any((c) => situation.ownAbilityOf(c) == KroneAbility.dinghy)
          ? 2
          : 1);

  /// Eigene Karten, die Goldzepter oder Intrigant verändert haben, und um wie
  /// viel.
  Map<Card, int> get lifted => {
    for (final MapEntry(key: card, value: amount) in situation.lifts.entries)
      if (hand.contains(card)) card: amount,
  };

  bool isDarkMage(Card card) =>
      situation.ownAbilityOf(card) == KroneAbility.darkMage;

  /// Ob die Schwarzmagierin verdoppeln kann, worum es in [question] geht.
  bool mayDouble(KroneQuestion question) =>
      !question.isGift &&
      (question.ability?.doubles ?? false) &&
      laidBy(question.on).any(isDarkMage);

  List<int>? _seating;

  @override
  List<int> get seating => _seating ?? super.seating;

  /// Karten, die der Mensch nicht legen darf, und wie viele Stiche noch.
  Map<Card, int> get bans => shown.bans;

  bool isSpent(Card card) => situation.spent.contains(card);

  /// Ob [card] auf der Hand gerade nichts bewirkt, obwohl ihre Fähigkeit nicht
  /// verbraucht ist, z. B. wegen des Verräters.
  bool isIdle(Card card) =>
      hand.contains(card) &&
      !isSpent(card) &&
      situation.ownAbilityOf(card) != null &&
      situation.abilityOf(card) == null;

  /// Name von [card]: der Figur, deren Fähigkeit sie jetzt hat, oder ihrer Höhe.
  String nameOfCard(Card card) => lookOf(card)?.label ?? cardName(card);

  /// Die Fähigkeit, deren Figur [card] zeigt. Der Gelehrte bleibt er selbst,
  /// auch wenn er andere gelernt hat.
  KroneAbility? lookOf(Card card) => situation.learned.containsKey(card)
      ? KroneAbility.scholar
      : situation.ownAbilityOf(card);

  /// [card] ist der Namenlose, egal wer er gerade ist.
  static bool isNameless(Card card) =>
      kroneAbilityOf(card) == KroneAbility.nameless;

  /// Eine Vampirin, die schon Joker ist, trägt am Rand den Stern, und der
  /// Namenlose behält dort sein Zeichen.
  @override
  CardFigure? figureOf(Card card) => switch (lookOf(card)) {
    null => null,
    final ability => CardFigure(
      name: ability.label,
      icon: situation.risen.contains(card)
          ? Icons.star
          : isNameless(card)
          ? kroneIcon(KroneAbility.nameless)
          : kroneIcon(ability),
      picture: kronePicture(ability),
      spent: isIdle(card) || isSpent(card) && !situation.risen.contains(card),
    ),
  };

  KroneSituation get situation => received.situation;

  // Das ist aufwendig und ändert sich nur mit dem Stand.
  KroneSnapshot? _known;
  late List<KronePlay> _plays;
  List<int> _dealing = const [];

  void _learn() {
    if (identical(_known, received)) return;
    _known = received;
    _plays = situation.plays(hand);
    _dealing = switch (received.question) {
      final q? when q.ask == KroneAsk.deal => [
        for (final owner in q.owners) q.players.indexOf(owner),
      ],
      _ => const [],
    };
  }

  List<KronePlay> get _possible {
    _learn();
    return _plays;
  }

  /// Wer in der offenen Frage jede der Karten bekommen soll, als Nummer unter
  /// den Spielern.
  List<int> get dealing {
    _learn();
    return _dealing;
  }

  /// Der Mensch sucht aus, welche Höhe er als Almosen verschenkt.
  bool get givesAlms => stage == TableStage.returnCards;

  @override
  bool get canSelect => _yours || givesAlms || canPrevent;

  /// Die zu stechenden Karten; `null`, wenn neu angespielt wird.
  KronePlayed? get toBeat => kroneToBeat(received.events);

  @override
  Set<Card> get playableCards =>
      _yours ? {for (final play in _possible) ...play.cards} : const {};

  bool _isRuneShield(Card card) =>
      situation.abilityOf(card) == KroneAbility.runeShield;

  bool get canPlay =>
      _yours && situation.readings(selected.toList()).isNotEmpty;

  bool get canPass =>
      _yours && !canJumpIn && toBeat != null && !situation.mustBeat;

  // --- Was der Mensch tut --------------------------------------------------

  @override
  void toggle(Card card) {
    if (canPrevent) {
      if (_isRuneShield(card)) prevent();
      return;
    }
    if (!canSelect) return;
    // Außer der Reihe geht nur, was mit der Jägerin zusammenpasst.
    if (canJumpIn &&
        !playableCards.contains(card) &&
        !selected.contains(card)) {
      return;
    }
    readings = const [];
    if (givesAlms) {
      // Almosen sind immer alle Karten einer Höhe.
      final deselect = selected.contains(card);
      selected.clear();
      if (!deselect) {
        selected.addAll(
          hand.where((c) => c.rank == card.rank && !kronePurelyNegative(c)),
        );
      }
    } else if (selected.contains(card)) {
      final complete = canPlay;
      selected.remove(card);
      // Der Rest einer Schnellauswahl bleibt nur liegen, wenn er für sich
      // sticht, z. B. einer von zwei Kobolden.
      if (quickSelect() && toBeat != null && complete && !canPlay) {
        selected.clear();
      }
    } else {
      // Gauklerin und Gestaltwandler passen auch zu anderen Höhen, mit dem
      // Leiterschacht auch einzelne Nachbarn.
      if (!situation.isFlexible(card) && !_climbs(card)) {
        selected.removeWhere(
          (c) => _rankOf(c) != _rankOf(card) && !situation.isFlexible(c),
        );
      }
      if (selected.isEmpty && quickSelect()) selected.addAll(_partners(card));
      selected.add(card);
    }
    notifyListeners();
  }

  /// Ob [card] über den Leiterschacht zu dem passt, was schon gewählt ist.
  bool _climbs(Card card) {
    if (situation.ladder == 0) return false;
    final cards = [
      for (final c in {...selected, card})
        if (!situation.isFlexible(c)) c,
    ];
    return cards.map(_rankOf).toSet().any((rank) {
      final steps = cards.where((c) => _rankOf(c) != rank);
      return steps.length <= situation.ladder &&
          steps.every((c) => situation.climbs(c, rank));
    });
  }

  /// Was die Schnellauswahl zu [card] dazunimmt.
  Iterable<Card> _partners(Card card) {
    if (toBeat == null) {
      final all = hand
          .where((c) => _rankOf(c) == _rankOf(card) && !situation.isBanned(c))
          .toList();
      if (situation.readings(all).isNotEmpty) return all;
    }
    // Am liebsten nur Karten dieser Höhe, und ohne Fähigkeiten zu verbrauchen.
    int cost(KronePlay play) =>
        play.cards.where((c) => _rankOf(c) != _rankOf(card)).length * 100 +
        (play.copied == null ? 0 : 100) +
        play.items.length * 50 +
        (play.sense == null ? 0 : 200) +
        play.used.length;
    final plays = _possible.where((p) => p.cards.contains(card)).toList()
      ..sort((a, b) => cost(a).compareTo(cost(b)));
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
      choices.add(index);
      // Was mit der neuen Wahl nicht zusammengeht, weicht ihr.
      while (choices.length > 1 && !_fits(question)) {
        choices.remove(_oddOne(question, index));
      }
    }
    notifyListeners();
  }

  /// Ob [choices] so bleiben kann, auch wenn noch etwas fehlt.
  bool _fits(KroneQuestion question) {
    final all = choices.toList();
    Set<int> owners() => {for (final i in all) question.owners[i]};
    return switch (question.ask) {
      KroneAsk.gift => all.length <= question.count,
      KroneAsk.oneEach => owners().length == all.length,
      KroneAsk.play => question.sets.any((set) => all.every(set.contains)),
      KroneAsk.pair =>
        all.length <= 2 &&
            {for (final i in all) question.cards[i].rank}.length == 1,
      KroneAsk.deal || KroneAsk.order => true,
      _ => question.allows(all),
    };
  }

  /// Was der neuen Wahl [index] zuerst weicht.
  int _oddOne(KroneQuestion question, int index) {
    final others = choices.where((i) => i != index);
    bool sameOwner(int i) => question.owners[i] == question.owners[index];
    return switch (question.ask) {
      KroneAsk.cards => others.firstWhere(
        (i) => question.single.contains(question.cards[i]),
      ),
      KroneAsk.oneEach => others.firstWhere(sameOwner),
      KroneAsk.pair => others.firstWhere(
        (i) => question.cards[i].rank != question.cards[index].rank,
        orElse: () => others.first,
      ),
      // Zwei von einem: Dann gibt es von den anderen nichts.
      KroneAsk.loot when others.any(sameOwner) => others.firstWhere(
        (i) => !sameOwner(i),
      ),
      _ => others.first,
    };
  }

  /// Beim Verteilen bekommt Spieler Nummer [index] die gewählten Karten.
  void dealTo(int index) {
    if (question?.ask != KroneAsk.deal || choices.isEmpty) return;
    final changed = [...dealing];
    for (final i in choices) {
      changed[i] = index;
    }
    if (!question!.allows(changed)) return;
    _dealing = changed;
    choices.clear();
    notifyListeners();
  }

  /// Die Antwort, wie sie gerade dasteht; `null`, wenn noch etwas fehlt.
  List<int>? get _reply {
    final question = this.question;
    if (question == null) return null;
    // Hier gibt es nur etwas zu sehen.
    if (question.ask == KroneAsk.look) return const [];
    final reply = switch (question.ask) {
      KroneAsk.deal => dealing,
      KroneAsk.order => choices.toList(),
      KroneAsk.option when question.options.length == 1 => const [0],
      _ => choices.toList()..sort(),
    };
    return reply.isNotEmpty && question.allows(reply) ? reply : null;
  }

  bool get canAnswer => _reply != null;

  void answer() {
    if (_reply case final reply?) _submit(KroneAnswer(reply));
  }

  /// Die Fähigkeit nicht nutzen.
  void decline() {
    if (question?.optional ?? false) _submit(const KroneAnswer([]));
  }

  /// Verhindert mit dem Runenschild, was gerade angekündigt ist.
  void prevent() {
    if (!canPrevent) return;
    _react(const [0]);
    message = tr(
      'Du verhinderst es mit dem Runenschild',
      'You prevent it with the rune shield',
    );
    notifyListeners();
  }

  /// Beantwortet die Frage nach dem Runenschild, ohne das Abspielen zu stören.
  void _react(List<int> choices) {
    _reacted = true;
    freshCards = const {};
    send(KroneMoveMessage(now, KroneAnswer(choices)));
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

  /// Tribut und Startwurf gehören schon zum ersten Stand einer Runde.
  @override
  bool isUnderWay(KroneSnapshot table) =>
      table.events.any((e) => e is KroneAlms || e is KronePlayed);

  @override
  void clearTable() {
    super.clearTable();
    passed.clear();
    satOut.clear();
    resting.clear();
    log.clear();
    readings = const [];
    choices.clear();
    effect = null;
    reveal = null;
    demand = null;
    announced = null;
    _staying.clear();
    _seating = null;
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
    dealtHandSize = max(_ownSize, table.hand.length);
  }

  @override
  void introduceRound(KroneSnapshot table) {}

  /// Handkarten des Menschen, die gerade zu sehen sind.
  int get _ownSize => watching ? 0 : handSizes[human];

  String _whom(int p) => p == human ? tr('dir', 'you') : nameOf(p);

  /// „your“ oder „Resi’s“, nur für englische Sätze. [first] steht am Satzanfang.
  String whose(int p, {bool first = false}) =>
      p == human ? (first ? 'Your' : 'your') : "${nameOf(p)}'s";

  /// „dich, Franz und Lisl“.
  String _them(Iterable<int> players) => inWords([
    for (final p in players) p == human ? tr('dich', 'you') : nameOf(p),
  ]);

  static String inWords(List<String> words) => words.length < 2
      ? words.join()
      : tr(
          '${words.take(words.length - 1).join(', ')} und ${words.last}',
          '${words.take(words.length - 1).join(', ')} and ${words.last}',
        );

  static String rounds(int count) => count == 1
      ? tr('eine Runde', 'one round')
      : tr('$count Runden', '$count rounds');

  /// Sagt [text] an und merkt ihn sich für den Verlauf.
  void _announce(String text) {
    message = text;
    log.add(text);
    course.remark(text);
  }

  // --- Protokoll -----------------------------------------------------------

  @override
  String get openingTitle =>
      tr('Vor dem ersten Stich', 'Before the first trick');

  void _logPlay(int player, List<Card> cards) {
    course.play(player, cards);
    _logFigures(cards);
    if (message case final text?) course.remark('${nameOf(player)}: $text');
  }

  void _logGift(KroneGift gift) {
    final cards = gift.cards ?? const <Card>[];
    course.opening.add((
      '${does(gift.from, tr('gibst', 'give'), tr('gibt', 'gives'))} ${_whom(gift.to)} '
          '${_cards(gift.count)}',
      cards,
    ));
    _logFigures(cards);
  }

  /// Merkt sich fürs Protokoll, wie [cards] gerade aussehen.
  void _logFigures(List<Card> cards) {
    for (final card in cards) {
      if (figureOf(card) case final figure?) {
        course.figures[card] = figure.fresh;
      }
    }
  }

  /// Wer die Fähigkeit [ability] von Haus aus hat, wie auf der Karte gedruckt.
  static CardFigure printedFigure(KroneAbility ability) => CardFigure(
    name: ability.label,
    icon: kroneIcon(ability),
    picture: kronePicture(ability),
  );

  static String _cards(int count) => count == 1
      ? tr('1 Karte', '1 card')
      : tr('$count Karten', '$count cards');

  @override
  void enqueue(KroneEvent event) {
    final time = kroneShowTime(event).inMilliseconds;
    // Was die gewählten Karten bedeuten können, gilt jetzt vielleicht nicht mehr.
    readings = const [];
    switch (event) {
      case KroneTribute():
        addStep(time, () {
          _hand(event);
          _logGift(event);
          if (event.involves(human)) {
            tribute = event;
            showsExchange = true;
          }
        });
      case KroneAlms(:final from, :final to, :final count):
        addStep(time, () {
          _hand(event);
          _logGift(event);
          active = from;
          message =
              '${does(from, tr('schenkst', 'give'), tr('schenkt', 'gives'))} ${_whom(to)} '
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
          rollsForMask = false;
          rollSettled = false;
          message = tr(
            'Wer am höchsten würfelt, beginnt',
            'The highest roll starts',
          );
        });
        addStep(time - _rollMs - 100, () {
          rollSettled = true;
          if (best.length > 1) {
            message = tr(
              'Gleichstand, die Besten würfeln noch einmal',
              'Tie, the best roll again',
            );
          } else {
            active = best.single;
            message = does(
              best.single,
              tr('beginnst', 'start'),
              tr('beginnt', 'starts'),
            );
          }
        });
        addStep(100, () => roll = null);
      case KroneContest(:final rolls):
        final thrown = KroneRolled(rolls);
        addStep(_rollMs, () {
          roll = thrown;
          rollsForMask = true;
          rollSettled = false;
          message = tr(
            'Alle würfeln um den Namenlosen',
            'Everyone rolls for the nameless one',
          );
        });
        addStep(time - _rollMs - 100, () {
          rollSettled = true;
          final best = thrown.best;
          if (best.length > 1) {
            message = tr(
              'Gleichstand, die Besten würfeln noch einmal',
              'Tie, the best roll again',
            );
          } else {
            active = best.single;
            message = does(
              best.single,
              tr('gewinnst', 'win'),
              tr('gewinnt', 'wins'),
            );
          }
        });
        addStep(100, () => roll = null);
      case KroneStartCard(:final player, :final card):
        addStep(time - 600, () {
          _beginPlay();
          active = player;
          addToPile(player, [card]);
          message = does(
            player,
            tr('beginnst mit der Startkarte', 'start with the start card'),
            tr('beginnt mit der Startkarte', 'starts with the start card'),
          );
          course.opening.add((message!, [card]));
          _logFigures([card]);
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
          _logPlay(player, cards);
          _remarkOnPlay(event);
        });
      case KronePassed(:final player, :final automatic):
        addStep(time, () {
          active = player;
          passed.add(player);
          course.sitOut(player, tr('Gepasst', 'Passed'));
          if (player == human && automatic) {
            message = tr('Du kannst nicht stechen', 'You cannot beat this');
          }
          if (!automatic) {
            remark(TauntOccasion.scaredOff, [pile.last.player]);
          }
        });
      case KroneHeight(:final player, :final rank):
        addStep(
          time,
          () => _announce(
            tr(
              '${does(player, 'legst', 'legt')} das Irrlicht als '
                  '${rankName(rank)}. Wer kann, muss stechen',
              "${does(player, 'play', 'plays')} the will-o'-the-wisp as "
                  '${rankName(rank)}. Whoever can beat it, must',
            ),
          ),
        );
      case KroneSatOut(:final player, resting: final rests):
        addStep(time, () {
          (rests ? resting : satOut).add(player);
          course.sitOut(
            player,
            rests ? tr('Setzt aus', 'Sits out') : tr('Gesperrt', 'Locked'),
          );
          message = rests
              ? does(
                  player,
                  tr('setzt aus', 'sit out'),
                  tr('setzt aus', 'sits out'),
                )
              : does(
                  player,
                  tr('bist gesperrt', 'are locked'),
                  tr('ist gesperrt', 'is locked'),
                );
        });
      case KroneIdle():
        addStep(
          time,
          () => _announce(
            tr(
              'Niemand kann anspielen, eine Runde vergeht',
              'Nobody can lead, a round passes',
            ),
          ),
        );
      case KroneDeclined():
        addStep(time, () {});
      case KroneSkipped(:final player, :final skipped):
        addStep(time, () {
          satOut.addAll(skipped);
          _announce(
            '${does(player, tr('überspringst', 'skip'), tr('überspringt', 'skips'))} '
            '${_them(skipped)}',
          );
        });
      case KroneJailed(:final player, :final target, :final roll):
        final length = rounds(event.rounds);
        final text = event.ability == KroneAbility.trapper
            ? tr(
                '${does(target, 'tappst', 'tappt')} in '
                    '${player == human ? 'deine Falle' : 'die Falle von ${nameOf(player)}'}: '
                    'für $length gesperrt',
                '${does(target, 'walk', 'walks')} into ${whose(player)} trap: '
                    'locked for $length',
              )
            : event.ability == KroneAbility.cursedRing
            ? tr(
                'Der Unglücksring sperrt ${_them([target])} für $length',
                'The cursed ring locks ${_them([target])} for $length',
              )
            : player == target
            ? tr(
                '${does(player, 'bist', 'ist')} für $length gesperrt',
                '${does(player, 'are', 'is')} locked for $length',
              )
            : tr(
                '${does(player, 'sperrst', 'sperrt')} ${_them([target])} '
                    'für $length',
                '${does(player, 'lock', 'locks')} ${_them([target])} for $length',
              );
        if (roll == 0) {
          addStep(time, () => _announce(text));
        } else {
          _showEffect(event, time, text);
        }
      case KroneBanned(:final player, :final card):
        _showEffect(
          event,
          time,
          tr(
            '${does(player, 'verbietest', 'verbietet')} '
                '${nameOfCard(card)} für ${rounds(event.rounds)}',
            '${does(player, 'ban', 'bans')} ${nameOfCard(card)} for '
                '${rounds(event.rounds)}',
          ),
        );
      case KroneWard(:final player, :final attack):
        final length = rounds(event.rounds);
        _showEffect(
          event,
          time,
          attack
              ? tr(
                  'Nur ${player == human ? 'du kannst' : '${nameOf(player)} kann'} '
                      '$length lang Fähigkeiten nutzen',
                  'Only ${player == human ? 'you' : nameOf(player)} can use '
                      'abilities for $length',
                )
              : tr(
                  '${does(player, 'bist', 'ist')} für $length gegen Negatives '
                      'geschützt',
                  '${does(player, 'are', 'is')} safe from negative cards for $length',
                ),
        );
      case KroneThrown():
        _showEffect(event, time, null);
      case KroneShifted(:final target, :final amount):
        addStep(time, () {
          final whose = target == human
              ? tr('Deine Karten', 'Your cards')
              : tr(
                  'Die Karten von ${nameOf(target)}',
                  "${nameOf(target)}'s cards",
                );
          _announce(
            tr(
              '$whose sind ${rounds(event.rounds)} lang um ${amount.abs()} '
                  '${amount < 0 ? 'niedriger' : 'höher'}',
              '$whose are ${amount.abs()} ${amount < 0 ? 'lower' : 'higher'} for '
                  '${rounds(event.rounds)}',
            ),
          );
        });
      case KroneShielded(:final player, :final against):
        _showEffect(
          event,
          time,
          tr(
            'Die Galionsfigur schützt ${_them([player])} vor: ${against.label}. '
                'Sie hält ${rounds(event.rounds)}',
            'The figurehead protects ${_them([player])} from: '
                '${against.label}. She lasts ${rounds(event.rounds)}',
          ),
        );
      case KroneBlocked(:final player, :final against):
        addStep(
          time,
          () => _announce(
            tr(
              '${does(player, 'bist', 'ist')} geschützt vor: ${against.label}',
              '${does(player, 'are', 'is')} protected from: ${against.label}',
            ),
          ),
        );
      case KroneLaid(:final player, :final card):
        addStep(time, () {
          if (kroneLiesOpen(card)) {
            _announce(
              tr(
                '${does(player, 'hast', 'hat')} den ${nameOfCard(card)}',
                '${does(player, 'have', 'has')} the ${nameOfCard(card)}',
              ),
            );
          } else {
            _staying.add(card);
            _announce(
              isDarkMage(card)
                  ? tr(
                      'Schwarzmagierin wirkt bald doppelt für ${_whom(player)}',
                      'The dark sorceress will soon work twice for ${_whom(player)}',
                    )
                  : tr(
                      '${nameOfCard(card)} bleibt vor ${_whom(player)} liegen',
                      '${nameOfCard(card)} stays in front of ${_whom(player)}',
                    ),
            );
          }
        });
      case KroneGone(:final player, :final card, doubled: final doubled?):
        _show(
          time,
          KroneReveal(
            nameOfCard(card),
            tr(
              '${does(player, 'verdoppelst', 'verdoppelt')} damit: '
                  '${doubled.label}',
              '${does(player, 'double', 'doubles')} with it: ${doubled.label}',
            ),
            [card],
          ),
          '${does(player, tr('verdoppelst', 'double'), tr('verdoppelt', 'doubles'))} ${doubled.label}',
        );
      case KroneGone(:final card) when lookOf(card) == KroneAbility.phantom:
        addStep(
          time,
          () => _announce(
            tr(
              'Niemand will das Phantom, es ist fort',
              'Nobody wants the phantom, it is gone',
            ),
          ),
        );
      case KroneGone(:final player, :final card):
        final used = switch (lookOf(card)) {
          KroneAbility.masterBuilder || KroneAbility.scholar => false,
          final ability => !(ability?.isPlace ?? false),
        };
        addStep(
          time,
          () => _announce(
            tr(
              '${nameOfCard(card)} vor ${_whom(player)} ist '
                  '${used ? 'verbraucht' : 'weg'}',
              '${nameOfCard(card)} in front of ${_whom(player)} is '
                  '${used ? 'used up' : 'gone'}',
            ),
          ),
        );
      case KroneMoved(:final player, :final card):
        addStep(
          time,
          () => _announce(
            tr(
              '${does(player, 'wechselst', 'wechselt')} den Ort: '
                  '${nameOfCard(card)}',
              '${does(player, 'change', 'changes')} the place: '
                  '${nameOfCard(card)}',
            ),
          ),
        );
      case KroneStripped(:final player, :final cards):
        final names = inWords([for (final c in cards) nameOfCard(c)]);
        _show(
          time,
          KroneReveal(
            KroneAbility.breakwater.label,
            cards.length == 1
                ? tr(
                    'Diese Karte verliert ihre Fähigkeit.',
                    'This card loses its ability.',
                  )
                : tr(
                    'Diese Karten verlieren ihre Fähigkeit.',
                    'These cards lose their abilities.',
                  ),
            cards,
          ),
          tr(
            '${does(player, 'nimmst', 'nimmt')} $names die Fähigkeit',
            '${does(player, 'take', 'takes')} the ability from $names',
          ),
        );
      case KroneDiscarded(
        :final player,
        ability: KroneAbility.courier,
        :final cards,
      ):
        _show(
          time,
          KroneReveal(
            KroneAbility.courier.label,
            tr(
              'Alles, was gerade läuft, ist jetzt schneller vorbei.',
              'Everything that is running ends sooner now.',
            ),
            cards,
          ),
          tr(
            '${does(player, 'verkürzt', 'verkürzt')} mit der Eilbotin alle '
                'Zeiten',
            '${does(player, 'shorten', 'shortens')} all durations with the '
                'courier',
          ),
          () => _putAway(player, cards),
        );
      case KroneDiscarded(:final player, :final ability, :final cards):
        final both = ability == KroneAbility.reaper && cards.length > 1;
        final what = tr(
          '${does(player, 'legst', 'legt')} ${both ? 'beide ' : ''}ab:',
          '${does(player, 'discard', 'discards')}${both ? ' both' : ''}:',
        );
        _show(
          time,
          KroneReveal(ability.label, what, cards),
          '$what ${inWords([for (final c in cards) nameOfCard(c)])}',
          () => _putAway(player, cards),
        );
      case KroneHanded(:final from, :final to, :final count, :final ability):
        final gives =
            '${does(from, tr('gibst', 'give'), tr('gibt', 'gives'))} ${_whom(to)} '
            '${switch (ability) {
              KroneAbility.klabauter => tr('den Klabautermann', 'the klabautermann'),
              KroneAbility.pirateTreasure => tr('den Piratenschatz', 'the pirate treasure'),
              KroneAbility.phantom => tr('das Phantom', 'the phantom'),
              _ when ability == KroneAbility.captain || ability.isPirate => tr('den Piratenschatz', 'the pirate treasure'),
              _ => _cards(count),
            }}';
        void move() {
          active = from;
          _hand(event);
        }
        if (ability != KroneAbility.klabauter && event.involves(human)) {
          _show(
            time,
            KroneReveal(
              ability.label,
              to == human
                  ? tr(
                      'Du bekommst von ${nameOf(from)}:',
                      'You get from ${nameOf(from)}:',
                    )
                  : tr('Du gibst ${nameOf(to)}:', 'You give ${nameOf(to)}:'),
              event.cards!,
            ),
            gives,
            move,
          );
        } else {
          addStep(time, () {
            move();
            _announce(gives);
          });
        }
        addStep(0, () => freshCards = const {});
      case KroneClaimed(:final player, :final target, :final card):
        final result = event.hit
            ? tr('Treffer', 'hit')
            : tr('nicht da', 'not there');
        addStep(time, () {
          active = player;
          _announce(
            event.ability == KroneAbility.twinBlade
                ? '${does(player, tr('nennst', 'name'), tr('nennt', 'names'))} '
                      '${nameOfCard(card)}: $result'
                : tr(
                    '${does(player, 'forderst', 'fordert')} von '
                        '${_whom(target)} ${nameOfCard(card)}: $result',
                    '${does(player, 'demand', 'demands')} ${nameOfCard(card)} from '
                        '${_whom(target)}: $result',
                  ),
          );
        });
      case KroneCast(
        ability: KroneAbility.goldenScepter || KroneAbility.schemer,
        :final player,
      ):
        // Welche Karte es ist, sehen alle.
        _showEffect(
          event,
          time,
          tr(
            '${nameOfCard(event.card!)} von ${_whom(event.target ?? player)} ist um '
                '${kroneOneAsFive(event.roll)} '
                '${event.ability == KroneAbility.schemer ? 'niedriger' : 'höher'}',
            '${whose(event.target ?? player, first: true)} '
                '${nameOfCard(event.card!)} is ${kroneOneAsFive(event.roll)} '
                '${event.ability == KroneAbility.schemer ? 'lower' : 'higher'}',
          ),
        );
      case KroneCast(
        ability: final ability &&
            (KroneAbility.navigator || KroneAbility.moonTemple),
        :final player,
        rounds: final change,
      ):
        addStep(
          time,
          () => _announce(
            tr(
              '${ability == KroneAbility.navigator ? '${does(player, 'steuerst', 'steuert')} mit der Navigatorin' : '${does(player, 'nutzt', 'nutzt')} den Mondtempel'}: '
                  '${nameOfCard(event.card!)} wirkt ${rounds(change.abs())} '
                  '${change < 0 ? 'kürzer' : 'länger'}',
              '${ability == KroneAbility.navigator ? '${does(player, 'steer', 'steers')} with the navigator' : '${does(player, 'use', 'uses')} the moon temple'}: '
                  '${nameOfCard(event.card!)} lasts ${rounds(change.abs())} '
                  '${change < 0 ? 'shorter' : 'longer'}',
            ),
          ),
        );
      case KroneCast(ability: KroneAbility.silverDwarf, :final player):
        addStep(
          time,
          () => _announce(
            '${does(player, tr('nennst', 'ask'), tr('nennt', 'asks'))} ${_whom(event.target!)}: '
            '${rankName(Rank.values[event.value!])}',
          ),
        );
      case KroneCast(ability: KroneAbility.sunTemple, :final player):
        final height = event.value!;
        addStep(
          time,
          () => _announce(
            tr(
              '${does(player, 'forderst', 'fordert')} von '
                  '${_whom(event.target!)}: '
                  '${height < 0 ? 'eine Karte ab Bube' : rankName(Rank.values[height])}',
              '${does(player, 'demand', 'demands')} from '
                  '${_whom(event.target!)}: '
                  '${height < 0 ? 'a card from jack upwards' : rankName(Rank.values[height])}',
            ),
          ),
        );
      // Hier ist nichts gewürfelt.
      case KroneCast(roll: 0):
        addStep(time, () => _announce(_castText(event)));
      case KroneCast():
        _showEffect(event, time, _castText(event));
      case KroneGiftsRolled(:final player):
        _showEffect(
          event,
          time,
          tr(
            'So viele Karten schenken die anderen ${_whom(player)}',
            'The others give ${_whom(player)} this many cards',
          ),
        );
      case KroneFeat(ability: KroneAbility.shellGamer, :final player):
        final [one, two] = event.cards;
        _show(
          time,
          KroneReveal(
            event.ability.label,
            tr(
              'Diese Karten tauschen ihre Fähigkeiten.',
              'These cards swap their abilities.',
            ),
            event.cards,
          ),
          tr(
            '${does(player, 'vertauschst', 'vertauscht')} die Fähigkeiten von '
                '${kroneCardName(one)} und ${kroneCardName(two)}',
            '${does(player, 'swap', 'swaps')} the abilities of '
                '${kroneCardName(one)} and ${kroneCardName(two)}',
          ),
        );
      case KroneFeat(ability: KroneAbility.monastery, :final player):
        final card = event.cards.single;
        _show(
          time,
          KroneReveal(
            event.ability.label,
            tr(
              'Diese Karte hat in dieser Runde keine Fähigkeit.',
              'This card has no ability in this round.',
            ),
            event.cards,
          ),
          tr(
            '${does(player, 'nimmst', 'nimmt')} ${nameOfCard(card)} für eine '
                'Runde die Fähigkeit',
            '${does(player, 'take', 'takes')} the ability from '
                '${nameOfCard(card)} for one round',
          ),
        );
      case KroneFeat(
        ability: KroneAbility.mutineer,
        :final player,
        cards: [final aim],
      ):
        _show(
          time,
          KroneReveal(
            event.ability.label,
            tr(
              'Auf diese Karte wartet der Meuterer.',
              'The mutineer is waiting for this card.',
            ),
            event.cards,
          ),
          tr(
            '${player == human ? 'Dein Meuterer' : 'Der Meuterer von ${nameOf(player)}'} '
                'wartet auf: ${nameOfCard(aim)}',
            '${whose(player, first: true)} mutineer is waiting for: '
                '${nameOfCard(aim)}',
          ),
        );
      case KroneFeat(ability: KroneAbility.privyCouncil, :final player):
        final target = event.target!;
        final names = inWords([for (final c in event.cards) nameOfCard(c)]);
        _show(
          time,
          KroneReveal(
            event.ability.label,
            tr(
              '${does(target, 'musst', 'muss')} diese Karten zurücknehmen.',
              '${does(target, 'have', 'has')} to take these cards back.',
            ),
            event.cards,
          ),
          tr(
            '${does(player, 'lässt', 'lässt')} ${_them([target])} zurücknehmen: '
                '$names',
            '${does(player, 'make', 'makes')} ${_them([target])} take back: '
                '$names',
          ),
        );
      case KroneFeat(ability: KroneAbility.seer, :final player):
        _show(
          time,
          KroneReveal(
            event.ability.label,
            tr(
              '${does(player, 'bekommst', 'bekommt')} sie, sobald sie jemand '
                  'ausspielt oder ablegt.',
              '${does(player, 'get', 'gets')} '
                  '${event.cards.length == 1 ? 'it' : 'them'} as soon as someone '
                  'plays or discards ${event.cards.length == 1 ? 'it' : 'them'}.',
            ),
            event.cards,
          ),
          tr(
            'Die Seherin sagt ${_whom(player)} voraus: '
                '${inWords([for (final c in event.cards) nameOfCard(c)])}',
            'The seer promises ${_whom(player)}: '
                '${inWords([for (final c in event.cards) nameOfCard(c)])}',
          ),
        );
      case KroneFeat(ability: KroneAbility.scholar, :final player):
        addStep(
          time,
          () => _announce(
            tr(
              '${player == human ? 'Dein Gelehrter' : 'Der Gelehrte von ${nameOf(player)}'} '
                  'lernt: ${event.other!.label}',
              '${whose(player, first: true)} scholar learns: '
                  '${event.other!.label}',
            ),
          ),
        );
      case KroneFeat():
        addStep(time, () => _announce(_featText(event)));
      case KroneAnnounced(:final player, :final ability, :final target):
        addStep(_announceMs, () {
          announced = event;
          _reacted = false;
          if (canPrevent) freshCards = hand.where(_isRuneShield).toSet();
          final whom = switch (target) {
            null => '',
            _ when target == player => tr(
              ' gegen ${player == human ? 'dich' : 'sich'} selbst',
              ' against ${player == human ? 'yourself' : 'themselves'}',
            ),
            _ => tr(' gegen ${_them([target])}', ' against ${_them([target])}'),
          };
          message =
              '${does(player, tr('nutzt', 'use'), tr('nutzt', 'uses'))} ${ability.label}$whom';
        });
        addStep(0, () {
          // Wer nichts tut, lässt es zu. Wer gerade erst zurückkommt, wird
          // stattdessen in Ruhe gefragt.
          if (canPrevent) {
            freshCards = const {};
            if (!skipping) _react(const []);
          }
          announced = null;
        });
      case KroneItemUsed(:final player, :final card, :final left):
        final isKey = situation.ownAbilityOf(card) == KroneAbility.worldKey;
        addStep(
          time,
          () => _announce(
            isKey
                ? tr(
                    '${does(player, 'kündigst', 'kündigt')} eine Nebenrunde an',
                    '${does(player, 'announce', 'announces')} a side round',
                  )
                : '${does(player, tr('nutzt', 'use'), tr('nutzt', 'uses'))} ${nameOfCard(card)}'
                      '${left == 0 ? '' : tr(', noch $left×', ', $left× left')}',
          ),
        );
      case KroneReseated(
        ability: KroneAbility.privyCouncil,
        :final player,
        seating: [_, ...final others],
      ):
        // Das gilt nur für einen Stich, dafür rücken die Plätze nicht um.
        addStep(
          time,
          () => _announce(
            tr(
              '${does(player, 'bestimmst', 'bestimmt')}: Es '
                  '${others.length == 1 ? 'folgt' : 'folgen'} '
                  '${[for (final p in others)
                    if (!places.containsKey(p)) p == human ? 'du' : nameOf(p)].join(', dann ')}',
              '${does(player, 'decide', 'decides')}: next '
                  '${[for (final p in others)
                    if (!places.containsKey(p)) p == human ? 'you' : nameOf(p)].join(', then ')}',
            ),
          ),
        );
      case KroneReseated(:final player, :final seating):
        addStep(time, () {
          final at = seating.indexOf(watching ? 0 : human);
          _seating = [...seating.skip(at), ...seating.take(at)];
          _announce(
            tr(
              '${does(player, 'änderst', 'ändert')} die Reihenfolge der Spieler',
              '${does(player, 'change', 'changes')} the order of the players',
            ),
          );
        });
      case KronePuppet(
        :final player,
        :final target,
        :final cards,
        :final tricks,
      ):
        final text = tr(
          '${does(player, 'spielst', 'spielt')} '
              '${tricks == 1 ? 'jetzt' : 'zwei Stiche lang'} für '
              '${target == human ? 'dich' : nameOf(target)}',
          '${does(player, 'play', 'plays')} for ${_whom(target)} '
              '${tricks == 1 ? 'now' : 'for two tricks'}',
        );
        if (cards == null) {
          addStep(time, () => _announce(text));
        } else {
          _show(
            time + 2000,
            KroneReveal(
              KroneAbility.siren.label,
              tr(
                'Diese Karten hat ${nameOf(target)}:',
                '${nameOf(target)} has these cards:',
              ),
              cards,
            ),
            text,
          );
        }
      case KroneRetreat(:final player):
        addStep(
          time,
          () => _announce(
            tr(
              '${does(player, 'zeigst', 'zeigt')} die Vampirin und '
                  'setzt zwei Stiche aus',
              '${player == human ? 'You reveal the vampire and sit' : '${nameOf(player)} reveals the vampire and sits'} '
                  'out two tricks',
            ),
          ),
        );
      case KroneRisen():
        addStep(
          time,
          () => _announce(
            tr(
              'Die Vampirin ist jetzt ein Joker',
              'The vampire is a joker now',
            ),
          ),
        );
      case KroneShattered(:final player):
        addStep(time, () {
          _announce(
            player == human
                ? tr(
                    'Dein Drache beendet die Fähigkeiten in diesem Stich',
                    'Your dragon ends the abilities in this trick',
                  )
                : tr(
                    'Der Drache von ${nameOf(player)} beendet die Fähigkeiten in '
                        'diesem Stich',
                    "${nameOf(player)}'s dragon ends the abilities in this trick",
                  ),
          );
        });
      case KroneTaken(:final player, :final cards):
        addStep(time, () {
          _takeFromPile(player, cards);
          _announce(_takenText(event));
        });
        if (player == human) addStep(0, () => freshCards = const {});
      case KroneDemanded(:final from, :final to, :final cards):
        addStep(time, () {
          active = to;
          // Eine Karte geht für den Zöllner zurück.
          handSizes[from] -= event.count - 1;
          handSizes[to] += event.count - 1;
          makeSound(CardSound.draw);
          dealtHandSize = max(dealtHandSize, _ownSize);
          final involved = event.involves(human);
          if (involved) {
            demand = event;
            freshCards = {if (to == human) ...cards! else event.collector};
          }
          final what = involved
              ? inWords([for (final c in cards!) nameOfCard(c)])
              : event.count == 1
              ? tr('eine Karte', 'one card')
              : tr('zwei Karten', 'two cards');
          _announce(
            tr(
              '${does(to, 'schickst', 'schickt')} ${_whom(from)} den Zöllner '
                  'und ${to == human ? 'bekommst' : 'bekommt'} '
                  '$what',
              '${does(to, 'send', 'sends')} ${_whom(from)} the toll collector '
                  'and ${to == human ? 'get' : 'gets'} $what',
            ),
          );
        });
        addStep(0, () {
          demand = null;
          freshCards = const {};
          message = null;
        });
      case KroneTrickWon(:final player):
        addStep(time - 600, () {
          active = null;
          _removeFromPile(_staying);
          _staying.clear();
        });
        addStep(480, () {
          sweepTo = player;
          message = player == human
              ? tr('Der Stich gehört dir', 'The trick is yours')
              : tr(
                  'Stich für ${nameOf(player)}',
                  'Trick for ${nameOf(player)}',
                );
          course.win(player);
          remark(TauntOccasion.trickWon, [player]);
        });
        addStep(120, () {
          pile.clear();
          passed.clear();
          satOut.clear();
          resting.clear();
          sweepTo = null;
          message = null;
        });
      case KroneFinished(:final player, :final place):
        addStep(time, () {
          places[player] = place;
          course.finish(player, place);
          if (player == human) {
            message = tr(
              'Du bist fertig: Platz ${place + 1}',
              'You are finished: place ${place + 1}',
            );
          }
          _remarkOnFinish(player, place);
        });
    }
  }

  /// Zeigt [cards] und bucht sie mit [move] um.
  void _show(
    int time,
    KroneReveal cards,
    String text, [
    void Function()? move,
  ]) {
    addStep(time, () {
      move?.call();
      reveal = cards;
      _announce(text);
    });
    addStep(0, () => reveal = null);
  }

  /// Der Würfel rollt, dann steht fest, wie lange [event] wirkt. Ohne [text]
  /// entscheidet erst noch jemand, was die Augen bedeuten.
  void _showEffect(KroneEvent event, int time, String? text) {
    addStep(_rollMs, () {
      effect = event;
      rollSettled = false;
      message = null;
    });
    addStep(time - _rollMs, () {
      rollSettled = true;
      if (text != null) _announce(text);
    });
    addStep(0, () => effect = null);
  }

  void _removeFromPile(List<Card> cards) {
    for (final (i, play) in pile.indexed.toList().reversed) {
      final left = play.cards.where((c) => !cards.contains(c)).toList();
      if (left.isEmpty) {
        pile.removeAt(i);
      } else {
        pile[i] = TablePlay(play.id, play.player, left);
      }
    }
  }

  void _takeFromPile(int player, List<Card> cards) {
    _removeFromPile(cards);
    handSizes[player] += cards.length;
    makeSound(CardSound.draw);
    if (player != human) return;
    dealtHandSize = max(dealtHandSize, _ownSize);
    freshCards = cards.toSet();
  }

  /// [player] legt [cards] ab, ohne sie auszuspielen.
  void _putAway(int player, List<Card> cards) {
    handSizes[player] -= cards.length;
    makeSound(CardSound.play);
  }

  /// Bucht die Karten von [gift] um.
  void _hand(KroneGift gift) {
    handSizes[gift.from] -= gift.count;
    handSizes[gift.to] += gift.count;
    makeSound(CardSound.draw);
    if (!gift.involves(human)) return;
    dealtHandSize = opening ? _ownSize : max(dealtHandSize, _ownSize);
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

  /// So viele Ereignisse waren zuletzt abgespielt.
  int _settledAt = 0;

  @override
  void settle(KroneSnapshot table) {
    if (table.phase != MatchPhase.playing) {
      endRound(matchOver: table.phase == MatchPhase.matchOver);
      return;
    }
    final player = table.toMove;
    awaitMove(player);
    message = null;
    // Was für die Jägerin gewählt war, passt vielleicht nicht mehr.
    if (_settledAt != table.events.length && !canPlay) selected.clear();
    _settledAt = table.events.length;
    if (table.question?.ability == KroneAbility.runeShield) {
      // Die Antwort ist schon unterwegs.
      if (_reacted) stage = TableStage.watching;
      return;
    }
    if (player == null) {
      message = tr('Gleich geht es weiter', 'It continues shortly');
      return;
    }
    if (_awaitsTribute(table)) {
      if (player != human) {
        message = tr(
          '${nameOf(player)} sucht den Tribut aus',
          '${nameOf(player)} is choosing the tribute',
        );
      }
      return;
    }
    // Nach den letzten Almosen steht schon fest, wer beginnt.
    if (table.question != null) return;
    final last = table.events.lastOrNull;
    final prince = table.lastFinishOrder?[1];
    if (last == null || last is KroneAlms && last.from == prince) {
      message = tr(
        '${nameOf(player)} entscheidet noch etwas',
        '${nameOf(player)} still has to decide something',
      );
      return;
    }
    if (last is! KroneTribute && last is! KroneAlms) return;
    if (player == human) {
      stage = TableStage.returnCards;
    } else {
      stage = TableStage.exchanging;
      message = tr(
        '${nameOf(player)} sucht Almosen aus',
        '${nameOf(player)} is choosing alms',
      );
    }
  }

  /// Jemand sucht noch aus, welche von gleich hohen Karten er abgibt.
  static bool _awaitsTribute(KroneSnapshot table) =>
      table.lastFinishOrder != null &&
      table.events.whereType<KroneTribute>().length < 2;

  @override
  bool get hasFinished => places.containsKey(human);
}
