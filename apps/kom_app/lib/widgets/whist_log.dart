import 'package:card_core/card_core.dart' show tr;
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
void showDuelLog(BuildContext context, DuelController game) => showTableLog(
  context,
  game,
  tr('Whist zu zweit', 'Whist for two'),
  _duelLog,
);

/// Zeigt das Protokoll einer Partie Knock-out-Whist.
void showKnockoutLog(BuildContext context, KnockoutController game) =>
    showTableLog(
      context,
      game,
      tr('Knock-out-Whist', 'Knockout whist'),
      _knockoutLog,
    );

/// Zeigt das Protokoll einer Partie Solo-Whist.
void showSoloLog(BuildContext context, SoloController game) =>
    showTableLog(context, game, tr('Solo-Whist', 'Solo whist'), _soloLog);

RoundLog _whistLog(core.WhistSnapshot table, String Function(int) nameOf) {
  final log = RoundLog(
    table.roundNumber,
    nameOf,
    openingTitle: tr('Trumpf', 'Trumps'),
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
    ..isOver = table.phase != core.MatchPhase.playing
    ..summary = tr(
      'Trumpf ${suitName(table.trumpCard.suit)}. '
          'Stiche: ihr ${tricks[0]}, Gegner ${tricks[1]}',
      'Trumps ${suitName(table.trumpCard.suit)}. Tricks: you '
          '${tricks[0]}, opponents ${tricks[1]}',
    )
    ..opening.add((
      tr(
        'Letzte Karte beim Geben (${nameOf(table.dealer)})',
        'Last card dealt (${nameOf(table.dealer)})',
      ),
      [table.trumpCard],
    ));
}

RoundLog _duelLog(core.DuelSnapshot table, String Function(int) nameOf) {
  final log = RoundLog(
    table.roundNumber,
    nameOf,
    openingTitle: tr('Trumpf', 'Trumps'),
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
          '${log.does(p, tr('nimmst', 'take'), tr('nimmt', 'takes'))} ${cardName(board.open!)}',
          '${log.does(1 - p, tr('ziehst', 'draw'), tr('zieht', 'draws'))} '
              '${hidden == null ? tr('verdeckt', 'face down') : cardName(hidden)}',
        ]);
    }
    final counted = board.counts;
    board.apply(event);
    if (board.counts && !counted) {
      log.remark(
        tr(
          'Stapel leer: Ab hier zählen die Stiche',
          'Stock empty: from here on the tricks count',
        ),
      );
    }
  }
  final [own, other] = board.tricks;
  return log
    ..isOver = table.phase != core.MatchPhase.playing
    ..summary = [
      tr('Trumpf ${suitName(board.trump)}', 'Trumps ${suitName(board.trump)}'),
      if (board.counts)
        tr(
          'Stiche: du $own, ${nameOf(1)} $other',
          'Tricks: you $own, ${nameOf(1)} $other',
        ),
    ].join('. ')
    ..opening.add((
      tr('Erste offene Karte', 'First face-up card'),
      [table.trumpCard],
    ));
}

RoundLog _knockoutLog(
  core.KnockoutSnapshot table,
  String Function(int) nameOf,
) {
  final log = RoundLog(
    table.roundNumber,
    nameOf,
    openingTitle: tr('Trumpf', 'Trumps'),
    onlyLastTrick: true,
  )..isOver = table.phase != core.MatchPhase.playing;
  final start = table.start;
  if (start.turnUp case final card?) {
    log.opening.add((tr('Aufgedeckt', 'Turned up'), [card]));
  }
  if (start.tied.isNotEmpty) {
    log.opening.add((
      tr(
        'Gleich viele Stiche: ${start.tied.map(nameOf).join(', ')}. '
            'Das Los entscheidet',
        'Equal number of tricks: ${start.tied.map(nameOf).join(', ')}. The '
            'draw decides',
      ),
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
          tr(
            '${log.does(p, 'bestimmst', 'bestimmt')} Trumpf ${suitName(suit)}',
            '${log.does(p, 'choose', 'chooses')} trumps ${suitName(suit)}',
          ),
          const [],
        ));
      case core.KnockoutPlayed(:final card):
        log.play(p, [card]);
      case core.KnockoutHeld():
        log.sitOut(p, tr('Gnadenkarte aufgehoben', "Dog's life card saved"));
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
      if (trump != null)
        tr('Trumpf ${suitName(trump)}', 'Trumps ${suitName(trump)}'),
      if (log.isOver && out.isNotEmpty)
        tr('Ausgeschieden: ${out.join(', ')}', 'Out: ${out.join(', ')}'),
    ].join('. ');
}

RoundLog _soloLog(core.SoloSnapshot table, String Function(int) nameOf) {
  final over = table.phase != core.MatchPhase.playing;
  final board = core.SoloBoard.after(
    dealer: table.dealer,
    turnUp: table.turnUp,
    events: table.events,
  );
  // Runden, in denen alle passen, zählen nicht mit.
  final counted = table.completedRounds + (over && !board.isThrownIn ? 0 : 1);
  final log = RoundLog(
    table.roundNumber,
    nameOf,
    title: tr('Runde $counted', 'Round $counted'),
    onlyLastTrick: true,
  )..opening.add((tr('Aufgedeckt', 'Turned up'), [table.turnUp]));
  for (final event in table.events) {
    final p = event.player;
    switch (event) {
      case core.SoloCalled(:final call):
        log.opening.add(('${nameOf(p)}: ${soloName(call)}', const []));
      case core.SoloTrumpNamed(:final suit):
        log.opening.add((
          tr(
            '${log.does(p, 'bestimmst', 'bestimmt')} Trumpf ${suitName(suit)}',
            '${log.does(p, 'choose', 'chooses')} trumps ${suitName(suit)}',
          ),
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
        tr(
          'Kein Spiel, es wird neu gegeben',
          'No game, the cards are dealt again',
        )
      else if (board.step != core.SoloStep.call) ...[
        '${soloName(board.contract!)}: '
            '${[board.bidder!, ?board.partner].map(nameOf).join(tr(' und ', ' and '))}',
        if (board.trump case final trump? when trump != core.Suit.none)
          tr('Trumpf ${suitName(trump)}', 'Trumps ${suitName(trump)}'),
        if (board.made case final made?)
          made ? tr('Gewonnen', 'Won') : tr('Verloren', 'Lost'),
      ],
    ].join('. ');
}
