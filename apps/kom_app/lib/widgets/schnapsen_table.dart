import 'package:material_ui/material_ui.dart';
import 'package:schnapsen_core/schnapsen_core.dart' as core;

import '../card_table_controller.dart';
import '../schnapsen_controller.dart';
import '../theme.dart';
import 'motion.dart';
import 'playing_card.dart';
import 'schnapsen_log.dart';
import 'schnapsen_parts.dart';
import 'seat_view.dart';
import 'table_corner.dart';
import 'table_scaffold.dart';
import 'table_view.dart';

/// Die Spielfläche einer Partie Schnapsen zu zweit.
class SchnapsenTable extends StatelessWidget {
  const SchnapsenTable({
    super.key,
    required this.game,
    required this.matchOverActions,
    this.nextRoundHint,
    this.banner,
  });

  final SchnapsenController game;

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
      title: 'Runde ${game.roundNumber}, Stand ${game.scores.join(' : ')}',
      banner: banner,
      table: TableView(
        // Neue Partie, neuer Tisch.
        key: ObjectKey(game),
        game: game,
        seatLook: _seat,
        apart: true,
        highlighted: game.winning?.id,
        corners: [
          _TalonCorner(board: game.board),
          TricksCorner(
            own: game.board.taken[SchnapsenController.human],
            other: game.board.taken[SchnapsenController.opponent],
            ownTitle: 'Deine Stiche',
            otherTitle:
                'Erster Stich von '
                '${game.nameOf(SchnapsenController.opponent)}',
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
      scores: _ScoreTable(game: game, withRound: false),
      prompt: _prompt,
      actions: _actions(context),
      onLog: () => showSchnapsenLog(context, game),
    ),
  );

  /// Höchstens zwei kurze Tasten, sonst bleibt auf schmalen Handys kein Platz
  /// für den Hinweis. Getauscht wird darum vor dem Zudrehen.
  List<Widget> _actions(BuildContext context) {
    void Function() thump(void Function() action) => () {
      thumpHaptic(context);
      action();
    };
    if (game.stage == TableStage.roundOver ||
        game.stage == TableStage.matchOver) {
      return [LogButton(onPressed: () => showSchnapsenLog(context, game))];
    }
    if (game.confirmingClose) {
      return confirmActions(
        'Zudrehen',
        no: () => game.askToClose(false),
        yes: thump(game.close),
      );
    }
    if (game.confirmingClaim) {
      return confirmActions(
        '66 melden',
        no: () => game.askToClaim(false),
        yes: thump(game.claim),
      );
    }
    final claim = [
      if (game.canClaim) ClaimButton(onPressed: () => game.askToClaim(true)),
    ];
    if (game.selected.isEmpty) {
      if (game.canSwap) {
        return [
          ...claim,
          OutlinedButton(
            onPressed: thump(game.swap),
            child: const Text('Tauschen'),
          ),
        ];
      }
      if (game.canClose) {
        return [
          ...claim,
          OutlinedButton(
            onPressed: () => game.askToClose(true),
            child: const Text('Zudrehen'),
          ),
        ];
      }
    }
    final meld = game.selectedMeld;
    return [
      ...claim,
      FilledButton(
        onPressed: game.selected.isEmpty ? null : thump(game.playSelected),
        child: Text(meld > 0 ? '$meld ansagen' : 'Legen'),
      ),
    ];
  }

  String get _prompt {
    if (game.stage == TableStage.yourTurn) {
      if (game.confirmingClose) return 'Talon wirklich zudrehen?';
      if (game.confirmingClaim) {
        final meld = game.selectedMeld;
        return meld > 0 ? '$meld ansagen und 66 melden?' : 'Hast du 66 Augen?';
      }
      if (game.selected.isNotEmpty) return 'Noch einmal tippen zum Legen';
      final led = game.led;
      if (led == null) {
        // Neben drei Tasten ist wenig Platz.
        return game.canSwap && !game.canClaim
            ? 'Du spielst an oder tauschst den Buben'
            : 'Du spielst an';
      }
      if (!game.board.strict) return 'Stechen oder abwerfen';
      final suit = suitName(led.suit);
      final card = game.playableCards.first;
      if (card.suit == led.suit) {
        return core.schnapsenBeats(card, led, game.board.trump)
            ? 'Stich mit $suit'
            : 'Bediene $suit';
      }
      return card.suit == game.board.trump
          ? 'Kein $suit: Du musst trumpfen'
          : 'Kein $suit, kein Trumpf: abwerfen';
    }
    if (game.message case final message?) return message;
    return game.active == SchnapsenController.opponent
        ? '${game.nameOf(SchnapsenController.opponent)} ist dran'
        : '';
  }

  SeatLook _seat(int player) {
    final name = game.nameOf(player);
    final note = game.noteOf(player);
    final active = game.active == player;
    final deals = game.dealer == player;
    return SeatLook(
      name: name,
      line: note ?? (deals ? 'gibt' : 'Vorhand'),
      spoken: [
        name,
        deals ? 'gibt' : 'Vorhand',
        ?note,
        if (active) 'ist dran',
      ].join(', '),
      active: active,
    );
  }
}

/// Der Talon mit der offenen Trumpfkarte, die beim Zudrehen verdeckt darauf
/// kommt. Ohne Talon bleibt nur die Trumpffarbe.
class _TalonCorner extends StatelessWidget {
  const _TalonCorner({required this.board});
  final core.SchnapsenBoard board;

