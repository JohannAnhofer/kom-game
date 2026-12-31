import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';
import 'package:whist_core/whist_core.dart' as core;

import '../card_table_controller.dart';
import '../duel_controller.dart';
import 'game_table.dart';
import 'playing_card.dart';
import 'seat_view.dart';
import 'table_corner.dart';
import 'table_scaffold.dart';
import 'table_view.dart';
import 'whist_log.dart';
import 'whist_table.dart' show WhistScores;

/// Die Spielfläche einer Partie Whist zu zweit.
class DuelTable extends GameTable<DuelController> {
  const DuelTable({
    super.key,
    required super.game,
    required super.matchOverActions,
    super.nextRoundHint,
    super.banner,
  });

  @override
  Widget buildTable(BuildContext context) => TableScaffold(
    game: game,
    title: tr(
      'Runde ${game.roundNumber}, bis ${game.rules.target} Punkte',
      'Round ${game.roundNumber}, up to ${game.rules.target} points',
    ),
    banner: banner,
    table: TableView(
      // Neue Partie, neuer Tisch.
      key: ObjectKey(game),
      game: game,
      seatLook: _seat,
      apart: true,
      highlighted: game.winning?.id,
      corners: [
        game.board.counts
            ? _TricksCorner(game: game)
            : _StockCorner(board: game.board),
        Semantics(
          label: tr(
            'Trumpf: ${suitName(game.board.trump)}',
            'Trumps: ${suitName(game.board.trump)}',
          ),
          excludeSemantics: true,
          child: TableCorner(
            label: tr('Trumpf', 'Trumps'),
            child: SuitIcon(game.board.trump),
          ),
        ),
      ],
    ),
    panel: switch (game.stage) {
      TableStage.roundOver || TableStage.matchOver => TablePanel(
        child: _ResultPanel(
          game: game,
          matchOverActions: matchOverActions,
          nextRoundHint: nextRoundHint,
        ),
      ),
      _ => null,
    },
    scores: _scores(game, withRound: false),
    prompt: _prompt,
    actions: _actions(context),
    onLog: () => _showLog(context),
  );

  void _showLog(BuildContext context) => showDuelLog(context, game);

  List<Widget> _actions(BuildContext context) => game.isRoundOver
      ? [LogButton(onPressed: () => _showLog(context))]
      : [playButton(context, game.selected.isEmpty ? null : game.playSelected)];

  String get _prompt {
    if (game.stage != TableStage.yourTurn) return waitingPrompt;
    if (game.selected.isNotEmpty) return tapAgainPrompt;
    return switch ((game.led, game.board.open)) {
      (null, final open?) => tr(
        'Du spielst an, es geht um ${cardName(open)}',
        'You lead, ${cardName(open)} is at stake',
      ),
      (final led, _) => followPrompt(led?.suit),
    };
  }

  SeatLook _seat(int player) {
    final name = game.nameOf(player);
    final note = game.noteOf(player);
    final active = game.active == player;
    final role = game.dealer == player
        ? tr('gibt', 'dealer')
        : tr('Vorhand', 'leads');
    return SeatLook(
      name: name,
      line: note ?? role,
      spoken: [
        name,
        role,
        ?note,
        if (active) tr('ist dran', 'to play'),
      ].join(', '),
      active: active,
    );
  }
}

Widget _scores(DuelController game, {required bool withRound}) => WhistScores(
  game: game,
  sides: const [
    [0],
    [1],
  ],
  tricks: withRound ? game.board.tricks : null,
  scores: game.scores,
);

/// Der Stapel mit der offenen Karte, um die gerade gespielt wird.
class _StockCorner extends StatelessWidget {
  const _StockCorner({required this.board});
  final core.DuelBoard board;

  static const _cardWidth = 42.0;

  @override
  Widget build(BuildContext context) => Semantics(
    label: tr(
      'Stapel mit ${board.stock} Karten, offen liegt '
          '${cardName(board.open!)}',
      'Stock with ${board.stock} cards, face up is '
          '${cardName(board.open!)}',
    ),
    excludeSemantics: true,
    child: TableCorner(
      label: tr('Stapel: ${board.stock}', 'Stock: ${board.stock}'),
      child: SizedBox(
        width: _cardWidth + 8,
        height: _cardWidth * cardAspect,
        child: Stack(
          children: [
            const Positioned(right: 0, child: CardBack(width: _cardWidth)),
            PlayingCard(card: board.open!, width: _cardWidth),
          ],
        ),
      ),
    ),
  );
}

class _TricksCorner extends StatelessWidget {
  const _TricksCorner({required this.game});
  final DuelController game;

  @override
  Widget build(BuildContext context) {
    final [own, other] = game.board.tricks;
    return Semantics(
      label: tr(
        'Stiche: ${game.nameOf(0)} $own, ${game.nameOf(1)} $other',
        'Tricks: ${game.nameOf(0)} $own, ${game.nameOf(1)} $other',
      ),
      excludeSemantics: true,
      child: TableCorner(
        label: tr('Stiche', 'Tricks'),
        child: Text(
          '$own : $other',
          textScaler: TextScaler.noScaling,
          style: TableCorner.numbers,
        ),
      ),
    );
  }
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({
    required this.game,
    required this.matchOverActions,
    required this.nextRoundHint,
  });

  final DuelController game;
  final List<Widget> matchOverActions;
  final String? nextRoundHint;

  @override
  Widget build(BuildContext context) {
    final over = game.stage == TableStage.matchOver;
    final winner = game.board.tricks[0] > game.board.tricks[1] ? 0 : 1;
    final won = winner == game.human;
    final other = game.nameOf(winner);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(switch ((over, won)) {
          (true, true) => tr('Du gewinnst die Partie', 'You win the game'),
          (true, false) => tr(
            '$other gewinnt die Partie',
            '$other wins the game',
          ),
          (false, true) => tr(
            'Die Runde geht an dich',
            'The round goes to you',
          ),
          (false, false) => tr(
            'Die Runde geht an $other',
            'The round goes to $other',
          ),
        }),
        const SizedBox(height: 10),
        _scores(game, withRound: true),
        const SizedBox(height: 16),
        ResultActions(
          matchOver: over,
          matchOverActions: matchOverActions,
          nextRoundHint: nextRoundHint,
          onNextRound: game.nextRound,
        ),
      ],
    );
  }
}
