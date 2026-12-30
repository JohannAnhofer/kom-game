import 'package:card_core/card_core.dart' show tr;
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
    showTableLog(
      context,
      game,
      tr('Schnapsen zu zweit', 'Schnapsen for two'),
      _duelLog,
    );

/// Zeigt das Protokoll einer Partie mit Ansagen.
void showContractLog(BuildContext context, ContractController game) =>
    showTableLog(
      context,
      game,
      tr(
        'Schnapsen zu ${game.playerCount == 3 ? 'dritt' : 'viert'}',
        'Schnapsen for ${game.playerCount == 3 ? 'three' : 'four'}',
      ),
      _contractLog,
    );

void _play(RoundLog log, int player, core.Card card, int meld) {
  log.play(player, [card]);
  if (meld == 0) return;
  log.remark(
    log.does(
      player,
      tr('sagst $meld an', 'declare $meld'),
      tr('sagt $meld an', 'declares $meld'),
    ),
  );
}

String get _later =>
    tr('Wird nach der Runde aufgedeckt.', 'Revealed after the round.');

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
        log.say(
          p,
          tr('tauschst den Buben gegen', 'swap the jack for'),
          tr('tauscht den Buben gegen', 'swaps the jack for'),
          [board.trumpCard],
        );
      case core.SchnapsenClosed():
        log.say(
          p,
          tr('drehst zu', 'close the talon'),
          tr('dreht zu', 'closes the talon'),
        );
      case core.SchnapsenClaimed():
        log.say(p, tr('meldest 66', 'claim 66'), tr('meldet 66', 'claims 66'));
    }
    board.apply(event);
  }
  final over = table.phase != core.SchnapsenPhase.playing;
  log
    ..isOver = over
    ..summary = [
      tr('Trumpf ${suitName(board.trump)}', 'Trumps ${suitName(board.trump)}'),
      if (over)
        if (board.result case final result?)
          tr(
            'Punkte: ${nameOf(result.winner)} +${result.points}',
            'Points: ${nameOf(result.winner)} +${result.points}',
          ),
    ].join('. ')
    ..reveal((winner) => over || winner == _human)
    ..closing.addAll([
      (tr('Offene Trumpfkarte', 'Trump card face up'), [table.turnUp]),
      for (final (p, cards) in drawn.indexed)
        if (cards.isNotEmpty && (over || p == _human))
          (
            log.does(p, tr('hast gezogen', 'drew'), tr('hat gezogen', 'drew')),
            cards,
          ),
      if (table.talon case final rest?)
        rest.isEmpty
            ? (
                tr('Der Talon ist aufgebraucht.', 'The talon is used up.'),
                const [],
              )
            : (tr('Liegen geblieben', 'Left over'), rest)
      else
        (
          tr(
            'Der Rest wird nach der Runde aufgedeckt.',
            'The rest is revealed after the round.',
          ),
          const [],
        ),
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
            ? bid(
                p,
                tr('rufst $name', 'call $name'),
                tr('ruft $name', 'calls $name'),
              )
            : bid(
                p,
                tr('schlägst auf: $name', 'turn up: $name'),
                tr('schlägt auf: $name', 'turns up: $name'),
              );
      case core.ContractBid(call: final call?) when raises:
        bid(
          p,
          tr('erhöhst auf ${call.label}', 'raise to ${call.label}'),
          tr('erhöht auf ${call.label}', 'raises to ${call.label}'),
        );
      case core.ContractBid(:final call):
        log.opening.add((
          '${nameOf(p)}: ${call?.label ?? tr('weiter', 'pass')}',
          const [],
        ));
      case core.ContractTalonTaken(:final cards):
        taken = cards;
        bid(
          p,
          tr('nimmst den Talon', 'take the talon'),
          tr('nimmt den Talon', 'takes the talon'),
        );
      case core.ContractDiscarded(:final cards):
        if (cards != null) {
          discarded = (
            log.does(
              p,
              tr('hast abgelegt', 'discarded'),
              tr('hat abgelegt', 'discarded'),
            ),
            cards,
          );
        }
        bid(
          p,
          tr('legst zwei Karten ab', 'discard two cards'),
          tr('legt zwei Karten ab', 'discards two cards'),
        );
      case core.ContractDoubled(:final said):
        if (!said) break;
        board.factor == 2
            ? bid(
                p,
                tr('spritzt: doppelt', 'double: counts ×2'),
                tr('spritzt: doppelt', 'doubles: counts ×2'),
              )
            : bid(
                p,
                tr('spritzt zurück: vierfach', 'redouble: counts ×4'),
                tr('spritzt zurück: vierfach', 'redoubles: counts ×4'),
              );
      case core.ContractPlayed(:final card, :final meld):
        _play(log, p, card, meld);
      case core.ContractTrickWon():
        log.win(p);
      case core.ContractClaimed():
        log.say(p, tr('meldest 66', 'claim 66'), tr('meldet 66', 'claims 66'));
      case core.ContractLaidDown(:final hands):
        log.say(p, tr('legst auf', 'lay down'), tr('legt auf', 'lays down'));
        for (final (q, cards) in hands.indexed) {
          if (cards.isEmpty) continue;
          log.say(
            q,
            tr('hattest noch', 'still had'),
            tr('hatte noch', 'still had'),
            core.schnapsenSorted(cards),
          );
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
      if (result != null)
        tr(
          'Punkte: ${winners.join(' und ')} +${result.points}',
          'Points: ${winners.join(' and ')} +${result.points}',
        ),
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
              ? tr(
                  'Lag im Talon, nicht genommen',
                  'Was in the talon, not taken',
                )
              : tr('Lag im Talon', 'Was in the talon'),
          cards,
        )
      else
        (_later, const []),
      ?discarded,
    ]);
  }
  return log;
}
