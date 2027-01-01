import 'package:card_core/card_core.dart';
import 'package:flutter/foundation.dart' show protected;

import 'card_table_controller.dart';
import 'widgets/playing_card.dart' show CardFigure;

/// Eine Zeile Text, wenn nötig mit Karten.
typedef LogLine = (String text, List<TableCard> cards);

/// Ein Stich im Protokoll.
class LogTrick {
  final List<(int player, List<TableCard> cards)> plays = [];

  /// `null`, solange er nicht fertig ist.
  int? winner;

  /// Ob seine Karten schon zu sehen sind.
  bool visible = true;

  /// Wer nichts gelegt hat, geordnet nach dem Grund, z. B. „Gepasst“.
  final Map<String, List<int>> idle = {};

  /// Was dabei gesagt wurde. Das steht auch bei verdeckten Stichen.
  final List<String> remarks = [];

  /// Was nur zusammen mit den Karten zu sehen ist.
  final List<String> details = [];
}

/// Ein sichtbarer Stich und der wievielte er ist.
typedef NumberedTrick = (int number, LogTrick trick);

/// Was in einer Runde passiert ist, soweit man es schon wissen darf.
class RoundLog {
  RoundLog(
    this.round,
    this.nameOf, {
    String? title,
    String? openingTitle,
    this.closingTitle = 'Talon',
    this.onlyLastTrick = false,
    this.human = 0,
  }) : title = title ?? tr('Runde $round', 'Round $round'),
       openingTitle = openingTitle ?? tr('Ansagen', 'Bidding');

  /// Unterscheidet die Runden einer Partie.
  final int round;
  final String title;
  final String Function(int) nameOf;

  /// Wer „du“ ist, siehe [CardTableController.human].
  final int human;

  /// Was gespielt wird und wie es ausgegangen ist.
  String summary = '';

  /// Zeilen vor dem ersten Stich.
  final String openingTitle;
  final List<LogLine> opening = [];

  /// Stiche ([LogTrick]) und was dazwischen passiert ist ([LogLine]).
  final List<Object> course = [];

  /// Zeilen nach dem letzten Stich.
  final String closingTitle;
  final List<LogLine> closing = [];

  /// Figuren auf den Karten, so wie sie beim Legen aussahen.
  final Map<TableCard, CardFigure> figures = {};

  /// Solange die Runde läuft, liegt von den fertigen Stichen nur der letzte
  /// offen, wie am Tisch.
  final bool onlyLastTrick;

  /// Ob die Runde vorbei ist.
  bool isOver = false;

  LogTrick? _open;

  /// Der laufende Stich, wenn nötig ein neuer.
  LogTrick get openTrick {
    if (_open case final trick?) return trick;
    final trick = _open = LogTrick();
    course.add(trick);
    return trick;
  }

  void play(int player, List<TableCard> cards) =>
      openTrick.plays.add((player, cards));

  void sitOut(int player, String reason) {
    final players = openTrick.idle.putIfAbsent(reason, () => []);
    if (!players.contains(player)) players.add(player);
  }

  /// Der laufende Stich geht an [player].
  void win(int player) {
    openTrick.winner = player;
    _open = null;
  }

  /// Ob die Karten von [trick] zu sehen sind.
  bool shows(LogTrick trick) =>
      trick.visible &&
      (!onlyLastTrick || isOver || trick.winner == null || trick == _last);

  /// Ob ältere Stiche noch verdeckt sind.
  bool get hidesOlder =>
      onlyLastTrick && course.whereType<LogTrick>().any((t) => !shows(t));

