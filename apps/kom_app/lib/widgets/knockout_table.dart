import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';
import 'package:whist_core/whist_core.dart' as core;

import '../card_table_controller.dart';
import '../knockout_controller.dart';
import '../theme.dart';
import 'player_picture.dart';
import 'playing_card.dart';
import 'seat_view.dart';
import 'table_corner.dart';
import 'table_scaffold.dart';
import 'table_view.dart';
import 'whist_log.dart';

/// Die Spielfläche einer Partie Knock-out-Whist.
class KnockoutTable extends StatelessWidget {
  const KnockoutTable({
    super.key,
    required this.game,
    required this.matchOverActions,
    this.nextRoundHint,
    this.banner,
  });

  final KnockoutController game;

  /// Tasten unter dem Endstand.
  final List<Widget> matchOverActions;

  /// Steht statt der Taste „Nächste Runde“, wenn jemand anderes sie startet.
  final String? nextRoundHint;

  /// Hinweis über dem Tisch, z. B. wenn die Verbindung weg ist.
  final Widget? banner;

  int get _human => game.human;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: game,
    builder: (context, _) => TableScaffold(
      game: game,
      title: switch (game.start.handSize) {
        1 => tr('Letzte Runde: 1 Karte', 'Last round: 1 card'),
        final n => tr(
          'Runde ${game.roundNumber}: $n Karten',
          'Round ${game.roundNumber}: $n cards',
        ),
      },
      banner: banner,
      table: TableView(
        // Neue Partie, neuer Tisch.
        key: ObjectKey(game),
        game: game,
        seatLook: _seat,
        apart: true,
        highlighted: game.winning?.id,
        corners: [
          TrumpCorner(trump: game.board.trump),
          // Zuschauer haben keine, und die der Spieler stehen an ihren Plätzen.
          if (!game.watching)
            Semantics(
              label: tr(
                'Deine Stiche: ${game.board.tricks[_human]}',
                'Your tricks: ${game.board.tricks[_human]}',
              ),
              excludeSemantics: true,
              child: TableCorner(
                label: tr('Stiche', 'Tricks'),
                child: Text(
                  '${game.board.tricks[_human]}',
                  textScaler: TextScaler.noScaling,
                  style: TableCorner.numbers,
                ),
              ),
            ),
        ],
      ),
      panel: switch (game.stage) {
        TableStage.roundOver || TableStage.matchOver => TablePanel(
          child: _ResultPanel(game: game, matchOverActions: matchOverActions),
        ),
        _ => null,
      },
      scores: _Standings(game: game, finished: false),
      prompt: _prompt,
      actions: _actions(context),
      onLog: () => showKnockoutLog(context, game),
    ),
  );

  List<Widget> _actions(BuildContext context) {
    void Function() thump(void Function() action) => () {
      thumpHaptic(context);
      action();
    };
    final log = LogButton(onPressed: () => showKnockoutLog(context, game));
    // Neben dem Hinweis statt auf der Tafel: Mit vielen Spielern müsste man
    // dort erst zur Taste scrollen.
    if (game.stage == TableStage.roundOver) {
      return [
        log,
        if (nextRoundHint == null) ...[
          const SizedBox(width: 6),
          FilledButton(
            onPressed: game.nextRound,
            child: Text(tr('Nächste Runde', 'Next round')),
          ),
        ],
      ];
    }
    if (game.stage == TableStage.matchOver) return [log];
    if (!game.isIn(_human)) return const [];
    if (game.canNameTrump) {
      return [
        for (final suit in core.Suit.values.take(4))
          TrumpButton(suit: suit, onPressed: thump(() => game.nameTrump(suit))),
      ];
    }
    return [
      if (game.canHold)
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: OutlinedButton(
            onPressed: thump(game.hold),
            child: Text(tr('Aufheben', 'Save it')),
          ),
        ),
      FilledButton(
        onPressed: game.selected.isEmpty ? null : thump(game.playSelected),
        child: Text(tr('Legen', 'Play')),
      ),
    ];
  }

  String get _prompt {
    if (game.stage == TableStage.roundOver) return nextRoundHint ?? '';
    if (game.stage == TableStage.yourTurn) {
      if (game.canNameTrump) {
        return tr('Wähle den Trumpf', 'Choose the trump suit');
      }
      if (game.selected.isNotEmpty) {
        return tr('Noch einmal tippen zum Legen', 'Tap again to play');
      }
      if (game.canHold) return tr('Deine Gnadenkarte', "Your dog's life card");
      final led = game.board.led;
      if (led == null) return tr('Du spielst an', 'You lead');
      final follows = game.hand.any((c) => c.suit == led);
      return follows
          ? tr(
              'Bediene ${suitName(led)}',
              'Follow suit: ${suitName(led).toLowerCase()}',
            )
          : tr(
              'Kein ${suitName(led)}: trumpfen oder abwerfen',
              'No ${suitName(led).toLowerCase()}: trump or discard',
            );
    }
    if (game.message case final message?) return message;
    final p = game.active;
    if (p == null || p == _human) return '';
    return game.board.trump == null
        ? tr(
            '${game.nameOf(p)} bestimmt den Trumpf',
            '${game.nameOf(p)} is choosing trumps',
          )
        : tr('${game.nameOf(p)} ist dran', "It's ${game.nameOf(p)}'s turn");
  }

  SeatLook _seat(int player) {
    final name = game.nameOf(player);
    final note = game.noteOf(player);
    final active = game.active == player;
    final isIn = game.isIn(player);
    final tricks = game.board.tricks[player];
    final state = !isIn
        ? tr('ausgeschieden', 'out')
        : game.start.hasGrace(player) && tricks == 0
        ? tr('Gnadenkarte', "dog's life")
        : tricksText(tricks);
    return SeatLook(
      name: name,
      line: isIn ? note ?? state : state,
      spoken: [
        name,
        state,
        ?note,
        if (active) tr('ist dran', 'to play'),
      ].join(', '),
      active: active,
      out: !isIn,
    );
  }
}

