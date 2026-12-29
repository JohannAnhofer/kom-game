import 'package:material_ui/material_ui.dart';
import 'package:whist_core/whist_core.dart' as core;

import '../card_table_controller.dart';
import '../duel_controller.dart';
import 'playing_card.dart';
import 'seat_view.dart';
import 'table_corner.dart';
import 'table_scaffold.dart';
import 'table_view.dart';
import 'whist_log.dart';
import 'whist_table.dart' show WhistScores;

/// Die Spielfläche einer Partie Whist zu zweit.
class DuelTable extends StatelessWidget {
  const DuelTable({
    super.key,
    required this.game,
    required this.matchOverActions,
    this.nextRoundHint,
    this.banner,
  });

  final DuelController game;

  /// Tasten unter dem Endstand.
  final List<Widget> matchOverActions;

  /// Steht statt der Taste „Nächste Runde“, wenn jemand anderes sie startet.
  final String? nextRoundHint;

  /// Hinweis über dem Tisch, z. B. wenn die Verbindung weg ist.
  final Widget? banner;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: game,
    builder: (context, _) => TableScaffold(
      game: game,
      title: 'Runde ${game.roundNumber}, bis ${game.rules.target} Punkte',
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
            label: 'Trumpf: ${suitName(game.board.trump)}',
            excludeSemantics: true,
            child: TableCorner(
              label: 'Trumpf',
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
      onLog: () => showDuelLog(context, game),
    ),
  );

  List<Widget> _actions(BuildContext context) => switch (game.stage) {
    TableStage.roundOver || TableStage.matchOver => [
      LogButton(onPressed: () => showDuelLog(context, game)),
    ],
    _ => [
      FilledButton(
        onPressed: game.selected.isEmpty
            ? null
            : () {
                thumpHaptic(context);
                game.playSelected();
              },
        child: const Text('Legen'),
      ),
    ],
  };

  String get _prompt {
    if (game.stage == TableStage.yourTurn) {
      if (game.selected.isNotEmpty) return 'Noch einmal tippen zum Legen';
      final led = game.led;
      if (led == null) {
        return switch (game.board.open) {
          null => 'Du spielst an',
          final open => 'Du spielst an, es geht um ${cardName(open)}',
        };
      }
      final follows = game.hand.any((c) => c.suit == led);
      return follows
          ? 'Bediene ${suitName(led)}'
          : 'Kein ${suitName(led)}: trumpfen oder abwerfen';
    }
    if (game.message case final message?) return message;
    final p = game.active;
    return p == null || p == game.human ? '' : '${game.nameOf(p)} ist dran';
  }

  SeatLook _seat(int player) {
    final name = game.nameOf(player);
    final note = game.noteOf(player);
    final active = game.active == player;
    final role = game.dealer == player ? 'gibt' : 'Vorhand';
    return SeatLook(
      name: name,
      line: note ?? role,
      spoken: [name, role, ?note, if (active) 'ist dran'].join(', '),
      active: active,
    );
  }
}

Widget _scores(DuelController game, {required bool withRound}) => WhistScores(
  names: [for (var p = 0; p < core.duelPlayers; p++) game.nameOf(p)],
  own: game.human,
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
    label:
        'Stapel mit ${board.stock} Karten, offen liegt '
        '${cardName(board.open!)}',
    excludeSemantics: true,
    child: TableCorner(
      label: 'Stapel: ${board.stock}',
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
      label: 'Stiche: ${game.nameOf(0)} $own, ${game.nameOf(1)} $other',
      excludeSemantics: true,
      child: TableCorner(
        label: 'Stiche',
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
          (true, true) => 'Du gewinnst die Partie',
          (true, false) => '$other gewinnt die Partie',
          (false, true) => 'Die Runde geht an dich',
          (false, false) => 'Die Runde geht an $other',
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
