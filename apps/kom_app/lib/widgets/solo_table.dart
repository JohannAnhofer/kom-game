import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart';
import 'package:whist_core/whist_core.dart' as core;

import '../card_table_controller.dart';
import '../solo_controller.dart';
import '../theme.dart';
import 'playing_card.dart';
import 'seat_view.dart';
import 'table_corner.dart';
import 'table_scaffold.dart';
import 'table_view.dart';
import 'whist_log.dart';

/// Wie eine Ansage heißt.
String soloName(core.SoloCall call) => switch (call) {
  core.SoloCall.pass => 'Passe',
  core.SoloCall.prop => 'Vorschlag',
  core.SoloCall.cop => 'Mitgehen',
  core.SoloCall.solo => 'Solo',
  core.SoloCall.misere => 'Misère',
  core.SoloCall.abundance => 'Abondance',
  core.SoloCall.abundanceTurned => 'Abondance in Trumpf',
  core.SoloCall.openMisere => 'Offene Misère',
  core.SoloCall.slam => 'Schlemm',
};

/// Was für [call] zu tun ist.
String soloHint(core.SoloCall call) => switch (call) {
  core.SoloCall.pass => 'In dieser Runde nichts ansagen.',
  core.SoloCall.prop =>
    'Acht Stiche zusammen mit dem, der mitgeht. Die aufgedeckte Farbe ist '
        'Trumpf.',
  core.SoloCall.cop =>
    'Zusammen acht Stiche machen. Die aufgedeckte Farbe ist Trumpf.',
  core.SoloCall.solo =>
    'Allein fünf Stiche machen. Die aufgedeckte Farbe ist Trumpf.',
  core.SoloCall.misere => 'Ohne Trumpf keinen einzigen Stich machen.',
  core.SoloCall.abundance =>
    'Allein neun Stiche machen. Den Trumpf wählst du danach, aber nicht die '
        'aufgedeckte Farbe.',
  core.SoloCall.abundanceTurned =>
    'Allein neun Stiche machen. Die aufgedeckte Farbe ist Trumpf.',
  core.SoloCall.openMisere =>
    'Ohne Trumpf keinen einzigen Stich machen. Nach dem ersten Stich liegt '
        'die Hand offen auf dem Tisch.',
  core.SoloCall.slam =>
    'Ohne Trumpf allein alle 13 Stiche machen und selbst ausspielen.',
};

/// Die Spielfläche einer Partie Solo-Whist.
class SoloTable extends StatelessWidget {
  const SoloTable({
    super.key,
    required this.game,
    required this.matchOverActions,
    this.nextRoundHint,
    this.banner,
  });

  final SoloController game;

  /// Tasten unter dem Endstand.
  final List<Widget> matchOverActions;

  /// Steht statt der Taste „Nächste Runde“, wenn jemand anderes sie startet.
  final String? nextRoundHint;

  /// Hinweis über dem Tisch, z. B. wenn die Verbindung weg ist.
  final Widget? banner;

  int get _human => game.human;

  /// Die Ansage ist vorbei, und es gibt ein Spiel.
  bool get _playing =>
      game.board.contract != null && game.board.step != core.SoloStep.call;

  /// „Solo: Resi“ oder „Vorschlag: Du und Resi“.
  String get _running {
    final core.SoloBoard(:contract, :bidder, :partner) = game.board;
    final names = [bidder!, ?partner].map(game.nameOf).join(' und ');
    return '${soloName(contract!)}: $names';
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: game,
    builder: (context, _) => TableScaffold(
      game: game,
      title: _playing
          ? _running
          : 'Runde ${game.countedRound} von ${game.rules.rounds}',
      banner: _banner,
      table: TableView(
        // Neue Partie, neuer Tisch.
        key: ObjectKey(game),
        game: game,
        seatLook: _seat,
        apart: true,
        highlighted: game.winning?.id,
        corners: [
          if (_playing)
            TrumpCorner(trump: game.board.trump)
          else
            _TurnUpCorner(card: game.board.turnUp),
          if (_playing) _GoalCorner(game: game),
        ],
      ),
      panel: switch (game.stage) {
        TableStage.roundOver || TableStage.matchOver => TablePanel(
          child: _ResultPanel(game: game, matchOverActions: matchOverActions),
        ),
        _ when game.canCall => TablePanel(
          // Damit im Querformat alles ohne Scrollen zu sehen ist.
          maxWidth: 560,
          child: _CallPanel(game: game),
        ),
        _ => null,
      },
      scores: _Scores(game: game, withRound: false),
      prompt: _prompt,
      actions: _actions(context),
      onLog: () => showSoloLog(context, game),
    ),
  );

