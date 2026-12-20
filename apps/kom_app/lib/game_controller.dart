import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:praesident_core/praesident_core.dart';

/// Stärke der KI-Gegner.
enum BotLevel {
  easy('Leicht'),
  medium('Mittel');

  const BotLevel(this.label);
  final String label;

  Bot create(Random random) => switch (this) {
    BotLevel.easy => EasyBot(random: random),
    BotLevel.medium => MediumBot(),
  };
}

/// Einstellungen für eine Testpartie gegen die KI.
class GameSetup {
  const GameSetup({
    this.players = 4,
    this.level = BotLevel.medium,
    this.settings = const RuleSettings(),
  });

  final int players;
  final BotLevel level;
  final RuleSettings settings;
}

/// Verbindet den Spielkern mit der Oberfläche: der Mensch sitzt auf
/// Platz 0, alle anderen Plätze spielt die KI.
class GameController extends ChangeNotifier {
  GameController(
    this.setup, {
    Random? random,
    this.botDelay = const Duration(milliseconds: 700),
  }) : _random = random ?? Random() {
    match = Match(
      playerCount: setup.players,
      settings: setup.settings,
      random: _random,
    );
    bots = [
      for (var p = 0; p < setup.players; p++) setup.level.create(_random),
    ];
    _startRound();
  }

  static const int human = 0;

  final GameSetup setup;
  final Random _random;
  final Duration botDelay;
  late final Match match;
  late final List<Bot> bots;

  /// Vom Menschen ausgewählte Karten.
  final Set<Card> selected = {};

  /// Kurzer Verlauf für die Anzeige, neueste Einträge zuerst.
  final List<String> log = [];

  String? message;
  Timer? _timer;
  int _seenEvents = 0;
  bool _disposed = false;

  RoundState? get round => match.round;

  String nameOf(int player) => player == human ? 'Du' : 'KI $player';

  List<Card> get hand => match.hand(human);

  bool get isHumanTurn =>
      match.phase == MatchPhase.playing && round?.toMove == human;

  /// Wie viele Karten der Mensch beim Tausch zurückgeben muss (0 = keine).
  int get humanReturnCount {
    if (match.phase != MatchPhase.exchange) return 0;
    for (final ex in match.pendingReturns) {
      if (ex.to == human) return ex.count;
    }
    return 0;
  }

  /// Die Auswahl ergibt eine Kombination, die gerade gelegt werden darf.
  Combination? get selectedPlay {
    if (!isHumanTurn || selected.isEmpty) return null;
    final combo = Combination.tryCreate(selected.toList(), setup.settings);
    if (combo == null) return null;
    final current = round!.currentCombination;
    if (current != null && !combo.beats(current)) return null;
    return combo;
  }

  void toggle(Card card) {
    if (!selected.remove(card)) selected.add(card);
    message = null;
    notifyListeners();
  }

  void playSelected() {
    final combo = selectedPlay;
    if (combo == null) {
      message = 'Diese Karten kannst du so nicht legen.';
      notifyListeners();
      return;
    }
    round!.play(human, combo.cards);
    selected.clear();
    _afterAction();
  }

  void pass() {
    if (!isHumanTurn || !round!.canPass) return;
    round!.pass(human);
    selected.clear();
    _afterAction();
  }

  void returnSelected() {
    final count = humanReturnCount;
    if (count == 0 || selected.length != count) {
      message = 'Wähle genau $count Karte(n) zum Zurückgeben.';
      notifyListeners();
      return;
    }
    match.returnCards(human, selected.toList());
    selected.clear();
    _log(
      'Du hast ${count == 1 ? 'eine Karte' : '$count Karten'} zurückgegeben.',
    );
    _afterExchange();
  }

  void nextRound() {
    if (match.phase != MatchPhase.roundOver) return;
    _startRound();
  }

  void _startRound() {
    _seenEvents = 0;
    selected.clear();
    match.startNextRound();
    _log('Runde ${match.roundNumber} beginnt.');
    if (match.phase == MatchPhase.exchange) {
      for (final ex in match.exchanges) {
        _log(
          '${nameOf(ex.from)} gibt ${nameOf(ex.to)}: ${ex.forcedCards.join(' ')}',
        );
      }
      for (final ex in match.pendingReturns) {
        if (ex.to == human) continue;
        match.returnCards(
          ex.to,
          bots[ex.to].chooseReturnCards(match.hand(ex.to), ex.count),
        );
        _log('${nameOf(ex.to)} gibt ${ex.count} Karte(n) zurück.');
      }
      if (humanReturnCount > 0) {
        message =
            'Gib $humanReturnCount Karte(n) an '
            '${nameOf(match.pendingReturns.first.from)} zurück.';
        notifyListeners();
        return;
      }
    }
    _afterExchange();
  }

  void _afterExchange() {
    message = null;
    _afterAction();
  }

  void _afterAction() {
    _collectEvents();
    if (match.checkRoundEnd()) {
      _log('Runde ${match.roundNumber} ist vorbei.');
      notifyListeners();
      return;
    }
    notifyListeners();
    _scheduleBot();
  }

  void _scheduleBot() {
    _timer?.cancel();
    final r = round;
    if (match.phase != MatchPhase.playing || r == null || r.isOver) return;
    if (r.toMove == human) return;
    _timer = Timer(botDelay, () {
      if (_disposed) return;
      bots[r.toMove].playTurn(r);
      _afterAction();
    });
  }

  void _collectEvents() {
    final r = round;
    if (r == null) return;
    final events = r.events;
    for (final e in events.skip(_seenEvents)) {
      final who = nameOf(e.player);
      switch (e) {
        case PlayedEvent(:final combination):
          _log('$who legt ${combination.cards.join(' ')}');
        case PassedEvent(:final automatic):
          _log(automatic ? '$who kann nicht und passt' : '$who passt');
        case TrickWonEvent():
          _log('$who gewinnt den Stich');
        case FinishedEvent(:final place):
          _log('$who ist fertig: Platz ${place + 1}');
      }
    }
    _seenEvents = events.length;
  }

  void _log(String line) {
    log.insert(0, line);
    if (log.length > 60) log.removeLast();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