  /// [course] zum Anzeigen: Stiche ([NumberedTrick]) und Zeilen ([LogLine]).
  /// Verdeckte Stiche, zu denen es nichts zu sagen gibt, stehen zusammen in
  /// einer Zeile.
  List<Object> get rows {
    final rows = <Object>[];
    var number = 0;
    var folded = 0;
    void add(String text) => rows.add((text, const <TableCard>[]));
    void unfold() {
      if (folded == 0) return;
      final from = number - folded + 1;
      final which = switch (folded) {
        1 => tr('$number.', '$number'),
        2 => tr('$from. und $number.', '$from and $number'),
        _ => tr('$from. bis $number.', '$from to $number'),
      };
      add(
        tr(
          '$which Stich: verdeckt',
          '${folded == 1 ? 'Trick' : 'Tricks'} $which: face down',
        ),
      );
      folded = 0;
    }

    for (final entry in course) {
      if (entry is! LogTrick) {
        unfold();
        rows.add(entry);
      } else if (!onlyLastTrick || shows(entry)) {
        unfold();
        rows.add((++number, entry));
      } else if (entry.remarks.isEmpty) {
        number++;
        folded++;
      } else {
        unfold();
        add(
          tr(
            '${++number}. Stich (${nameOf(entry.winner!)}): verdeckt',
            'Trick ${++number} (${nameOf(entry.winner!)}): face down',
          ),
        );
        entry.remarks.forEach(add);
      }
    }
    unfold();
    return rows;
  }

  /// Der letzte fertige Stich.
  LogTrick? get _last =>
      course.whereType<LogTrick>().where((t) => t.winner != null).lastOrNull;

  /// Eine Zeile zwischen den Stichen.
  void say(int player, String you, String other, [List<TableCard>? cards]) =>
      course.add((does(player, you, other), cards ?? const []));

  /// Eine Bemerkung zum laufenden Stich oder, wenn keiner läuft, dazwischen.
  void remark(String text) {
    if (_open case final trick?) {
      trick.remarks.add(text);
    } else {
      course.add((text, const <TableCard>[]));
    }
  }

  /// Wer schon fertig ist, nach dem Platz geordnet.
  final Map<int, int> _finished = {};

  void finish(int player, int place) {
    remark(
      tr(
        '${does(player, 'bist', 'ist')} fertig: Platz ${place + 1}',
        '${does(player, 'are', 'is')} finished: place ${place + 1}',
      ),
    );
    _finished[place] = player;
    final places = _finished.keys.toList()..sort();
    summary = tr(
      'Fertig: ${[for (final p in places) nameOf(_finished[p]!)] //
      .join(', ')}',
      'Finished: '
          '${[for (final p in places) nameOf(_finished[p]!)].join(', ')}',
    );
  }

  /// „Du sagst“ oder „Resi sagt“.
  String does(int player, String you, String other) =>
      '${nameOf(player)} ${player == human ? you : other}';

  /// Deckt alle Stiche auf, für die [seen] gilt, und von den anderen den ersten.
  void reveal(bool Function(int winner) seen) {
    var first = true;
    for (final trick in course.whereType<LogTrick>()) {
      final winner = trick.winner;
      if (winner == null || seen(winner)) continue;
      trick.visible = first;
      first = false;
    }
  }
}

/// Schreibt beim Abspielen für jede Runde ein [RoundLog] mit. So verrät es
/// nichts im Voraus.
mixin KeepsRoundLogs<C extends TableCard> on CardTableController<C> {
  final Map<int, RoundLog> _logs = {};

  /// Überschrift über dem, was vor dem ersten Stich geschah.
  @protected
  String get openingTitle;

  /// Das Protokoll der laufenden Runde.
  @protected
  RoundLog get course => _logs.putIfAbsent(
    roundNumber,
    () => RoundLog(
      roundNumber,
      nameOf,
      human: human,
      openingTitle: openingTitle,
      onlyLastTrick: true,
    ),
  );

  /// Alle bisher miterlebten Runden, die laufende zuletzt.
  List<RoundLog> get roundLogs {
    final current = course;
    for (final log in _logs.values) {
      log.isOver = log != current || isRoundOver;
    }
    return [..._logs.values];
  }
}