  Widget? get _banner {
    final open = _playing && game.board.contract == core.SoloCall.openMisere
        ? _OpenHand(game: game)
        : null;
    if (open == null || banner == null) return open ?? banner;
    return Column(mainAxisSize: MainAxisSize.min, children: [banner!, open]);
  }

  List<Widget> _actions(BuildContext context) {
    void Function() thump(void Function() action) => () {
      thumpHaptic(context);
      action();
    };
    final log = LogButton(onPressed: () => showSoloLog(context, game));
    // Neben dem Hinweis statt auf der Tafel: Im Querformat müsste man dort
    // erst zur Taste scrollen.
    if (game.stage == TableStage.roundOver) {
      return [
        log,
        if (nextRoundHint == null) ...[
          const SizedBox(width: 6),
          FilledButton(
            onPressed: game.nextRound,
            child: const Text('Nächste Runde'),
          ),
        ],
      ];
    }
    if (game.stage == TableStage.matchOver) return [log];
    if (game.canCall) {
      return [
        FilledButton(
          onPressed: thump(game.call),
          child: Text(switch (game.chosen) {
            null => 'Passen',
            core.SoloCall.cop => 'Mitgehen',
            _ => 'Ansagen',
          }),
        ),
      ];
    }
    if (game.canNameTrump) {
      return [
        for (final suit in core.Suit.values.take(4))
          if (suit != game.board.turnUp.suit)
            TrumpButton(
              suit: suit,
              onPressed: thump(() => game.nameTrump(suit)),
            ),
      ];
    }
    return [
      if (_playing)
        FilledButton(
          onPressed: game.selected.isEmpty ? null : thump(game.playSelected),
          child: const Text('Legen'),
        ),
    ];
  }

  String get _prompt {
    if (game.stage == TableStage.roundOver) return nextRoundHint ?? '';
    if (game.canCall) {
      final board = game.board;
      if (game.chosen case final chosen?) return soloName(chosen);
      if (board.contract case final contract?) {
        if (board.bidder == _human) return 'Niemand geht mit';
        final partner = board.partner;
        final who = [board.bidder!, ?partner].map(game.nameOf).join(' und ');
        return '$who: ${soloName(contract)}';
      }
      return 'Willst du etwas ansagen?';
    }
    if (game.canNameTrump) return 'Wähle deinen Trumpf';
    if (game.canSelect) {
      if (game.selected.isNotEmpty) return 'Noch einmal tippen zum Legen';
      final led = game.board.led;
      if (led == null) return 'Du spielst an';
      if (game.hand.any((c) => c.suit == led)) {
        return 'Bediene ${suitName(led)}';
      }
      return game.board.trump == core.Suit.none
          ? 'Kein ${suitName(led)}: abwerfen'
          : 'Kein ${suitName(led)}: trumpfen oder abwerfen';
    }
    if (game.message case final message?) return message;
    final p = game.active;
    if (p == null || p == _human) return '';
    return game.board.step == core.SoloStep.nameTrump
        ? '${game.nameOf(p)} bestimmt den Trumpf'
        : '${game.nameOf(p)} ist dran';
  }

