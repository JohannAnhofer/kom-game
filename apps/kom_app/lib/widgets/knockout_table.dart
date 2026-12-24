import 'package:material_ui/material_ui.dart';
import 'package:whist_core/whist_core.dart' as core;

import '../card_table_controller.dart';
import '../knockout_controller.dart';
import '../theme.dart';
import 'playing_card.dart';
import 'seat_view.dart';
import 'table_corner.dart';
import 'table_scaffold.dart';
import 'table_view.dart';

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

  static const _human = KnockoutController.human;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: game,
    builder: (context, _) => TableScaffold(
      game: game,
      title: switch (game.start.handSize) {
        1 => 'Letzte Runde: 1 Karte',
        final n => 'Runde ${game.roundNumber}: $n Karten',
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
          _TrumpCorner(trump: game.board.trump),
          Semantics(
            label: 'Deine Stiche: ${game.board.tricks[_human]}',
            excludeSemantics: true,
            child: TableCorner(
              label: 'Stiche',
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
    ),
  );

  List<Widget> _actions(BuildContext context) {
    void Function() thump(void Function() action) => () {
      thumpHaptic(context);
      action();
    };
    // Neben dem Hinweis statt auf der Tafel: Mit vielen Spielern müsste man
    // dort erst zur Taste scrollen.
    if (game.stage == TableStage.roundOver) {
      return [
        if (nextRoundHint == null)
          FilledButton(
            onPressed: game.nextRound,
            child: const Text('Nächste Runde'),
          ),
      ];
    }
    if (game.stage == TableStage.matchOver || !game.isIn(_human)) {
      return const [];
    }
    if (game.canNameTrump) {
      return [
        for (final suit in core.Suit.values.take(4))
          _TrumpButton(
            suit: suit,
            onPressed: thump(() => game.nameTrump(suit)),
          ),
      ];
    }
    return [
      if (game.canHold)
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: OutlinedButton(
            onPressed: thump(game.hold),
            child: const Text('Aufheben'),
          ),
        ),
      FilledButton(
        onPressed: game.selected.isEmpty ? null : thump(game.playSelected),
        child: const Text('Legen'),
      ),
    ];
  }

  String get _prompt {
    if (game.stage == TableStage.roundOver) return nextRoundHint ?? '';
    if (game.stage == TableStage.yourTurn) {
      if (game.canNameTrump) return 'Wähle den Trumpf';
      if (game.selected.isNotEmpty) return 'Noch einmal tippen zum Legen';
      if (game.canHold) return 'Deine Gnadenkarte';
      final led = game.board.led;
      if (led == null) return 'Du spielst an';
      final follows = game.hand.any((c) => c.suit == led);
      return follows
          ? 'Bediene ${suitName(led)}'
          : 'Kein ${suitName(led)}: trumpfen oder abwerfen';
    }
    if (game.message case final message?) return message;
    final p = game.active;
    if (p == null || p == _human) return '';
    return game.board.trump == null
        ? '${game.nameOf(p)} bestimmt den Trumpf'
        : '${game.nameOf(p)} ist dran';
  }

  SeatLook _seat(int player) {
    final name = game.nameOf(player);
    final note = game.noteOf(player);
    final active = game.active == player;
    final isIn = game.isIn(player);
    final tricks = game.board.tricks[player];
    final state = !isIn
        ? 'ausgeschieden'
        : game.start.hasGrace(player) && tricks == 0
        ? 'Gnadenkarte'
        : tricksText(tricks);
    return SeatLook(
      name: name,
      line: isIn ? note ?? state : state,
      spoken: [name, state, ?note, if (active) 'ist dran'].join(', '),
      active: active,
      out: !isIn,
    );
  }
}

String tricksText(int count) => switch (count) {
  0 => 'kein Stich',
  1 => '1 Stich',
  _ => '$count Stiche',
};

class _TrumpButton extends StatelessWidget {
  const _TrumpButton({required this.suit, required this.onPressed});
  final core.Suit suit;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 6),
    child: IconButton(
      tooltip: '${suitName(suit)} ist Trumpf',
      style: IconButton.styleFrom(
        backgroundColor: KomColors.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        fixedSize: const Size.square(44),
        padding: EdgeInsets.zero,
      ),
      onPressed: onPressed,
      icon: SuitIcon(suit),
    ),
  );
}

class _TrumpCorner extends StatelessWidget {
  const _TrumpCorner({required this.trump});
  final core.Suit? trump;

  @override
  Widget build(BuildContext context) => Semantics(
    label: switch (trump) {
      null => 'Trumpf ist noch offen',
      final suit => 'Trumpf: ${suitName(suit)}',
    },
    excludeSemantics: true,
    child: TableCorner(
      label: 'Trumpf',
      child: switch (trump) {
        null => const Text(
          '?',
          textScaler: TextScaler.noScaling,
          style: TableCorner.numbers,
        ),
        final suit => SuitIcon(suit),
      },
    ),
  );
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({required this.game, required this.matchOverActions});

  final KnockoutController game;
  final List<Widget> matchOverActions;

  static const _human = KnockoutController.human;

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
          ? 'Du gewinnst die Partie'
          : '${game.nameOf(winner)} gewinnt die Partie';
    }
    if (!game.isIn(_human)) return 'Runde ${game.roundNumber} ist vorbei';
    return switch (game.standing[_human]) {
      core.KnockoutStanding.full => 'Du bist weiter',
      core.KnockoutStanding.grace => 'Du bekommst eine Gnadenkarte',
      core.KnockoutStanding.out => 'Du bist ausgeschieden',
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
          Container(
            decoration: BoxDecoration(
              color: p == KnockoutController.human
                  ? KomColors.brass.withValues(alpha: 0.18)
                  : null,
              borderRadius: BorderRadius.circular(6),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Row(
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
          ),
    ],
  );

  bool _isOut(int p) => finished && !game.standing[p].isIn;

  String _state(int p) {
    final tricks = tricksText(game.board.tricks[p]);
    if (!finished) return tricks;
    return switch (game.standing[p]) {
      core.KnockoutStanding.full => tricks,
      core.KnockoutStanding.grace => 'Gnadenkarte',
      core.KnockoutStanding.out => 'ausgeschieden',
    };
  }
}
