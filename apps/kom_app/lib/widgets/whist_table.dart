import 'package:material_ui/material_ui.dart';
import 'package:whist_core/whist_core.dart' as core;

import '../card_table_controller.dart';
import '../theme.dart';
import '../whist_controller.dart';
import 'playing_card.dart';
import 'seat_view.dart';
import 'table_corner.dart';
import 'table_scaffold.dart';
import 'table_view.dart';

/// Die Spielfläche einer Partie Whist.
class WhistTable extends StatelessWidget {
  const WhistTable({
    super.key,
    required this.game,
    required this.matchOverActions,
    this.nextRoundHint,
    this.banner,
  });

  final WhistController game;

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
          _TrumpCorner(game: game),
          _TricksCorner(game: game),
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
      actions: [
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
    ),
  );

  String get _prompt {
    if (game.stage == TableStage.yourTurn) {
      if (game.selected.isNotEmpty) return 'Noch einmal tippen zum Legen';
      final led = game.led;
      if (led == null) return 'Du spielst an';
      final follows = game.hand.any((c) => c.suit == led);
      return follows
          ? 'Bediene ${suitName(led)}'
          : 'Kein ${suitName(led)}: trumpfen oder abwerfen';
    }
    final message = game.message;
    if (message != null) return message;
    final p = game.active;
    if (p == null || p == WhistController.human) return '';
    return '${game.nameOf(p)} ist dran';
  }

  SeatLook _seat(int player) {
    final name = game.nameOf(player);
    final partner = player == WhistController.partner;
    final role = partner ? 'Partner' : 'Gegner';
    final note = game.noteOf(player);
    final active = game.active == player;
    final deals = game.dealer == player;
    return SeatLook(
      name: name,
      line: note ?? (deals ? '$role, gibt' : role),
      spoken: [
        name,
        role,
        if (deals) 'gibt',
        ?note,
        if (active) 'ist dran',
      ].join(', '),
      active: active,
      sash: partner
          ? const [KomColors.brass, KomColors.paper, KomColors.brass]
          : const [],
    );
  }
}

/// Die offene Trumpfkarte, danach nur noch die Trumpffarbe.
class _TrumpCorner extends StatelessWidget {
  const _TrumpCorner({required this.game});
  final WhistController game;

  @override
  Widget build(BuildContext context) => Semantics(
    label: game.trumpTaken
        ? 'Trumpf: ${suitName(game.trump)}'
        : 'Trumpfkarte: ${cardName(game.trumpCard)}',
    excludeSemantics: true,
    child: TableCorner(
      label: 'Trumpf',
      child: game.trumpTaken
          ? SuitIcon(game.trump)
          : PlayingCard(card: game.trumpCard, width: 34),
    ),
  );
}

class _TricksCorner extends StatelessWidget {
  const _TricksCorner({required this.game});
  final WhistController game;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Stiche: ihr ${game.tricks[0]}, Gegner ${game.tricks[1]}',
    excludeSemantics: true,
    child: TableCorner(
      label: 'Stiche',
      child: Text(
        '${game.tricks[0]} : ${game.tricks[1]}',
        textScaler: TextScaler.noScaling,
        style: TableCorner.numbers,
      ),
    ),
  );
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({
    required this.game,
    required this.matchOverActions,
    required this.nextRoundHint,
  });

  final WhistController game;
  final List<Widget> matchOverActions;
  final String? nextRoundHint;

  @override
  Widget build(BuildContext context) {
    final over = game.stage == TableStage.matchOver;
    // Wegen der Honneurs gewinnt die Partie nicht immer, wer mehr Stiche hat.
    final won = over
        ? game.scores[0] > game.scores[1]
        : game.tricks[0] > game.tricks[1];
    final heading = switch ((over, won)) {
      (true, true) => 'Ihr gewinnt die Partie',
      (true, false) => 'Die Gegner gewinnen die Partie',
      (false, true) => 'Die Runde geht an euch',
      (false, false) => 'Die Runde geht an die Gegner',
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(heading),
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

Widget _scores(WhistController game, {required bool withRound}) => WhistScores(
  names: [
    for (var team = 0; team < 2; team++)
      '${game.nameOf(team)} und ${game.nameOf(team + 2)}',
  ],
  tricks: withRound ? game.tricks : null,
  honours: withRound ? game.honourPoints : const [0, 0],
  scores: game.scores,
);

/// Beide Seiten mit Punkten, die eigene zuerst.
class WhistScores extends StatelessWidget {
  const WhistScores({
    super.key,
    required this.names,
    required this.tricks,
    this.honours = const [0, 0],
    required this.scores,
  });

  final List<String> names;

  /// Stiche der gerade beendeten Runde, sonst `null`.
  final List<int>? tricks;

  /// Punkte für Honneurs in dieser Runde.
  final List<int> honours;
  final List<int> scores;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (side, name) in names.indexed) _row(side, name, tricks?[side]),
    ],
  );

  Widget _row(int side, String name, int? tricks) {
    final honours = this.honours[side];
    final points = tricks == null ? 0 : core.whistPoints(tricks) + honours;
    return Container(
      decoration: BoxDecoration(
        color: side == 0 ? KomColors.brass.withValues(alpha: 0.18) : null,
        borderRadius: BorderRadius.circular(6),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (tricks != null)
                  Text(
                    [
                      tricks == 1 ? '1 Stich' : '$tricks Stiche',
                      if (honours > 0) '$honours für Honneurs',
                    ].join(', '),
                    style: const TextStyle(fontSize: 15),
                  ),
              ],
            ),
          ),
          if (points > 0)
            Text(
              '+$points',
              style: const TextStyle(fontSize: 16, color: KomColors.brass),
            ),
          SizedBox(
            width: 62,
            child: Text(
              '${scores[side]} Pkt.',
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}
