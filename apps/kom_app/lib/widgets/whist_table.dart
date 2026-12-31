import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';
import 'package:whist_core/whist_core.dart' as core;

import '../card_table_controller.dart';
import '../theme.dart';
import '../whist_controller.dart';
import 'player_picture.dart';
import 'game_table.dart';
import 'playing_card.dart';
import 'seat_view.dart';
import 'table_corner.dart';
import 'table_scaffold.dart';
import 'table_view.dart';
import 'whist_log.dart';

/// Die Spielfläche einer Partie Whist.
class WhistTable extends GameTable<WhistController> {
  const WhistTable({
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
      '${game.rules.rubber ? 'Partie ${game.gameNumber}' : 'Runde ${game.roundNumber}'}, '
          'bis ${game.rules.target} Punkte',
      '${game.rules.rubber ? 'Game ${game.gameNumber}' : 'Round ${game.roundNumber}'}, '
          'up to ${game.rules.target} points',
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
    onLog: () => _showLog(context),
  );

  void _showLog(BuildContext context) => showWhistLog(context, game);

  List<Widget> _actions(BuildContext context) => game.isRoundOver
      ? roundOverActions(
          onLog: () => _showLog(context),
          nextRound: game.isGameOver ? tr('Nächste Partie', 'Next game') : null,
        )
      : [playButton(context, game.selected.isEmpty ? null : game.playSelected)];

  String get _prompt => switch (game.stage) {
    TableStage.roundOver => nextRoundHint ?? '',
    TableStage.yourTurn =>
      game.selected.isEmpty ? followPrompt(game.led?.suit) : tapAgainPrompt,
    _ => waitingPrompt,
  };

  SeatLook _seat(int player) {
    final name = game.nameOf(player);
    final partner = !game.watching && player == WhistController.partner;
    final role = game.watching
        ? tr(
            'mit ${game.nameOf((player + 2) % core.whistPlayers)}',
            'with ${game.nameOf((player + 2) % core.whistPlayers)}',
          )
        : partner
        ? tr('Partner', 'partner')
        : tr('Gegner', 'opponent');
    final note = game.noteOf(player);
    final active = game.active == player;
    final deals = game.dealer == player;
    return SeatLook(
      name: name,
      // Neben einem Namen ist dafür kein Platz.
      line:
          note ??
          (deals && !game.watching ? tr('$role, gibt', '$role, dealer') : role),
      spoken: [
        name,
        role,
        if (deals) tr('gibt', 'dealer'),
        ?note,
        if (active) tr('ist dran', 'to play'),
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
        ? tr(
            'Trumpf: ${suitName(game.trump)}',
            'Trumps: ${suitName(game.trump)}',
          )
        : tr(
            'Trumpfkarte: ${cardName(game.trumpCard)}',
            'Trump card: ${cardName(game.trumpCard)}',
          ),
    excludeSemantics: true,
    child: TableCorner(
      label: tr('Trumpf', 'Trumps'),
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
        ? tr(
            'Stiche: ${_pair(game, 0)} ${game.tricks[0]}, '
                '${_pair(game, 1)} ${game.tricks[1]}',
            'Tricks: ${_pair(game, 0)} ${game.tricks[0]}, ${_pair(game, 1)} '
                '${game.tricks[1]}',
          )
        : tr(
            'Stiche: ihr ${game.tricks[0]}, Gegner ${game.tricks[1]}',
            'Tricks: you ${game.tricks[0]}, opponents ${game.tricks[1]}',
          ),
    excludeSemantics: true,
    child: TableCorner(
      label: tr('Stiche', 'Tricks'),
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
    final prize = game.rules.rubber
        ? tr('den Robber', 'the rubber')
        : tr('die Partie', 'the game');
    final part = game.isGameOver
        ? tr('Partie ${game.gameNumber}', 'Game ${game.gameNumber}')
        : tr('Die Runde', 'The round');
    final winners = _pair(game, won ? 0 : 1);
    final heading = switch ((over, won)) {
      (true, _) when game.watching => tr(
        '$winners gewinnen $prize',
        '$winners win $prize',
      ),
      (false, _) when game.watching => tr(
        '$part geht an $winners',
        '$part goes to $winners',
      ),
      (true, true) => tr('Ihr gewinnt $prize', 'You win $prize'),
      (true, false) => tr(
        'Die Gegner gewinnen $prize',
        'The opponents win $prize',
      ),
      (false, true) => tr('$part geht an euch', '$part goes to your side'),
      (false, false) => tr(
        '$part geht an die Gegner',
        '$part goes to the opponents',
      ),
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
String _pair(WhistController game, int team) => tr(
  '${game.nameOf(team)} und ${game.nameOf(team + 2)}',
  '${game.nameOf(team)} and ${game.nameOf(team + 2)}',
);

Widget _scores(WhistController game, {required bool withRound}) => WhistScores(
  game: game,
  sides: const [
    [0, 2],
    [1, 3],
  ],
  tricks: withRound ? game.tricks : null,
  honours: withRound ? game.honourPoints : const [0, 0],
  scores: game.scores,
  games: game.rules.rubber ? game.games : null,
);

/// Beide Seiten mit Punkten, die eigene zuerst.
class WhistScores extends StatelessWidget {
  const WhistScores({
    super.key,
    required this.game,
    required this.sides,
    required this.tricks,
    this.honours = const [0, 0],
    required this.scores,
    this.games,
  });

  final CardTableController game;

  /// Wer auf den beiden Seiten spielt.
  final List<List<int>> sides;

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
      for (var side = 0; side < sides.length; side++)
        _row(
          side,
          sides[side].map(game.nameOf).join(tr(' und ', ' and ')),
          tricks?[side],
        ),
    ],
  );

  Widget _row(int side, String name, int? tricks) {
    final honours = this.honours[side];
    final points = tricks == null ? 0 : core.whistPoints(tricks) + honours;
    return ScoreRow(
      game: game,
      players: sides[side],
      padding: 6,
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
                    tricks == 1
                        ? tr('1 Stich', '1 trick')
                        : tr('$tricks Stiche', '$tricks tricks'),
                    if (honours > 0)
                      tr('$honours für Honneurs', '$honours for honours'),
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
                tr('${scores[side]} Pkt.', '${scores[side]} pts'),
                style: const TextStyle(fontSize: 16),
              ),
              if (games?[side] case final won?)
                Text(
                  won == 1
                      ? tr('1 Partie', '1 game')
                      : tr('$won Partien', '$won games'),
                  maxLines: 1,
                  style: const TextStyle(fontSize: 15),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
