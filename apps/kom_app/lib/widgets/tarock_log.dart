import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart' show BuildContext;
import 'package:tarock_core/tarock_core.dart' as core;

import '../round_log.dart';
import '../tarock_controller.dart';
import 'playing_card.dart' show cardName;
import 'round_log_sheet.dart';

/// Zeigt das Protokoll einer Partie Königrufen.
void showTarockLog(BuildContext context, TarockController game) =>
    showTableLog(context, game, tr('Königrufen', 'Königrufen'), _tarockLog);

RoundLog _tarockLog(core.TarockSnapshot table, String Function(int) nameOf) {
  final log = RoundLog(table.roundNumber, nameOf, onlyLastTrick: true);
  final board = core.TarockBoard(dealer: table.dealer);
  for (final event in table.events) {
    final p = event.player;
    board.apply(event);
    switch (event) {
      case core.TarockBid(:final contract):
        log.opening.add((
          '${nameOf(p)}: ${contract?.label ?? tr('weiter', 'pass')}',
          const [],
        ));
      case core.TarockCalled():
        log.opening.add((
          log.does(p, tr('rufst', 'call'), tr('ruft', 'calls')),
          [board.calledKing!],
        ));
      case core.TarockTalonShown(:final cards):
        log.opening.add(('Talon', cards));
      case core.TarockTaken(:final half):
        log.opening.add((
          log.does(p, tr('nimmst', 'take'), tr('nimmt', 'takes')) +
              (half == null ? tr(' den Talon', ' the talon') : ''),
          half == null ? const [] : board.halfOf(half),
        ));
      case core.TarockGaveUp():
        log.opening.add((
          log.does(p, tr('gibst auf', 'give up'), tr('gibt auf', 'gives up')),
          const [],
        ));
      case core.TarockDiscarded(:final cards):
        // Von den anderen sieht man bis zum Ende nur verlegte Tarock.
        final hidden = cards.length < board.contract!.exchange;
        log.opening.add((
          log.does(p, tr('verlegst', 'discard'), tr('verlegt', 'discards')) +
              (hidden
                  ? tr(
                      cards.isEmpty ? ' verdeckt' : ' offen und verdeckt',
                      cards.isEmpty ? ' face down' : ' face up and face down',
                    )
                  : ''),
          cards,
        ));
      case core.TarockAnnounced(:final says):
        if (says.isEmpty) continue;
        log.opening.add((
          '${nameOf(p)}: ${says.map(tarockSayName).join(', ')}',
          const [],
        ));
      case core.TarockPlayed(:final card):
        log.play(p, [card]);
        if (card != board.calledKing) continue;
        log.remark(
          p == board.declarer
              ? log.does(
                  p,
                  tr('spielst allein', 'play alone'),
                  tr('spielt allein', 'plays alone'),
                )
              : log.does(
                  p,
                  tr('bist der Partner', 'are the partner'),
                  tr('ist der Partner', 'is the partner'),
                ),
        );
      case core.TarockOpened():
        log.remark(tr('Alle legen auf', 'All hands are laid open'));
      case core.TarockTrickWon():
        log.win(p);
      case core.TarockCounted(:final result):
        final shown = board.talon.isNotEmpty;
        if (!shown && result.talon.isNotEmpty) {
          log.closing.add((
            tr('Verdeckter Talon', 'Hidden talon'),
            result.talon,
          ));
        }
    }
  }
  final result = board.result;
  final contract = board.contract;
  return log
    ..isOver = table.phase != core.MatchPhase.playing
    ..summary = contract == null || board.step == core.TarockStep.bid
        ? ''
        : [
            contract.hasDeclarer
                ? '${contract.label}: '
                      '${[board.declarer!, ?board.partner].map(nameOf).join(tr(' und ', ' and '))}'
                : contract.label,
            if (board.calledKing case final king?)
              tr('Gerufen: ${cardName(king)}', 'Called: ${cardName(king)}'),
            if (result != null && contract.hasDeclarer)
              result.won ? tr('Gewonnen', 'Won') : tr('Verloren', 'Lost'),
          ].join('. ');
}
