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
import 'whist_log.dart';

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
      title:
          '${game.rules.rubber ? 'Partie ${game.gameNumber}' : 'Runde ${game.roundNumber}'}, '
          'bis ${game.rules.target} Punkte',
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
          child: _ResultPanel(game: game, matchOverActions: matchOverActions),
        ),
        _ => null,
      },
      scores: _scores(game, withRound: false),
      prompt: _prompt,
      actions: _actions(context),
      onLog: () => showWhistLog(context, game),
    ),
  );

  /// Die nächste Runde startet hier und nicht in der Wertung, damit die Taste
  /// auch im Querformat ohne Scrollen zu sehen ist.
  List<Widget> _actions(BuildContext context) => switch (game.stage) {
    TableStage.matchOver => [_logButton(context)],
    TableStage.roundOver => [
      _logButton(context),
      if (nextRoundHint == null) ...[
        const SizedBox(width: 6),
        FilledButton(
          onPressed: game.nextRound,
          child: Text(game.isGameOver ? 'Nächste Partie' : 'Nächste Runde'),
        ),
      ],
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

  Widget _logButton(BuildContext context) =>
      LogButton(onPressed: () => showWhistLog(context, game));

  String get _prompt {
    if (game.stage == TableStage.roundOver) return nextRoundHint ?? '';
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
    if (p == null || p == game.human) return '';
    return '${game.nameOf(p)} ist dran';
  }

  SeatLook _seat(int player) {
    final name = game.nameOf(player);
    final partner = !game.watching && player == WhistController.partner;
    final role = game.watching
        ? 'mit ${game.nameOf((player + 2) % core.whistPlayers)}'
        : partner
        ? 'Partner'
        : 'Gegner';
    final note = game.noteOf(player);
    final active = game.active == player;
    final deals = game.dealer == player;
    return SeatLook(
      name: name,
      // Neben einem Namen ist dafür kein Platz.
      line: note ?? (deals && !game.watching ? '$role, gibt' : role),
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
    label: game.watching
        ? 'Stiche: ${_pair(game, 0)} ${game.tricks[0]}, '
              '${_pair(game, 1)} ${game.tricks[1]}'
        : 'Stiche: ihr ${game.tricks[0]}, Gegner ${game.tricks[1]}',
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
  const _ResultPanel({required this.game, required this.matchOverActions});

  final WhistController game;
  final List<Widget> matchOverActions;

  @override
  Widget build(BuildContext context) {
    final over = game.stage == TableStage.matchOver;
    // Wegen der Honneurs gewinnt die Partie nicht immer, wer mehr Stiche hat.
    final won = game.isGameOver
        ? game.scores[0] > game.scores[1]
        : game.tricks[0] > game.tricks[1];
    final prize = game.rules.rubber ? 'den Robber' : 'die Partie';
    final part = game.isGameOver ? 'Partie ${game.gameNumber}' : 'Die Runde';
    final winners = _pair(game, won ? 0 : 1);
    final heading = switch ((over, won)) {
      (true, _) when game.watching => '$winners gewinnen $prize',
      (false, _) when game.watching => '$part geht an $winners',
      (true, true) => 'Ihr gewinnt $prize',
      (true, false) => 'Die Gegner gewinnen $prize',
      (false, true) => '$part geht an euch',
      (false, false) => '$part geht an die Gegner',
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(heading),
        const SizedBox(height: 10),
        if (over) ...[
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: matchOverActions,
          ),
          const SizedBox(height: 14),
        ],
        _scores(game, withRound: true),
      ],
    );
  }
}

/// Die beiden Spieler des Paars [team].
String _pair(WhistController game, int team) =>
    '${game.nameOf(team)} und ${game.nameOf(team + 2)}';

Widget _scores(WhistController game, {required bool withRound}) => WhistScores(
  names: [for (var team = 0; team < 2; team++) _pair(game, team)],
  own: game.human,
  tricks: withRound ? game.tricks : null,
  honours: withRound ? game.honourPoints : const [0, 0],
  scores: game.scores,
  games: game.rules.rubber ? game.games : null,
);

/// Beide Seiten mit Punkten, die eigene zuerst.
class WhistScores extends StatelessWidget {
  const WhistScores({
    super.key,
    required this.names,
    required this.own,
    required this.tricks,
    this.honours = const [0, 0],
    required this.scores,
    this.games,
  });

  final List<String> names;

  /// Die hervorgehobene eigene Seite.
  final int own;

  /// Stiche der gerade beendeten Runde, sonst `null`.
  final List<int>? tricks;

  /// Punkte für Honneurs in dieser Runde.
  final List<int> honours;
  final List<int> scores;

  /// Gewonnene Partien beim Robber, sonst `null`.
  final List<int>? games;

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
        color: side == own ? KomColors.brass.withValues(alpha: 0.18) : null,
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
            width: games == null ? 62 : 78,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${scores[side]} Pkt.',
                  style: const TextStyle(fontSize: 16),
                ),
                if (games?[side] case final won?)
                  Text(
                    won == 1 ? '1 Partie' : '$won Partien',
                    maxLines: 1,
                    style: const TextStyle(fontSize: 15),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