String tricksText(int count) => switch (count) {
  0 => tr('kein Stich', 'no trick'),
  1 => tr('1 Stich', '1 trick'),
  _ => tr('$count Stiche', '$count tricks'),
};

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({required this.game, required this.matchOverActions});

  final KnockoutController game;
  final List<Widget> matchOverActions;

  int get _human => game.human;

  @override
  Widget build(BuildContext context) {
    final over = game.stage == TableStage.matchOver;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(_heading(over)),
        const SizedBox(height: 10),
        // Über der Liste, die mit vielen Spielern lang wird.
        if (over) ...[
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: matchOverActions,
          ),
          const SizedBox(height: 14),
        ],
        _Standings(game: game, finished: true),
      ],
    );
  }

  String _heading(bool over) {
    if (over) {
      final winner = game.standing.indexWhere((s) => s.isIn);
      return winner == _human
          ? tr('Du gewinnst die Partie', 'You win the game')
          : tr(
              '${game.nameOf(winner)} gewinnt die Partie',
              '${game.nameOf(winner)} wins the game',
            );
    }
    if (!game.isIn(_human)) {
      return tr(
        'Runde ${game.roundNumber} ist vorbei',
        'Round ${game.roundNumber} is over',
      );
    }
    return switch (game.standing[_human]) {
      core.KnockoutStanding.full => tr('Du bist weiter', 'You are still in'),
      core.KnockoutStanding.grace => tr(
        'Du bekommst eine Gnadenkarte',
        "You get a dog's life",
      ),
      core.KnockoutStanding.out => tr('Du bist ausgeschieden', 'You are out'),
    };
  }
}

/// Alle, die in dieser Runde dabei waren, mit Stichen und nach der Runde
/// damit, wie es für sie weitergeht.
class _Standings extends StatelessWidget {
  const _Standings({required this.game, required this.finished});

  final KnockoutController game;
  final bool finished;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var p = 0; p < game.playerCount; p++)
        if (game.isIn(p))
          ScoreRow(
            game: game,
            players: [p],
            padding: 4,
            children: [
              Expanded(
                child: Text(
                  game.nameOf(p),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                _state(p),
                style: TextStyle(
                  fontSize: 16,
                  color: _isOut(p)
                      ? KomColors.paper.withValues(alpha: 0.7)
                      : null,
                ),
              ),
            ],
          ),
    ],
  );

  bool _isOut(int p) => finished && !game.standing[p].isIn;

  String _state(int p) {
    final tricks = tricksText(game.board.tricks[p]);
    if (!finished) return tricks;
    return switch (game.standing[p]) {
      core.KnockoutStanding.full => tricks,
      core.KnockoutStanding.grace => tr('Gnadenkarte', "Dog's life"),
      core.KnockoutStanding.out => tr('ausgeschieden', 'out'),
    };
  }
}
