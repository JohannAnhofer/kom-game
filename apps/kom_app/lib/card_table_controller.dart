import 'dart:async';
import 'dart:collection';

import 'package:card_core/card_core.dart';
import 'package:flutter/foundation.dart';

import 'card_sounds.dart' show CardSound;
import 'taunt_board.dart';
import 'widgets/playing_card.dart' show CardFigure;

/// Karten, die ein Spieler zusammen auf den Tisch gelegt hat.
class TablePlay<C extends TableCard> {
  const TablePlay(this.id, this.player, this.cards, {this.meld});
  final int id;
  final int player;
  final List<C> cards;

  /// Mit dieser Karte wurde ein Paar angesagt.
  final PairMeld? meld;
}

/// Ein angesagtes Paar: die andere Karte, die nur hergezeigt wird und auf der
/// Hand bleibt, und die Augen dafür.
typedef PairMeld = ({TableCard mate, int eyes});

/// Was der Spieler gerade tun kann.
enum TableStage {
  /// Andere spielen oder eine Animation läuft.
  watching,
  yourTurn,

  /// Die anderen tauschen noch Karten.
  exchanging,

  /// Als Präsident oder Vize Karten zurückgeben.
  returnCards,

  /// Als Letzter oder Vorletzter sehen, was getauscht wurde.
  exchangeResult,
  roundOver,
  matchOver,
}

/// Was jeder Kartentisch der Oberfläche bietet, unabhängig vom Spiel. Der
/// Mensch vor dem Gerät sitzt immer auf Platz 0, außer es zeigt nur den Tisch.
///
/// Züge stehen sofort fest. Damit man ihnen folgen kann, werden sie als
/// Schritte nacheinander abgespielt; [pile] und [handSizes] zeigen immer den
/// schon abgespielten Stand. Gespielt wird mit Karten [C].
abstract class CardTableController<C extends TableCard> extends ChangeNotifier {
  CardTableController({
    required this.pace,
    required this.quickSelect,
    this.watching = false,
  });

  static double normalPace() => 1;
  static bool always() => true;

  /// Das Gerät zeigt nur den Tisch, davor sitzt niemand. Dann hat auch Platz 0
  /// einen Namen, und es gibt keine Hand.
  final bool watching;

  /// Platz des Menschen vor dem Gerät; einer, den es nicht gibt, wenn es nur
  /// den Tisch zeigt.
  int get human => watching ? -1 : 0;

  /// Faktor für alle Wartezeiten, 0 = ohne Wartezeit.
  final double Function() pace;

  /// Ein Tipp wählt gleich alle passenden Karten einer Höhe. Gilt nur für
  /// Spiele, in denen man mehrere zusammen legt.
  final bool Function() quickSelect;

  TableStage stage = TableStage.watching;

  /// Die Runde ist vorbei, vielleicht auch die ganze Partie.
  bool get isRoundOver =>
      stage == TableStage.roundOver || stage == TableStage.matchOver;

  // Abgespielter Stand des Tisches.
  final List<TablePlay<C>> pile = [];
  List<int> handSizes = const [];

  /// Wer gerade am Zug ist (hervorgehoben), sonst `null`.
  int? active;

  int? _sweepTo;

  /// Der Stich wandert gerade zu diesem Spieler.
  int? get sweepTo => _sweepTo;
  set sweepTo(int? player) {
    if (player != null) makeSound(CardSound.collect);
    _sweepTo = player;
  }

  /// Die Runde beginnt gerade: Zuerst wird gemischt, dann ausgeteilt.
  bool get isDealing => _dealing;
  bool _dealing = false;

  /// Kurzer Hinweis über der Hand.
  String? message;

  /// Karten, die neu auf die Hand gekommen sind.
  Set<C> freshCards = const {};

  /// Eigene Handkarten vor dem ersten Zug, bestimmt den Platz für die Hand.
  int dealtHandSize = 0;

  /// Für so viele Karten werden gerade Reihen auf der Hand gebildet.
  int get handSpace => hand.length;

  /// Vom Menschen ausgewählte Karten.
  final Set<C> selected = {};

  /// Was die Spieler gerade sagen.
  final TauntBoard taunts = TauntBoard();
  BotTalk _talk = BotTalk(0);
  Timer? _patience;
  bool _skipping = false;

  /// Ein Verlauf wird ohne Animation nachgeholt.
  @protected
  bool get skipping => _skipping;

  final Queue<(Duration, VoidCallback)> _steps = Queue();
  Timer? _timer;
  int _nextPlayId = 0;

  @protected
  bool disposed = false;

  int get playerCount;
  int get roundNumber;

  /// Die Spieler, wie sie im Uhrzeigersinn sitzen, der Mensch zuerst.
  List<int> get seating => [for (var p = 0; p < playerCount; p++) p];
  List<C> get hand;

  /// Die Hand in der Reihenfolge, in der sie gezeigt wird.
  List<C> get sortedHand;

  /// Karten mit gleichem Schlüssel liegen auf der Hand beisammen.
  Object handGroup(C card);

  /// Figur auf [card], wenn sie eine eigene Fähigkeit hat.
  CardFigure? figureOf(C card) => null;

  /// Handkarten, die gerade gelegt werden dürfen.
  Set<C> get playableCards;

  /// Ob ein Tipp auf die Hand gerade etwas bewirkt.
  bool get canSelect;

  String nameOf(int player);

  /// „Du spielst an“ oder „Resi spielt an“. Ohne [first] steht es mitten im
  /// Satz: „du spielst an“.
  String does(int player, String you, String other, {bool first = true}) =>
      player == human
      ? '${first ? tr('Du', 'You') : tr('du', 'you')} $you'
      : '${nameOf(player)} $other';

