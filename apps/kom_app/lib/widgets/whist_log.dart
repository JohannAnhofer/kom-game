import 'package:material_ui/material_ui.dart';
import 'package:whist_core/whist_core.dart' as core;

import '../duel_controller.dart';
import '../knockout_controller.dart';
import '../round_log.dart';
import '../solo_controller.dart';
import '../whist_controller.dart';
import 'playing_card.dart';
import 'round_log_sheet.dart';
import 'solo_table.dart' show soloName;

/// Zeigt das Protokoll einer Partie Whist zu viert.
void showWhistLog(BuildContext context, WhistController game) =>
    showTableLog(context, game, 'Whist', _whistLog);

/// Zeigt das Protokoll einer Partie Whist zu zweit.
void showDuelLog(BuildContext context, DuelController game) =>
    showTableLog(context, game, 'Whist zu zweit', _duelLog);

/// Zeigt das Protokoll einer Partie Knock-out-Whist.
void showKnockoutLog(BuildContext context, KnockoutController game) =>
    showTableLog(context, game, 'Knock-out-Whist', _knockoutLog);

/// Zeigt das Protokoll einer Partie Solo-Whist.
void showSoloLog(BuildContext context, SoloController game) =>
    showTableLog(context, game, 'Solo-Whist', _soloLog);

RoundLog _whistLog(core.WhistSnapshot table, String Function(int) nameOf) {
  final log = RoundLog(
    table.roundNumber,
    nameOf,
    openingTitle: 'Trumpf',
    onlyLastTrick: true,
  );
  final tricks = [0, 0];
  for (final event in table.events) {
    switch (event) {
      case core.WhistPlayed(:final player, :final card):
        log.play(player, [card]);
      case core.WhistTrickWon(:final player):
        log.win(player);
        tricks[player % 2]++;
    }
  }
  return log
    ..isOver = table.phase != core.WhistPhase.playing
    ..summary =
        'Trumpf ${suitName(table.trumpCard.suit)}. '
        'Stiche: ihr ${tricks[0]}, Gegner ${tricks[1]}'
    ..opening.add((
      'Letzte Karte beim Geben (${nameOf(table.dealer)})',
      [table.trumpCard],
    ));
}

RoundLog _duelLog(core.DuelSnapshot table, String Function(int) nameOf) {
  final log = RoundLog(
    table.roundNumber,
    nameOf,
    openingTitle: 'Trumpf',
    onlyLastTrick: true,
  );
  final board = core.DuelBoard(table.trumpCard);
  LogTrick? last;
  for (final event in table.events) {
    final p = event.player;
    switch (event) {
      case core.DuelPlayed(:final card):
        log.play(p, [card]);
      case core.DuelTrickWon():
        last = log.openTrick;
        log.win(p);
      case core.DuelDrew(:final hidden):
        last!.details.addAll([
          '${log.does(p, 'nimmst', 'nimmt')} ${cardName(board.open!)}',
          '${log.does(1 - p, 'ziehst', 'zieht')} '
              '${hidden == null ? 'verdeckt' : cardName(hidden)}',
        ]);
    }
    final counted = board.counts;
    board.apply(event);
    if (board.counts && !counted) {
      log.remark('Stapel leer: Ab hier zählen die Stiche');
    }
  }
  final [own, other] = board.tricks;
  return log
    ..isOver = table.phase != core.WhistPhase.playing
    ..summary = [
      'Trumpf ${suitName(board.trump)}',
      if (board.counts) 'Stiche: du $own, ${nameOf(1)} $other',
    ].join('. ')
    ..opening.add(('Erste offene Karte', [table.trumpCard]));
}

RoundLog _knockoutLog(
  core.KnockoutSnapshot table,
  String Function(int) nameOf,
) {
  final log = RoundLog(
    table.roundNumber,
    nameOf,
    openingTitle: 'Trumpf',
    onlyLastTrick: true,
  )..isOver = table.phase != core.WhistPhase.playing;
  final start = table.start;
  if (start.turnUp case final card?) log.opening.add(('Aufgedeckt', [card]));
  if (start.tied.isNotEmpty) {
    log.opening.add((
      'Gleich viele Stiche: ${start.tied.map(nameOf).join(', ')}. '
          'Das Los entscheidet',
      const [],
    ));
  }
  var trump = start.turnUp?.suit;
  for (final event in table.events) {
    final p = event.player;
    switch (event) {
      case core.KnockoutTrumpNamed(:final suit):
        trump = suit;
        log.opening.add((
          '${log.does(p, 'bestimmst', 'bestimmt')} Trumpf ${suitName(suit)}',
          const [],
        ));
      case core.KnockoutPlayed(:final card):
        log.play(p, [card]);
      case core.KnockoutHeld():
        log.sitOut(p, 'Gnadenkarte aufgehoben');
      case core.KnockoutTrickWon():
        log.win(p);
    }
  }
  final out = [
    for (final (p, standing) in table.standing.indexed)
      if (start.isIn(p) && !standing.isIn) nameOf(p),
  ];
  return log
    ..summary = [
      if (trump != null) 'Trumpf ${suitName(trump)}',
      if (log.isOver && out.isNotEmpty) 'Ausgeschieden: ${out.join(', ')}',
    ].join('. ');
}

RoundLog _soloLog(core.SoloSnapshot table, String Function(int) nameOf) {
  final over = table.phase != core.WhistPhase.playing;
  final board = core.SoloBoard.after(
    dealer: table.dealer,
    turnUp: table.turnUp,
    events: table.events,
  );
  // Runden, in denen alle passen, zählen nicht mit.
  final counted = table.completedRounds + (over && !board.isThrownIn ? 0 : 1);
  final log = RoundLog(
    table.deals,
    nameOf,
    title: 'Runde $counted',
    onlyLastTrick: true,
  )..opening.add(('Aufgedeckt', [table.turnUp]));
  for (final event in table.events) {
    final p = event.player;
    switch (event) {
      case core.SoloCalled(:final call):
        log.opening.add(('${nameOf(p)}: ${soloName(call)}', const []));
      case core.SoloTrumpNamed(:final suit):
        log.opening.add((
          '${log.does(p, 'bestimmst', 'bestimmt')} Trumpf ${suitName(suit)}',
          const [],
        ));
      case core.SoloPlayed(:final card):
        log.play(p, [card]);
      case core.SoloTrickWon():
        log.win(p);
    }
  }
  return log
    ..isOver = over
    ..summary = [
      if (board.isThrownIn)
        'Kein Spiel, es wird neu gegeben'
      else if (board.step != core.SoloStep.call) ...[
        '${soloName(board.contract!)}: '
            '${[board.bidder!, ?board.partner].map(nameOf).join(' und ')}',
        if (board.trump case final trump? when trump != core.Suit.none)
          'Trumpf ${suitName(trump)}',
        if (board.made case final made?) made ? 'Gewonnen' : 'Verloren',
      ],
    ].join('. ');
}
