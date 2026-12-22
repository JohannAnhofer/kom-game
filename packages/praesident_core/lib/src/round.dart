import 'cards.dart';
import 'combination.dart';
import 'moves.dart';
import 'settings.dart';

/// Ein Ereignis im Verlauf einer Runde (für Anzeige, Netzwerk und KI).
sealed class RoundEvent {
  const RoundEvent(this.player);
  final int player;
}

class PlayedEvent extends RoundEvent {
  const PlayedEvent(super.player, this.combination);
  final Combination combination;
}

class PassedEvent extends RoundEvent {
  const PassedEvent(super.player, {this.automatic = false});
  final bool automatic;
}

class TrickWonEvent extends RoundEvent {
  const TrickWonEvent(super.player);
}

class FinishedEvent extends RoundEvent {
  const FinishedEvent(super.player, this.place);

  /// 0 = erster Platz.
  final int place;
}

/// Fehler bei einem unerlaubten Zug.
class IllegalMoveException implements Exception {
  IllegalMoveException(this.message);
  final String message;
  @override
  String toString() => 'IllegalMoveException: $message';
}

/// Eine Runde Präsident: vom ersten Ausspielen bis nur noch ein Spieler
/// Karten hat.
///
/// Sitzplätze sind 0..n-1 im Uhrzeigersinn; „links“ ist der nächste Index.
class RoundState {
  RoundState({
    required List<List<Card>> hands,
    required int leader,
    required this.settings,
  })  : _hands = [for (final h in hands) sortedCards(h)],
        _toMove = leader {
    if (hands.length < 2) {
      throw ArgumentError('mindestens 2 Spieler');
    }
    if (_hands[leader].isEmpty) {
      throw ArgumentError('Anspieler hat keine Karten');
    }
    _skipUnableAutomatically();
  }

  final RuleSettings settings;
  final List<List<Card>> _hands;

  int _toMove;
  Combination? _current;
  int? _lastPlayer;
  final Set<int> _passed = {};
  final Set<int> _acted = {};
  int _consecutivePasses = 0;
  final List<int> _finishOrder = [];
  final List<RoundEvent> _events = [];
  final List<Card> _playedCards = [];

  int get playerCount => _hands.length;

  /// Wer am Zug ist; `-1`, wenn die Runde vorbei ist.
  int get toMove => isOver ? -1 : _toMove;

  /// Die zu schlagende Kombination; `null`, wenn neu angespielt wird.
  Combination? get currentCombination => _current;

  int? get lastPlayer => _lastPlayer;

  /// Wie oft seit der letzten gelegten Kombination gepasst wurde.
  int get consecutivePasses => _consecutivePasses;

  List<Card> hand(int player) => List.unmodifiable(_hands[player]);

  int handSize(int player) => _hands[player].length;

  bool hasFinished(int player) => _finishOrder.contains(player);

  bool hasPassed(int player) => _passed.contains(player);

  /// Ob [player] im laufenden Stich schon gelegt oder gepasst hat.
  bool hasActed(int player) => _acted.contains(player);

  /// Reihenfolge, in der die Spieler fertig wurden (Platz 1 zuerst).
  /// Vollständig, sobald [isOver].
  List<int> get finishOrder => List.unmodifiable(_finishOrder);

  List<RoundEvent> get events => List.unmodifiable(_events);

  /// Alle bisher gelegten Karten dieser Runde.
  List<Card> get playedCards => List.unmodifiable(_playedCards);

  bool get isOver => _finishOrder.length == playerCount;

  int get _activeCount => playerCount - _finishOrder.length;

  /// Erlaubte Kombinationen für den Spieler am Zug.
  List<Combination> legalPlays() {
    if (isOver) return const [];
    return legalCombinations(_hands[_toMove], _current, settings);
  }

  /// Passen ist nur erlaubt, wenn eine Kombination zu schlagen ist.
  bool get canPass => !isOver && _current != null;