  /// Das Bild eines Mitspielers, siehe [SeatInfo.picture].
  String? pictureOf(int player);

  /// Zusatz unter dem Namen, z. B. wenn die Verbindung weg ist.
  String? noteOf(int player) => null;

  /// Tipp auf eine Handkarte.
  void toggle(C card);

  void nextRound();

  // --- Sprüche -------------------------------------------------------------

  /// Hier spielt von Anfang an die KI.
  @protected
  bool isBot(int player);

  /// Der Mensch bringt einen Spruch.
  void taunt(Taunt taunt);

  /// Neue Runde, neue Sprüche.
  @protected
  void beginTalk(int round) => _talk = BotTalk(round);

  /// Meldet der KI einen Zug mit [cards].
  @protected
  void notePlay(List<C> cards) =>
      _talk.played(cards.fold(0, (sum, c) => sum + c.id));

  /// Ein Anlass, zu dem die KI auf einem der Plätze [players] etwas sagen
  /// könnte. Muss auf allen Geräten in derselben Reihenfolge kommen, siehe
  /// [BotTalk].
  @protected
  void remark(TauntOccasion occasion, Iterable<int> players) =>
      _show(_talk.consider(occasion, _botNames(players)));

  @protected
  Iterable<int> othersThan(int player) => [
    for (var p = 0; p < playerCount; p++)
      if (p != player) p,
  ];

  Iterable<String> _botNames(Iterable<int> players) =>
      players.where(isBot).map(nameOf);

  void _show(BotRemark? remark) {
    if (remark == null || _skipping) return;
    for (var p = 0; p < playerCount; p++) {
      if (isBot(p) && nameOf(p) == remark.speaker) {
        taunts.say(p, remark.taunt);
      }
    }
  }

  /// So lange darf ein Mensch überlegen, bis die KI stichelt.
  static const patience = Duration(seconds: 12);

  void _awaitPerson() {
    final player = active;
    if (disposed || player == null || isBot(player)) return;
    // Es geht schon weiter.
    if (_timer?.isActive ?? false) return;
    _patience = Timer(
      patience,
      () => _show(_talk.waiting(_botNames(othersThan(player)))),
    );
  }

  // --- Geräusche -----------------------------------------------------------

  final Set<void Function(CardSound)> _soundListeners = {};

  /// Meldet [listener] jedes Geräusch der Karten in dem Moment, in dem es zu
  /// hören sein soll. Auf [CardSound.shuffle] folgt nach dem Mischen von selbst
  /// das Austeilen.
  void addSoundListener(void Function(CardSound) listener) =>
      _soundListeners.add(listener);

  void removeSoundListener(void Function(CardSound) listener) =>
      _soundListeners.remove(listener);

  @protected
  void makeSound(CardSound sound) {
    if (_skipping) return;
    for (final listener in [..._soundListeners]) {
      listener(sound);
    }
  }

  // --- Abspielen -----------------------------------------------------------

  /// Räumt den Tisch für eine neue Runde ab.
  @protected
  @mustCallSuper
  void clearTable() {
    pile.clear();
    selected.clear();
    sweepTo = null;
    active = null;
    message = null;
    freshCards = const {};
    _dealing = true;
    makeSound(CardSound.shuffle);
  }

  /// Zeit zum Mischen, Austeilen und Umschauen, bevor es losgeht. Ohne
  /// [shuffle] sind die Karten schon ausgeteilt.
  @protected
  void addDealSteps({bool shuffle = true}) {
    if (shuffle) addStep(tableShuffleTime.inMilliseconds, () {});
    addStep(tableDealTime.inMilliseconds, () => _dealing = false);
  }

  /// Reiht einen Schritt ein: [show] ändert den Tisch, danach vergeht [ms].
  @protected
  void addStep(int ms, VoidCallback show) =>
      _steps.add((Duration(milliseconds: ms), show));

  @protected
  void addToPile(int player, List<C> cards, {PairMeld? meld}) {
    pile.add(TablePlay(_nextPlayId++, player, cards, meld: meld));
    handSizes[player] -= cards.length;
    makeSound(CardSound.play);
  }

  /// Spielt die eingereihten Schritte ab und ruft danach [onPlayedOut] auf.
  @protected
  void runSteps() {
    _patience?.cancel();
    stage = TableStage.watching;
    notifyListeners();
    _runSteps();
  }

  /// Übernimmt die eingereihten Schritte ohne Animation, z. B. nach einer
  /// Neuverbindung.
  @protected
  void skipSteps() {
    _skipping = true;
    while (_steps.isNotEmpty) {
      _steps.removeFirst().$2();
    }
    _skipping = false;
    _dealing = false;
    message = null;
  }

  /// Alles ist abgespielt: Wie geht es weiter?
  @protected
  void onPlayedOut();

  /// Zusätzlicher Faktor zu [pace]. Ist der Mensch schon fertig, läuft der Rest
  /// schneller.
  double get haste => hasFinished ? 0.4 : 1;

  /// Der Mensch vor dem Gerät schaut in dieser Runde nur noch zu.
  @protected
  bool get hasFinished => false;

  @protected
  Duration scaled(Duration d) => d * pace() * haste;

  void _runSteps() {
    if (disposed) return;
    if (_steps.isEmpty) {
      onPlayedOut();
      _awaitPerson();
      return;
    }
    final (wait, show) = _steps.removeFirst();
    show();
    notifyListeners();
    _timer = Timer(scaled(wait), _runSteps);
  }

  @override
  void dispose() {
    disposed = true;
    _timer?.cancel();
    _patience?.cancel();
    taunts.dispose();
    super.dispose();
  }
}
