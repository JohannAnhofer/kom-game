import 'package:material_ui/material_ui.dart';
import 'package:whist_core/whist_core.dart' as core;

import '../card_table_controller.dart';
import '../theme.dart';
import '../whist_controller.dart';
import 'card_symbols.dart';
import 'playing_card.dart';
import 'seat_view.dart';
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
      scores: _ScoreTable(game: game, withRound: false),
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
    child: _Corner(
      label: 'Trumpf',
      child: game.trumpTaken
          ? CustomPaint(
              size: const Size.square(26),
              painter: _SuitPainter(game.trump),
            )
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
    child: _Corner(
      label: 'Stiche',
      child: Text(
        '${game.tricks[0]} : ${game.tricks[1]}',
        textScaler: TextScaler.noScaling,
        style: const TextStyle(
          fontFamily: displayFont,
          fontWeight: FontWeight.w800,
          fontSize: 22,
          height: 1.18,
          color: KomColors.ink,
        ),
      ),
    ),
  );
}

class _Corner extends StatelessWidget {
  const _Corner({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 58),
    padding: const EdgeInsets.fromLTRB(6, 3, 6, 4),
    decoration: BoxDecoration(
      color: KomColors.paper.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          textScaler: TextScaler.noScaling,
          style: const TextStyle(
            fontSize: 12,
            height: 1.2,
            color: KomColors.ink,
          ),
        ),
        child,
      ],
    ),
  );
}

class _SuitPainter extends CustomPainter {
  _SuitPainter(this.suit);
  final core.Suit suit;

  @override
  void paint(Canvas canvas, Size size) {
    final red = suit == core.Suit.hearts || suit == core.Suit.diamonds;
    canvas.drawPath(
      suitPath(suit, (Offset.zero & size).deflate(2)),
      Paint()..color = red ? KomColors.red : KomColors.ink,
    );
  }

  @override
  bool shouldRepaint(_SuitPainter old) => old.suit != suit;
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
    final won = game.tricks[0] > game.tricks[1];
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
        _ScoreTable(game: game, withRound: true),
        const SizedBox(height: 16),
        if (over)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: matchOverActions,
          )
        else if (nextRoundHint case final hint?)
          Text(
            hint,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16),
          )
        else
          FilledButton(
            onPressed: game.nextRound,
            child: const Text('Nächste Runde'),
          ),
      ],
    );
  }
}

/// Beide Paare mit Punkten, nach einer Runde auch mit Stichen.
class _ScoreTable extends StatelessWidget {
  const _ScoreTable({required this.game, required this.withRound});

  final WhistController game;
  final bool withRound;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var team = 0; team < 2; team++)
        Container(
          decoration: BoxDecoration(
            color: team == 0 ? KomColors.brass.withValues(alpha: 0.18) : null,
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
                      '${game.nameOf(team)} und ${game.nameOf(team + 2)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (withRound)
                      Text(
                        game.tricks[team] == 1
                            ? '1 Stich'
                            : '${game.tricks[team]} Stiche',
                        style: const TextStyle(fontSize: 15),
                      ),
                  ],
                ),
              ),
              if (withRound && core.whistPoints(game.tricks[team]) > 0)
                Text(
                  '+${core.whistPoints(game.tricks[team])}',
                  style: const TextStyle(fontSize: 16, color: KomColors.brass),
                ),
              SizedBox(
                width: 62,
                child: Text(
                  '${game.scores[team]} Pkt.',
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