  SeatLook _seat(int player) {
    final name = game.nameOf(player);
    final board = game.board;
    final note = game.noteOf(player);
    final active = game.active == player;
    final attacks = _playing && board.attacks(player);
    final friend = _playing && !game.watching && board.together(player, _human);
    final role = !_playing
        ? (game.watching ? '' : 'Mitspieler')
        : friend
        ? 'Partner'
        : 'Gegner';
    final String line;
    if (_playing) {
      line = !attacks || friend
          ? role
          : board.partner == null
          ? 'spielt allein'
          : player == board.bidder
          ? 'Vorschlag'
          : 'geht mit';
    } else {
      line = switch (board.calls[player]) {
        null => player == game.dealer ? 'gibt' : role,
        core.SoloCall.pass => 'passt',
        core.SoloCall.cop => 'geht mit',
        // Der volle Name passt nicht unter die Spielmarke.
        core.SoloCall.abundanceTurned => 'Abondance +',
        final call => soloName(call),
      };
    }
    return SeatLook(
      name: name,
      line: note ?? line,
      spoken: [
        name,
        if (_playing && line != role) role,
        line,
        ?note,
        if (active) 'ist dran',
      ].join(', '),
      active: active,
      crown: attacks,
      sash: friend
          ? const [KomColors.brass, KomColors.paper, KomColors.brass]
          : const [],
    );
  }
}

/// Die aufgedeckte Karte, solange noch angesagt wird.
class _TurnUpCorner extends StatelessWidget {
  const _TurnUpCorner({required this.card});
  final core.Card card;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Aufgedeckt: ${cardName(card)}',
    excludeSemantics: true,
    child: TableCorner(
      label: 'Trumpf',
      child: PlayingCard(card: card, width: 34),
    ),
  );
}

/// Stiche des Spielers und wie viele er braucht.
class _GoalCorner extends StatelessWidget {
  const _GoalCorner({required this.game});
  final SoloController game;

  @override
  Widget build(BuildContext context) {
    final board = game.board;
    final goal = board.contract!.goal;
    final tricks = board.attackTricks;
    final own = !game.watching && board.attacks(game.human);
    final whose = !own
        ? 'Stiche des Spielers'
        : board.partner == null
        ? 'Deine Stiche'
        : 'Eure Stiche';
    return Semantics(
      label: goal == 0
          ? '$whose: $tricks, erlaubt ist keiner'
          : '$whose: $tricks von $goal',
      excludeSemantics: true,
      child: TableCorner(
        label: 'Stiche',
        child: Text(
          goal == 0 ? '$tricks' : '$tricks / $goal',
          textScaler: TextScaler.noScaling,
          style: TableCorner.numbers,
        ),
      ),
    );
  }
}

/// Die offene Hand bei der offenen Misère. Der Platz ist von Anfang an da,
/// damit der Tisch nach dem ersten Stich nicht springt.
class _OpenHand extends StatelessWidget {
  const _OpenHand({required this.game});
  final SoloController game;