  static const _cardWidth = 36.0;

  @override
  Widget build(BuildContext context) {
    final trump = suitName(board.trump);
    if (board.talon == 0) {
      return _corner(
        label: 'Trumpf',
        spoken: 'Talon leer, Trumpf ist $trump',
        child: SuitIcon(board.trump),
      );
    }
    final closed = board.closedBy != null;
    return _corner(
      label: closed ? 'Zugedreht' : 'Talon: ${board.talon}',
      spoken: closed
          ? 'Talon zugedreht, Trumpf ist $trump'
          : 'Talon mit ${board.talon} Karten, '
                'Trumpfkarte: ${cardName(board.trumpCard)}',
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: closed ? 1 : 0),
        duration: motion(context, 600),
        curve: Curves.easeInOut,
        builder: (context, t, _) => _pile(t),
      ),
    );
  }

  /// Bei [t] = 0 schaut die Trumpfkarte offen unter dem Talon hervor, bei 1
  /// liegt sie verdeckt und etwas verrutscht obenauf. Daneben erinnert dann ein
  /// Zeichen an die Trumpffarbe.
  Widget _pile(double t) {
    const icon = 26.0;
    const slipped = 5.0;
    final talonLeft = _cardWidth / 2 + t * (icon + 4 - _cardWidth / 2);
    final turned = Positioned(
      left: t * (talonLeft + slipped),
      top: t * slipped,
      child: Transform.scale(
        // Bei der Hälfte steht die Karte auf der Kante.
        scaleX: (1 - 2 * t).abs(),
        child: t < 0.5
            ? PlayingCard(card: board.trumpCard, width: _cardWidth)
            : const CardBack(width: _cardWidth),
      ),
    );
    final talon = Positioned(
      left: talonLeft,
      child: const CardBack(width: _cardWidth),
    );
    return SizedBox(
      width: talonLeft + _cardWidth + t * slipped,
      height: _cardWidth * cardAspect + t * slipped,
      child: Stack(
        children: [
          if (t > 0.5)
            Positioned(
              left: 0,
              top: (_cardWidth * cardAspect - icon) / 2,
              child: Opacity(opacity: 2 * t - 1, child: SuitIcon(board.trump)),
            ),
          if (t < 0.5) ...[turned, talon] else ...[talon, turned],
        ],
      ),
    );
  }

  Widget _corner({
    required String label,
    required String spoken,
    required Widget child,
  }) => Semantics(
    label: spoken,
    excludeSemantics: true,
    child: TableCorner(label: label, child: child),
  );
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({
    required this.game,
    required this.matchOverActions,
    required this.nextRoundHint,
  });

  final SchnapsenController game;
  final List<Widget> matchOverActions;
  final String? nextRoundHint;

  @override
  Widget build(BuildContext context) {
    final over = game.stage == TableStage.matchOver;
    final result = game.result!;
    final won = result.winner == SchnapsenController.human;
    final other = game.nameOf(SchnapsenController.opponent);
    final heading = switch ((over, won)) {
      (true, true) => 'Du gewinnst die Partie',
      (true, false) => '$other gewinnt die Partie',
      (false, true) => 'Die Runde geht an dich',
      (false, false) => 'Die Runde geht an $other',
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(heading),
        const SizedBox(height: 6),
        Text(
          _reason(result),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16),
        ),
        const SizedBox(height: 10),
        _ScoreTable(game: game, withRound: true),
        if (over) ...[
          const SizedBox(height: 10),
          Text(
            _bummerl(won ? other : 'dich', game.scores.contains(0)),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16),
          ),
        ],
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

  String _reason(core.SchnapsenResult result) {
    final won = result.winner == SchnapsenController.human;
    final other = game.nameOf(SchnapsenController.opponent);
    final eyes = game.board.eyes(result.winner);
    final loserEyes = game.board.eyes(1 - result.winner);
    if (result.winner == game.board.closedBy &&
        result.ending != core.SchnapsenEnding.claimFailed) {
      // Gewertet wird der Stand beim Zudrehen, nicht der am Ende.
      final before = switch (result.points) {
        3 => 'noch keinen Stich',
        2 => 'noch keine 33 Augen',
        _ => 'schon 33 Augen',
      };
      return won
          ? 'Du hast $eyes Augen. Beim Zudrehen hatte $other $before.'
          : '$other hat $eyes Augen. Beim Zudrehen hattest du $before.';
    }
    return switch (result.ending) {
      core.SchnapsenEnding.goal =>
        won
            ? 'Du hast 66 gemeldet und $eyes Augen'
            : '$other hat 66 gemeldet und $eyes Augen',
      core.SchnapsenEnding.claimFailed =>
        won
            ? '$other hat 66 gemeldet, aber nur $loserEyes Augen'
            : 'Du hast 66 gemeldet, aber nur $loserEyes Augen',
      core.SchnapsenEnding.lastTrick =>
        won
            ? 'Du machst den letzten Stich und hast $eyes Augen'
            : '$other macht den letzten Stich und hat $eyes Augen',
      core.SchnapsenEnding.closeFailed =>
        won
            ? '$other hat zugedreht und es nicht geschafft'
            : 'Du hast zugedreht und es nicht geschafft',
    };
  }

  static String _bummerl(String loser, bool toNil) =>
      toNil ? 'Schneider! Zwei Bummerl für $loser' : 'Ein Bummerl für $loser';
}

