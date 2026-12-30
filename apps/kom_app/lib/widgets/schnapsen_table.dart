import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';
import 'package:schnapsen_core/schnapsen_core.dart' as core;

import '../card_table_controller.dart';
import '../schnapsen_controller.dart';
import '../theme.dart';
import 'motion.dart';
import 'player_picture.dart';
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
      title: tr(
        'Runde ${game.roundNumber}, Stand ${game.scores.join(' : ')}',
        'Round ${game.roundNumber}, score ${game.scores.join(' : ')}',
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
          _TalonCorner(board: game.board),
          TricksCorner(
            closed: game.watching,
            own: game.board.taken[0],
            other: game.board.taken[SchnapsenController.opponent],
            ownTitle: tr('Deine Stiche', 'Your tricks'),
            otherTitle: tr(
              'Erster Stich von '
                  '${game.nameOf(SchnapsenController.opponent)}',
              "${game.nameOf(SchnapsenController.opponent)}'s first trick",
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
        tr('Zudrehen', 'Close talon'),
        no: () => game.askToClose(false),
        yes: thump(game.close),
      );
    }
    if (game.confirmingClaim) {
      return claimActions(
        game.selectedMeld,
        cancel: () => game.askToClaim(false),
        onlyMeld: thump(game.onlyMeld),
        claim: thump(game.claim),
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
            child: Text(tr('Tauschen', 'Swap')),
          ),
        ];
      }
      if (game.canClose) {
        return [
          ...claim,
          OutlinedButton(
            onPressed: () => game.askToClose(true),
            child: Text(tr('Zudrehen', 'Close talon')),
          ),
        ];
      }
    }
    final meld = game.selectedMeld;
    return [
      ...claim,
      FilledButton(
        onPressed: game.selected.isEmpty ? null : thump(game.playSelected),
        child: Text(
          meld > 0 ? tr('$meld ansagen', 'Declare $meld') : tr('Legen', 'Play'),
        ),
      ),
    ];
  }

  String get _prompt {
    if (game.stage == TableStage.yourTurn) {
      if (game.confirmingClose) {
        return tr('Talon wirklich zudrehen?', 'Really close the talon?');
      }
      if (game.confirmingClaim) {
        final meld = game.selectedMeld;
        return meld > 0
            ? tr('$meld ansagen und 66 melden?', 'Declare $meld and claim 66?')
            : tr('Hast du 66 Augen?', 'Do you have 66 card points?');
      }
      if (game.selected.isNotEmpty) {
        return tr('Noch einmal tippen zum Legen', 'Tap again to play');
      }
      final led = game.led;
      if (led == null) {
        // Neben drei Tasten ist wenig Platz.
        return game.canSwap && !game.canClaim
            ? tr(
                'Du spielst an oder tauschst den Buben',
                'You lead or swap the jack',
              )
            : tr('Du spielst an', 'You lead');
      }
      if (!game.board.strict) {
        return tr('Stechen oder abwerfen', 'Beat or discard');
      }
      final suit = suitName(led.suit);
      final card = game.playableCards.first;
      if (card.suit == led.suit) {
        return core.schnapsenBeats(card, led, game.board.trump)
            ? tr('Stich mit $suit', 'Beat with ${suit.toLowerCase()}')
            : tr('Bediene $suit', 'Follow suit: ${suit.toLowerCase()}');
      }
      return card.suit == game.board.trump
          ? tr(
              'Kein $suit: Du musst trumpfen',
              'No ${suit.toLowerCase()}: you have to trump',
            )
          : tr(
              'Kein $suit, kein Trumpf: abwerfen',
              'No ${suit.toLowerCase()}, no trump: discard',
            );
    }
    if (game.message case final message?) return message;
    final p = game.active;
    return p == null || p == game.human
        ? ''
        : tr('${game.nameOf(p)} ist dran', "It's ${game.nameOf(p)}'s turn");
  }

  SeatLook _seat(int player) {
    final name = game.nameOf(player);
    final note = game.noteOf(player);
    final active = game.active == player;
    final deals = game.dealer == player;
    return SeatLook(
      name: name,
      line: note ?? (deals ? tr('gibt', 'dealer') : tr('Vorhand', 'leads')),
      spoken: [
        name,
        deals ? tr('gibt', 'dealer') : tr('Vorhand', 'leads'),
        ?note,
        if (active) tr('ist dran', 'to play'),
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
        label: tr('Trumpf', 'Trumps'),
        spoken: tr(
          'Talon leer, Trumpf ist $trump',
          'Talon empty, trumps are $trump',
        ),
        child: SuitIcon(board.trump),
      );
    }
    final closed = board.closedBy != null;
    return _corner(
      label: closed ? tr('Zugedreht', 'Closed') : 'Talon: ${board.talon}',
      spoken: closed
          ? tr(
              'Talon zugedreht, Trumpf ist $trump',
              'Talon closed, trumps are $trump',
            )
          : tr(
              'Talon mit ${board.talon} Karten, '
                  'Trumpfkarte: ${cardName(board.trumpCard)}',
              'Talon with ${board.talon} cards, trump card: '
                  '${cardName(board.trumpCard)}',
            ),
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
    final won = result.winner == game.human;
    final other = game.nameOf(result.winner);
    final loser = 1 - result.winner;
    final heading = switch ((over, won)) {
      (true, true) => tr('Du gewinnst die Partie', 'You win the game'),
      (true, false) => tr('$other gewinnt die Partie', '$other wins the game'),
      (false, true) => tr('Die Runde geht an dich', 'The round goes to you'),
      (false, false) => tr(
        'Die Runde geht an $other',
        'The round goes to $other',
      ),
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
            _bummerl(
              loser == game.human ? tr('dich', 'you') : game.nameOf(loser),
              game.scores.contains(0),
            ),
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
    final loser = 1 - result.winner;
    final eyes = game.board.eyes(result.winner);
    final loserEyes = game.board.eyes(loser);
    String has(int p) => p == game.human
        ? tr('Du hast', 'You have')
        : tr('${game.nameOf(p)} hat', '${game.nameOf(p)} has');
    if (result.winner == game.board.closedBy &&
        result.ending != core.SchnapsenEnding.claimFailed) {
      // Gewertet wird der Stand beim Zudrehen, nicht der am Ende.
      final before = switch (result.points) {
        3 => tr('noch keinen Stich', 'no trick yet'),
        2 => tr('noch keine 33 Augen', 'fewer than 33 card points'),
        _ => tr('schon 33 Augen', 'already 33 card points'),
      };
      final had = loser == game.human
          ? tr('hattest du', 'you had')
          : tr('hatte ${game.nameOf(loser)}', '${game.nameOf(loser)} had');
      return tr(
        '${has(result.winner)} $eyes Augen. Beim Zudrehen $had $before.',
        '${has(result.winner)} $eyes card points. When the talon was '
            'closed, $had $before.',
      );
    }
    return switch (result.ending) {
      core.SchnapsenEnding.goal => tr(
        '${has(result.winner)} 66 gemeldet und $eyes Augen',
        '${has(result.winner)} claimed 66 with $eyes card points',
      ),
      core.SchnapsenEnding.claimFailed => tr(
        '${has(loser)} 66 gemeldet, aber nur $loserEyes Augen',
        '${has(loser)} claimed 66 with only $loserEyes card points',
      ),
      core.SchnapsenEnding.lastTrick =>
        result.winner == game.human
            ? tr(
                'Du machst den letzten Stich und hast $eyes Augen',
                'You take the last trick and have $eyes card points',
              )
            : tr(
                '${game.nameOf(result.winner)} macht den letzten Stich und hat '
                    '$eyes Augen',
                '${game.nameOf(result.winner)} takes the last trick and has $eyes '
                    'card points',
              ),
      core.SchnapsenEnding.closeFailed => tr(
        '${has(loser)} zugedreht und es nicht geschafft',
        '${has(loser)} closed the talon and not made it',
      ),
    };
  }

  static String _bummerl(String loser, bool toNil) => toNil
      ? tr(
          'Schneider! Zwei Bummerl für $loser',
          'Schneider! Two bummerls for $loser',
        )
      : tr('Ein Bummerl für $loser', 'A bummerl for $loser');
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
          ScoreRow(
            game: game,
            players: [p],
            padding: 6,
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
                        tr(
                          '${game.board.eyes(p)} Augen, '
                              '${_tricks(game.board.tricks[p])}',
                          '${game.board.eyes(p)} card points, '
                              '${_tricks(game.board.tricks[p])}',
                        ),
                        style: const TextStyle(fontSize: 15),
                      ),
                  ],
                ),
              ),
              if (result != null && result.winner == p)
                Text(
                  '+${result.points}',
                  style: const TextStyle(fontSize: 16, color: KomColors.brass),
                ),
              SizedBox(
                width: 62,
                child: Text(
                  tr('${game.scores[p]} Pkt.', '${game.scores[p]} pts'),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ],
          ),
      ],
    );
  }

  static String _tricks(int count) => switch (count) {
    0 => tr('kein Stich', 'no trick'),
    1 => tr('1 Stich', '1 trick'),
    _ => tr('$count Stiche', '$count tricks'),
  };
}