  /// Spieler [player] legt [cards].
  void play(int player, List<Card> cards) {
    _checkTurn(player);
    final hand = _hands[player];
    for (final c in cards) {
      if (!hand.contains(c)) {
        throw IllegalMoveException('Karte $c ist nicht auf der Hand');
      }
    }
    final combo = Combination.tryCreate(cards, settings);
    if (combo == null) {
      throw IllegalMoveException('Keine gültige Kombination: $cards');
    }
    final current = _current;
    if (current != null && !combo.beats(current)) {
      throw IllegalMoveException('$combo schlägt $current nicht');
    }
    hand.removeWhere(cards.contains);
    _playedCards.addAll(cards);
    _current = combo;
    _lastPlayer = player;
    _acted.add(player);
    _consecutivePasses = 0;
    _events.add(PlayedEvent(player, combo));

    if (hand.isEmpty) {
      _finish(player);
      if (_activeCount == 1) {
        _finish(_nextActive(player));
        return;
      }
    }
    _advanceAfterAction(player);
  }

  /// Spieler [player] passt.
  void pass(int player) => _pass(player, automatic: false);

  void _pass(int player, {required bool automatic}) {
    _checkTurn(player);
    if (_current == null) {
      throw IllegalMoveException('Beim Anspielen kann nicht gepasst werden');
    }
    _passed.add(player);
    _acted.add(player);
    _consecutivePasses++;
    _events.add(PassedEvent(player, automatic: automatic));
    _advanceAfterAction(player);
  }

  void _checkTurn(int player) {
    if (isOver) throw IllegalMoveException('Die Runde ist vorbei');
    if (player != _toMove) {
      throw IllegalMoveException('Spieler $player ist nicht am Zug');
    }
  }

  void _finish(int player) {
    _finishOrder.add(player);
    _events.add(FinishedEvent(player, _finishOrder.length - 1));
  }

  void _advanceAfterAction(int actor) {
    if (_trickIsOver()) {
      _endTrick();
    } else {
      _toMove = _nextEligible(actor);
    }
    _skipUnableAutomatically();
  }

  bool _trickIsOver() {
    if (_current!.endsTrick) return true;
    if (settings.oneTurnPerTrick) {
      return [
        for (var p = 0; p < playerCount; p++)
          if (!hasFinished(p)) p
      ].every(_acted.contains);
    }
    final last = _lastPlayer!;
    final lastStillIn = !hasFinished(last);
    if (settings.passIsFinal) {
      for (var p = 0; p < playerCount; p++) {
        if (p == last || hasFinished(p) || _passed.contains(p)) continue;
        return false;
      }
      return true;
    }
    final others = _activeCount - (lastStillIn ? 1 : 0);
    return _consecutivePasses >= others;
  }

  void _endTrick() {
    final winner = _lastPlayer!;
    _events.add(TrickWonEvent(winner));
    _current = null;
    _lastPlayer = null;
    _passed.clear();
    _acted.clear();
    _consecutivePasses = 0;
    // Ist der Stichgewinner schon fertig, spielt sein linker Nachbar an.
    _toMove = hasFinished(winner) ? _nextActive(winner) : winner;
  }

  int _nextActive(int from) {
    for (var i = 1; i <= playerCount; i++) {
      final p = (from + i) % playerCount;
      if (!hasFinished(p)) return p;
    }
    throw StateError('kein aktiver Spieler');
  }

  int _nextEligible(int from) {
    for (var i = 1; i <= playerCount; i++) {
      final p = (from + i) % playerCount;
      if (hasFinished(p)) continue;
      if (settings.passIsFinal && _passed.contains(p)) continue;
      return p;
    }
    throw StateError('kein Spieler mehr im Stich');
  }

  void _skipUnableAutomatically() {
    if (!settings.autoPassWhenUnable) return;
    if (!isOver && _current != null && legalPlays().isEmpty) {
      // _pass ruft über _advanceAfterAction erneut diese Methode auf,
      // so werden mehrere Spieler ohne Zug nacheinander übersprungen.
      _pass(_toMove, automatic: true);
    }
  }
}