/// Beide Spieler mit Punkten, nach einer Runde auch mit Augen und Stichen.
class _ScoreTable extends StatelessWidget {
  const _ScoreTable({required this.game, required this.withRound});

  final SchnapsenController game;
  final bool withRound;

  @override
  Widget build(BuildContext context) {
    final result = withRound ? game.result : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var p = 0; p < core.schnapsenPlayers; p++)
          Container(
            decoration: BoxDecoration(
              color: p == SchnapsenController.human
                  ? KomColors.brass.withValues(alpha: 0.18)
                  : null,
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
                        game.nameOf(p),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (withRound)
                        Text(
                          '${game.board.eyes(p)} Augen, '
                          '${_tricks(game.board.tricks[p])}',
                          style: const TextStyle(fontSize: 15),
                        ),
                    ],
                  ),
                ),
                if (result != null && result.winner == p)
                  Text(
                    '+${result.points}',
                    style: const TextStyle(
                      fontSize: 16,
                      color: KomColors.brass,
                    ),
                  ),
                SizedBox(
                  width: 62,
                  child: Text(
                    '${game.scores[p]} Pkt.',
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  static String _tricks(int count) => switch (count) {
    0 => 'kein Stich',
    1 => '1 Stich',
    _ => '$count Stiche',
  };
}