  static const _style = TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.w700,
    color: KomColors.ink,
  );

  @override
  Widget build(BuildContext context) {
    final bidder = game.board.bidder!;
    final own = bidder == game.human;
    final cards = game.openHand;
    final name = game.nameOf(bidder);
    return Container(
      height: 34,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: KomColors.paper.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: cards == null || own
            ? Text(
                cards != null
                    ? 'Deine Hand liegt offen'
                    : own
                    ? 'Deine Hand liegt nach dem ersten Stich offen'
                    : 'Die Hand von $name liegt nach dem ersten Stich offen',
                style: _style.copyWith(fontSize: 16),
              )
            : Semantics(
                label: 'Hand von $name: ${cards.map(cardName).join(', ')}',
                excludeSemantics: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final suit in {for (final c in cards) c.suit}) ...[
                      const SizedBox(width: 6),
                      SuitIcon(suit),
                      const SizedBox(width: 2),
                      Text(
                        [
                          for (final c in cards)
                            if (c.suit == suit) _short(c.rank),
                        ].join(' '),
                        style: _style,
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  static String _short(core.Rank rank) => switch (rank) {
    core.Rank.jack => 'B',
    core.Rank.queen => 'D',
    core.Rank.king => 'K',
    core.Rank.ace => 'A',
    _ => '${core.whistStrength(rank) + 2}',
  };
}

/// Auswahl der möglichen Ansagen.
class _CallPanel extends StatelessWidget {
  const _CallPanel({required this.game});
  final SoloController game;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final call in game.biddable)
            ChoiceChip(
              label: Text('${soloName(call)} ${call.units}'),
              selected: game.chosen == call,
              showCheckmark: false,
              onSelected: (_) {
                tickHaptic(context);
                game.choose(call);
              },
            ),
        ],
      ),
      const SizedBox(height: 10),
      Text(
        switch (game.chosen) {
          final chosen? => soloHint(chosen),
          null => 'Tippe ein Spiel an oder passe.',
        },
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16),
      ),
    ],
  );
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({required this.game, required this.matchOverActions});

  final SoloController game;
  final List<Widget> matchOverActions;

  int get _human => game.human;
  static const _text = TextStyle(fontSize: 16);

  @override
  Widget build(BuildContext context) {
    final over = game.stage == TableStage.matchOver;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(over ? _winners : _outcome),
        const SizedBox(height: 6),
        Text(
          over ? _outcome : _details,
          textAlign: TextAlign.center,
          style: _text,
        ),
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
        _Scores(game: game, withRound: !game.board.isThrownIn),
      ],
    );
  }

  /// „Ihr schafft den Vorschlag nicht“.
  String get _outcome {
    final board = game.board;
    if (board.isThrownIn) {
      return board.calls.contains(core.SoloCall.prop)
          ? 'Niemand geht mit'
          : 'Alle passen';
    }
    final not = board.made! ? '' : ' nicht';
    final what = switch (board.contract!) {
      core.SoloCall.prop => 'den Vorschlag',
      core.SoloCall.solo => 'das Solo',
      core.SoloCall.slam => 'den Schlemm',
      core.SoloCall.openMisere => 'die offene Misère',
      final call => 'die ${soloName(call)}',
    };
    if (board.partner case final partner?) {
      if (board.attacks(_human)) return 'Ihr schafft $what$not';
      return '${game.nameOf(board.bidder!)} und ${game.nameOf(partner)} '
          'schaffen $what$not';
    }
    return board.bidder == _human
        ? 'Du schaffst $what$not'
        : '${game.nameOf(board.bidder!)} schafft $what$not';
  }

  String get _details {
    final board = game.board;
    if (board.isThrownIn) return 'Es wird neu gegeben, die Runde zählt nicht.';
    final goal = board.contract!.goal;
    if (goal > 0) return '${board.attackTricks} von $goal Stichen';
    return board.made!
        ? 'Kein einziger Stich'
        : 'Der ${board.tricksDone}. Stich war einer zu viel';
  }

  String get _winners {
    final most = game.scores.reduce((a, b) => a > b ? a : b);
    final winners = [
      for (final (p, score) in game.scores.indexed)
        if (score == most) p,
    ];
    if (winners.length == 1) {
      return winners.single == _human
          ? 'Du gewinnst die Partie'
          : '${game.nameOf(winners.single)} gewinnt die Partie';
    }
    final names = [for (final p in winners) game.nameOf(p)];
    final last = names.removeLast();
    final verb = winners.contains(_human) ? 'gewinnt' : 'gewinnen';
    return '${names.join(', ')} und $last $verb die Partie';
  }
}

/// Alle Spieler mit ihren Punkten.
class _Scores extends StatelessWidget {
  const _Scores({required this.game, required this.withRound});

  final SoloController game;

  /// Auch zeigen, was die Runde gebracht hat.
  final bool withRound;

  @override
  Widget build(BuildContext context) {
    final points = game.board.points;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (p, score) in game.scores.indexed)
          Container(
            decoration: BoxDecoration(
              color: p == game.human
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
                if (withRound)
                  Text(
                    signed(points[p]),
                    style: TextStyle(
                      fontSize: 16,
                      color: points[p] > 0 ? KomColors.brass : null,
                    ),
                  ),
                SizedBox(
                  width: 72,
                  child: Text(
                    '${score < 0 ? '−${-score}' : score} Pkt.',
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
}
