import 'package:material_ui/material_ui.dart';
import 'package:schnapsen_core/schnapsen_core.dart' as core;

import '../contract_controller.dart';
import '../round_log.dart';
import '../schnapsen_controller.dart';
import 'playing_card.dart';
import 'round_log_sheet.dart';

/// Zuschauer bekommen kein Protokoll, gemeint ist immer der eigene Platz.
const _human = 0;

/// Zeigt das Protokoll einer Partie zu zweit.
void showSchnapsenLog(BuildContext context, SchnapsenController game) =>
    showTableLog(context, game, 'Schnapsen zu zweit', _duelLog);

/// Zeigt das Protokoll einer Partie mit Ansagen.
void showContractLog(BuildContext context, ContractController game) =>
    showTableLog(
      context,
      game,
      'Schnapsen zu ${game.playerCount == 3 ? 'dritt' : 'viert'}',
      _contractLog,
    );

void _play(RoundLog log, int player, core.Card card, int meld) {
  log.play(player, [card]);
  if (meld == 0) return;
  log.remark(log.does(player, 'sagst $meld an', 'sagt $meld an'));
}

const _later = 'Wird nach der Runde aufgedeckt.';

RoundLog _duelLog(core.SchnapsenSnapshot table, String Function(int) nameOf) {
  final log = RoundLog(table.roundNumber, nameOf);
  final board = core.SchnapsenBoard(table.turnUp);
  final drawn = [<core.Card>[], <core.Card>[]];
  for (final event in table.events) {
    final p = event.player;
    switch (event) {
      case core.SchnapsenPlayed(:final card, :final meld):
        _play(log, p, card, meld);
      case core.SchnapsenTrickWon():
        log.win(p);
      case core.SchnapsenDrew(:final card):
        drawn[p].addAll([?card]);
      case core.SchnapsenSwapped():
        log.say(p, 'tauschst den Buben gegen', 'tauscht den Buben gegen', [
          board.trumpCard,
        ]);
      case core.SchnapsenClosed():
        log.say(p, 'drehst zu', 'dreht zu');
      case core.SchnapsenClaimed():
        log.say(p, 'meldest 66', 'meldet 66');
    }
    board.apply(event);
  }
  final over = table.phase != core.SchnapsenPhase.playing;
  log
    ..isOver = over
    ..summary = [
      'Trumpf ${suitName(board.trump)}',
      if (over)
        if (board.result case final result?)
          'Punkte: ${nameOf(result.winner)} +${result.points}',
    ].join('. ')
    ..reveal((winner) => over || winner == _human)
    ..closing.addAll([
      ('Offene Trumpfkarte', [table.turnUp]),
      for (final (p, cards) in drawn.indexed)
        if (cards.isNotEmpty && (over || p == _human))
          (log.does(p, 'hast gezogen', 'hat gezogen'), cards),
      if (table.talon case final rest?)
        rest.isEmpty
            ? ('Der Talon ist aufgebraucht.', const [])
            : ('Liegen geblieben', rest)
      else
        ('Der Rest wird nach der Runde aufgedeckt.', const []),
    ]);
  return log;
}

RoundLog _contractLog(
  core.ContractSnapshot table,
  String Function(int) nameOf,
) {
  final log = RoundLog(table.roundNumber, nameOf);
  final board = core.ContractBoard(table.format, caller: table.caller);
  final over = table.phase != core.SchnapsenPhase.playing;
  List<core.Card>? taken;
  LogLine? discarded;
  void bid(int player, String you, String other) =>
      log.opening.add((log.does(player, you, other), const []));
  for (final event in table.events) {
    final p = event.player;
    final raises = board.step == core.ContractStep.discard;
    board.apply(event);
    switch (event) {
      case core.ContractTrumpNamed(:final suit, :final turned):
        final name = suitName(suit);
        turned == null
            ? bid(p, 'rufst $name', 'ruft $name')
            : bid(p, 'schlägst auf: $name', 'schlägt auf: $name');
      case core.ContractBid(call: final call?) when raises:
        bid(p, 'erhöhst auf ${call.label}', 'erhöht auf ${call.label}');
      case core.ContractBid(:final call):
        log.opening.add(('${nameOf(p)}: ${call?.label ?? 'weiter'}', const []));
      case core.ContractTalonTaken(:final cards):
        taken = cards;
        bid(p, 'nimmst den Talon', 'nimmt den Talon');
      case core.ContractDiscarded(:final cards):
        if (cards != null) {
          discarded = (log.does(p, 'hast abgelegt', 'hat abgelegt'), cards);
        }
        bid(p, 'legst zwei Karten ab', 'legt zwei Karten ab');
      case core.ContractDoubled(:final said):
        if (!said) break;
        board.factor == 2
            ? bid(p, 'spritzt: doppelt', 'spritzt: doppelt')
            : bid(p, 'spritzt zurück: vierfach', 'spritzt zurück: vierfach');
      case core.ContractPlayed(:final card, :final meld):
        _play(log, p, card, meld);
      case core.ContractTrickWon():
        log.win(p);
      case core.ContractClaimed():
        log.say(p, 'meldest 66', 'meldet 66');
      case core.ContractLaidDown(:final hands):
        log.say(p, 'legst auf', 'legt auf');
        for (final (q, cards) in hands.indexed) {
          if (cards.isEmpty) continue;
          log.say(q, 'hattest noch', 'hatte noch', core.schnapsenSorted(cards));
        }
    }
  }
  final decided = switch (board.step) {
    core.ContractStep.nameTrump || core.ContractStep.bid => false,
    _ => true,
  };
  final result = over ? board.result : null;
  final winners = [
    if (result != null)
      for (var p = 0; p < table.seats.length; p++)
        if (board.withDeclarer(p) == result.declarerWon) nameOf(p),
  ];
  log
    ..isOver = over
    ..summary = [
      if (decided) '${board.call.label}: ${nameOf(board.declarer)}',
      if (result != null) 'Punkte: ${winners.join(' und ')} +${result.points}',
    ].join('. ')
    ..reveal(
      (winner) =>
          over ||
          board.contract.open ||
          board.sideOf(winner) == (board.withDeclarer(_human) ? 0 : 1),
    );
  if (table.format.talonSize > 0) {
    log.closing.addAll([
      if (table.talon ?? taken case final cards?)
        (
          over && board.call.fromHand
              ? 'Lag im Talon, nicht genommen'
              : 'Lag im Talon',
          cards,
        )
      else
        (_later, const []),
      ?discarded,
    ]);
  }
  return log;
}
