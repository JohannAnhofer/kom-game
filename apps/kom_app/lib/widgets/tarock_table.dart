import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';
import 'package:tarock_core/tarock_core.dart' as core;

import '../card_table_controller.dart';
import '../tarock_controller.dart';
import '../theme.dart';
import 'game_table.dart';
import 'player_scores.dart';
import 'playing_card.dart';
import 'seat_view.dart';
import 'table_corner.dart';
import 'table_scaffold.dart';
import 'table_view.dart';
import 'tarock_card_sheet.dart';
import 'tarock_log.dart';

/// Was für [contract] zu tun ist.
String tarockHint(core.TarockContract contract) => switch (contract) {
  core.TarockContract.rufer => tr(
    'Du rufst einen König und spielst mit dem, der ihn hat. Wer das ist, '
        'zeigt sich erst, wenn der König fällt. Dazu nimmst du eine Hälfte '
        'des Talons.',
    'You call a king and play with whoever holds it. Nobody knows who that '
        'is until the king is played. You also take one half of the talon.',
  ),
  core.TarockContract.trischaken => tr(
    'Jeder spielt für sich und will möglichst wenig Punkte. Wer die meisten '
        'hat, zahlt jedem einen Punkt, als Vorhand zwei. Mit mehr als der '
        'Hälfte zahlt man doppelt. Hat jemand keinen Stich, bekommt nur der '
        'etwas, und zwar dreimal so viel.',
    'Everyone plays alone and wants as few points as possible. Whoever has '
        'the most pays one point to each, forehand pays two. With more than '
        'half of the points you pay double. If someone takes no trick, only '
        'they get paid, and three times as much.',
  ),
  core.TarockContract.sechserdreier => tr(
    'Du spielst allein, nimmst den ganzen Talon und legst sechs Karten ab. '
        'Verlierst du, zahlst du das Doppelte.',
    'You play alone, take the whole talon and put six cards away. If you '
        'lose, you pay double.',
  ),
  core.TarockContract.solorufer => tr(
    'Ein Rufer ohne Talon. Er gehört den Gegnern, außer der gerufene König '
        'liegt darin.',
    'A Rufer without the talon. It belongs to the opponents unless the '
        'called king is in it.',
  ),
  core.TarockContract.dreier => tr(
    'Du spielst allein und nimmst eine Hälfte des Talons.',
    'You play alone and take one half of the talon.',
  ),
  core.TarockContract.solodreier => tr(
    'Du spielst allein und ohne Talon. Er gehört den Gegnern.',
    'You play alone and without the talon. It belongs to the opponents.',
  ),
};

/// Die Spielfläche einer Partie Königrufen.
class TarockTable extends GameTable<TarockController> {
  const TarockTable({
    super.key,
    required super.game,
    required super.matchOverActions,
    super.nextRoundHint,
    super.banner,
  });

  core.TarockBoard get _board => game.board;

  /// Das Spiel steht fest.
  bool get _decided => _board.step != core.TarockStep.bid;

  /// „Rufer: Resi und Poldi“.
  String get _running {
    final declarer = _board.declarer!;
    final who = _board.negative
        ? ''
        : ': ${namesOf(game, [declarer, ?_board.partner])}';
    return '${_board.contract!.label}$who';
  }

  @override
  Widget buildTable(BuildContext context) {
    prepareTarockCards(MediaQuery.devicePixelRatioOf(context));
    return TableScaffold(
      game: game,
      title: _decided
          ? _running
          : tr(
              'Runde ${game.roundNumber} von ${game.rules.rounds}',
              'Round ${game.roundNumber} of ${game.rules.rounds}',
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
          if (_board.called case final suit?)
            _KingCorner(suit)
          else
            const SizedBox.shrink(),
          if (_decided && !game.watching)
            _TricksCorner(_board.tricksOf(game.human)),
        ],
      ),
      panel: _panel,
      scores: PlayerScores(game: game, scores: game.scores),
      prompt: _prompt,
      actions: _actions(context),
      onInspect: (card) => showTarockCard(context, card as core.TarockCard),
      onLog: () => showTarockLog(context, game),
    );
  }

  Widget? get _panel {
    if (game.isRoundOver) {
      return TablePanel(
        child: _ResultPanel(game: game, matchOverActions: matchOverActions),
      );
    }
    // Damit im Querformat alle Spiele in einer Reihe Platz haben.
    const wide = 700.0;
    return switch (_board.step) {
      core.TarockStep.bid when game.task != null => TablePanel(
        maxWidth: wide,
        child: _BidPanel(game: game),
      ),
      core.TarockStep.callKing when game.task != null => TablePanel(
        child: _KingPanel(game: game),
      ),
      core.TarockStep.takeTalon || core.TarockStep.discard
          when _board.talon.isNotEmpty =>
        TablePanel(child: _TalonPanel(game: game)),
      _ => null,
    };
  }

  List<Widget> _actions(BuildContext context) {
    if (game.isRoundOver) {
      return roundOverActions(onLog: () => showTarockLog(context, game));
    }
    const narrow = EdgeInsets.symmetric(horizontal: 12);
    Widget button(String text, bool enabled, VoidCallback action) =>
        FilledButton(
          // Neben „Aufgeben“ ist auf schmalen Handys kaum Platz.
          style: game.canGiveUp
              ? FilledButton.styleFrom(padding: narrow)
              : null,
          onPressed: enabled ? thump(context, action) : null,
          child: Text(text),
        );
    return switch (game.task) {
      core.TarockStep.bid => [
        if (game.chosenContract == null && game.canPass)
          button(tr('Weiter', 'Pass'), true, game.bid)
        else
          button(tr('Ansagen', 'Bid'), game.chosenContract != null, game.bid),
      ],
      core.TarockStep.callKing => [
        button(tr('Rufen', 'Call'), game.chosenKing != null, game.callKing),
      ],
      core.TarockStep.takeTalon => [
        if (game.canGiveUp) ...[
          OutlinedButton(
            style: OutlinedButton.styleFrom(padding: narrow),
            onPressed: thump(context, game.giveUp),
            child: Text(tr('Aufgeben', 'Give up')),
          ),
          const SizedBox(width: 6),
        ],
        button(tr('Nehmen', 'Take'), game.chosenHalf != null, game.takeHalf),
      ],
      core.TarockStep.discard => [
        button(tr('Verlegen', 'Discard'), game.canDiscard, game.discard),
      ],
      _ => [
        if (_board.step == core.TarockStep.play && !game.watching)
          playButton(context, game.selected.isEmpty ? null : game.playSelected),
      ],
    };
  }

  String get _prompt {
    if (game.stage == TableStage.roundOver) return nextRoundHint ?? '';
    return switch (game.task) {
      core.TarockStep.bid => _bidPrompt,
      core.TarockStep.callKing => switch (game.chosenKing) {
        final suit? => cardName(core.tarockCard(suit, 8)),
        null => tr('Welchen König rufst du?', 'Which king do you call?'),
      },
      core.TarockStep.takeTalon =>
        game.canGiveUp
            ? tr('Was tust du?', 'What now?')
            : tr('Welche Hälfte nimmst du?', 'Which half do you take?'),
      core.TarockStep.discard => switch (game.discardsLeft) {
        0 when game.canDiscard => tr(
          'Diese Karten verlegen?',
          'Discard these cards?',
        ),
        0 => tr(
          'Zuerst müssen alle Farbkarten weg',
          'All suit cards have to go first',
        ),
        1 => tr('Verlege noch eine Karte', 'Discard one more card'),
        final n => tr('Verlege noch $n Karten', 'Discard $n more cards'),
      },
      core.TarockStep.play => _playPrompt,
      _ => waitingPrompt,
    };
  }

  String get _bidPrompt {
    if (game.chosenContract case final chosen?) {
      return chosen.value == 1
          ? tr('${chosen.label} für 1 Punkt', '${chosen.label} for 1 point')
          : tr(
              '${chosen.label} für ${chosen.value} Punkte',
              '${chosen.label} for ${chosen.value} points',
            );
    }
    if (_board.contract case final contract?) {
      return '${game.nameOf(_board.declarer!)}: ${contract.label}';
    }
    return game.canPass
        ? tr('Willst du etwas ansagen?', 'Do you want to bid?')
        : tr('Alle passen: Wähle ein Spiel', 'Everyone passes: choose a game');
  }

  String get _playPrompt {
    if (game.selected.isNotEmpty) return tapAgainPrompt;
    final led = game.led?.suit;
    if (led == null) return tr('Du spielst an', 'You lead');
    final playable = game.playableCards;
    final suit = playable.first.suit;
    bool same(core.TarockCard c) => c.suit == suit;
    // Beim Trischaken fehlt in der Auswahl, was nicht sticht.
    final mustBeat =
        _board.negative && playable.length < game.hand.where(same).length;
    final beat = mustBeat ? tr(' und stich', ' and beat it') : '';
    if (suit == led) {
      return led == core.Suit.none
          ? tr('Bediene Tarock$beat', 'Follow with a tarock$beat')
          : tr(
              'Bediene ${suitName(led)}$beat',
              'Follow suit: ${suitName(led).toLowerCase()}$beat',
            );
    }
    if (led == core.Suit.none) {
      return tr('Kein Tarock: abwerfen', 'No tarocks: discard');
    }
    final name = suitName(led);
    return playable.every((c) => c.isTarock)
        ? tr(
            'Kein $name: Tarock spielen',
            'No ${name.toLowerCase()}: play a tarock',
          )
        : tr('Kein $name: abwerfen', 'No ${name.toLowerCase()}: discard');
  }

  SeatLook _seat(int player) {
    final name = game.nameOf(player);
    final note = game.noteOf(player);
    final active = game.active == player;
    final declares = _decided && !_board.negative && player == _board.declarer;
    final friend = game.isFriend(player) ?? false;
    final tricks = _board.tricksOf(player);
    final String line;
    if (!_decided) {
      line = _board.passed.contains(player)
          ? tr('weiter', 'pass')
          : switch (_board.bids[player]) {
              final bid? => bid.label,
              null when player == _board.forehand => tr('Vorhand', 'forehand'),
              null when player == game.dealer => tr('gibt', 'dealer'),
              null => '',
            };
    } else if (declares) {
      line = _board.contract!.label;
    } else {
      line = switch (game.isFriend(player)) {
        true => tr('Partner', 'partner'),
        false => tr('Gegner', 'opponent'),
        null when game.watching && player == _board.partner => tr(
          'Partner',
          'partner',
        ),
        // Wer wohin gehört, ist noch geheim.
        null => switch (tricks) {
          0 => tr('kein Stich', 'no tricks'),
          1 => tr('1 Stich', '1 trick'),
          _ => tr('$tricks Stiche', '$tricks tricks'),
        },
      };
    }
    return SeatLook(
      name: name,
      line: note ?? line,
      spoken: [
        name,
        if (line.isNotEmpty) line,
        if (declares && friend) tr('Partner', 'partner'),
        ?note,
        if (active) tr('ist dran', 'to play'),
      ].join(', '),
      active: active,
      crown: declares,
      sash: friend
          ? const [KomColors.brass, KomColors.paper, KomColors.brass]
          : const [],
    );
  }
}

/// Der gerufene König.
class _KingCorner extends StatelessWidget {
  const _KingCorner(this.suit);
  final core.Suit suit;

  @override
  Widget build(BuildContext context) {
    final king = cardName(core.tarockCard(suit, 8));
    return Semantics(
      label: tr('Gerufen: $king', 'Called: $king'),
      excludeSemantics: true,
      child: TableCorner(label: tr('Gerufen', 'Called'), child: SuitIcon(suit)),
    );
  }
}

class _TricksCorner extends StatelessWidget {
  const _TricksCorner(this.tricks);
  final int tricks;

  @override
  Widget build(BuildContext context) => Semantics(
    label: tr('Deine Stiche: $tricks', 'Your tricks: $tricks'),
    excludeSemantics: true,
    child: TableCorner(
      label: tr('Stiche', 'Tricks'),
      child: Text(
        '$tricks',
        textScaler: TextScaler.noScaling,
        style: TableCorner.numbers,
      ),
    ),
  );
}

/// Auswahl der möglichen Spiele.
class _BidPanel extends StatelessWidget {
  const _BidPanel({required this.game});
  final TarockController game;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final contract in game.biddable)
            ChoiceChip(
              label: Text('${contract.label} ${contract.value}'),
              selected: game.chosenContract == contract,
              showCheckmark: false,
              onSelected: (_) {
                tickHaptic(context);
                game.chooseContract(contract);
              },
            ),
        ],
      ),
      const SizedBox(height: 10),
      Text(
        switch (game.chosenContract) {
          final chosen? => tarockHint(chosen),
          null when game.canPass => tr(
            'Tippe ein Spiel an oder sag „Weiter“.',
            'Tap a game or pass.',
          ),
          null => tr('Tippe ein Spiel an.', 'Tap a game.'),
        },
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16),
      ),
    ],
  );
}

/// Die vier Könige zum Rufen.
class _KingPanel extends StatelessWidget {
  const _KingPanel({required this.game});
  final TarockController game;

  @override
  Widget build(BuildContext context) {
    final kings = [
      for (final suit in const [
        core.Suit.spades,
        core.Suit.hearts,
        core.Suit.clubs,
        core.Suit.diamonds,
      ])
        core.tarockCard(suit, 8),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            for (final king in kings)
              _Choice(
                label: cardName(king),
                selected: game.chosenKing == king.suit,
                onTap: () => game.chooseKing(king.suit),
                child: PlayingCard(
                  card: king,
                  width: 50,
                  selected: game.chosenKing == king.suit,
                  dimmed: game.hand.contains(king),
                ),
              ),
          ],
        ),
        if (kings.any(game.hand.contains)) ...[
          const SizedBox(height: 10),
          Text(
            tr(
              'Die dunklen hast du selbst. Damit spielst du allein.',
              'You hold the dark ones yourself. With those you play alone.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15),
          ),
        ],
      ],
    );
  }
}

/// Die beiden offenen Hälften des Talons.
class _TalonPanel extends StatelessWidget {
  const _TalonPanel({required this.game});
  final TarockController game;

  @override
  Widget build(BuildContext context) {
    final taken = game.board.half;
    final chosen = taken ?? game.chosenHalf;
    final king = game.board.calledKing;
    final caption = switch (taken) {
      null when game.board.kingInTalon => tr(
        '${cardName(king!)} liegt im Talon',
        '${cardName(king)} is in the talon',
      ),
      null => 'Talon',
      _ => tr(
        '${game.does(game.board.declarer!, 'nimmst', 'nimmt')} diese Hälfte',
        '${game.does(game.board.declarer!, 'take', 'takes')} this half',
      ),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          caption,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            for (final half in const [0, 1])
              _Choice(
                label: game.board.halfOf(half).map(cardName).join(', '),
                selected: chosen == half,
                onTap: taken == null && game.task == core.TarockStep.takeTalon
                    ? () => game.chooseHalf(half)
                    : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      width: 2,
                      color: chosen == half
                          ? KomColors.brass
                          : KomColors.paper.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Opacity(
                    opacity: taken == null || taken == half ? 1 : 0.5,
                    child: OverlappingCards(
                      game.board.halfOf(half),
                      maxWidth: 100,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Etwas auf einer Tafel, das sich antippen lässt; ohne [onTap] nur zu sehen.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
  });
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    button: onTap != null,
    selected: selected,
    excludeSemantics: true,
    onTap: onTap,
    child: InkWell(
      excludeFromSemantics: true,
      borderRadius: BorderRadius.circular(8),
      onTap: onTap == null
          ? null
          : () {
              tickHaptic(context);
              onTap!();
            },
      child: child,
    ),
  );
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({required this.game, required this.matchOverActions});

  final TarockController game;
  final List<Widget> matchOverActions;

  core.TarockResult get _result => game.board.result!;
  static const _text = TextStyle(fontSize: 16);

  @override
  Widget build(BuildContext context) {
    final over = game.stage == TableStage.matchOver;
    final negative = _result.contract.negative;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(over ? winnersOf(game, game.scores) : _outcome),
        const SizedBox(height: 6),
        if (over) Text(_outcome, textAlign: TextAlign.center, style: _text),
        for (final line in _details)
          Text(line, textAlign: TextAlign.center, style: _text),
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
        PlayerScores(
          game: game,
          scores: game.scores,
          points: _result.points,
          detail: negative ? _cardPoints : null,
        ),
      ],
    );
  }

  String _cardPoints(int player) {
    if (game.board.tricksOf(player) == 0) {
      return tr('kein Stich', 'no tricks');
    }
    final points = core.tarockPoints(_result.thirds[player]);
    return tr('$points Augen', '$points in cards');
  }

  /// Wer auf einer Seite spielt: „Du“, „Ihr“ oder die Namen.
  List<int> _side(bool declarer) => [
    for (var p = 0; p < core.tarockPlayers; p++)
      if (_result.attacks(p) == declarer) p,
  ];

  /// „Ihr gewinnt den Rufer“.
  String get _outcome {
    final what = _result.contract.label;
    final negative = _result.contract.negative;
    final players = negative
        ? [
            for (final (p, n) in _result.points.indexed)
              if (n < 0) p,
          ]
        : _side(true);
    final won = !negative && _result.won;
    final german = negative ? 'das $what' : 'den $what';
    final own = players.contains(game.human);
    if (players.length == 1) {
      return game.does(
        players.single,
        won
            ? tr('gewinnst $german', 'win the $what')
            : tr('verlierst $german', 'lose the $what'),
        won
            ? tr('gewinnt $german', 'wins the $what')
            : tr('verliert $german', 'loses the $what'),
      );
    }
    final who = own && !negative
        ? tr('Ihr', 'You both')
        : namesOf(game, players);
    final verb = own
        ? (won ? 'gewinnt' : 'verliert')
        : (won ? 'gewinnen' : 'verlieren');
    return tr('$who $verb $german', '$who ${won ? 'win' : 'lose'} the $what');
  }

  List<String> get _details {
    if (_result.contract.negative) return const [];
    if (_result.gaveUp) {
      return [
        tr(
          'Aufgegeben, der gerufene König lag im Talon',
          'Given up, the called king was in the talon',
        ),
      ];
    }
    final side = core.tarockPoints(_result.sideThirds);
    return [
      tr('$side zu ${70 - side} Punkte', '$side to ${70 - side} points'),
      for (final declarer in const [true, false])
        if (_bonuses(declarer) case final text when text.isNotEmpty)
          '${_for(declarer)}: $text',
    ];
  }

  String _bonuses(bool declarer) => [
    for (final (bonus, side) in _result.bonuses)
      if (side == declarer)
        '${bonus.label} +'
            '${core.tarockBonusValue(bonus, _result.contract)}',
  ].join(', ');

  /// Für wen die Prämien einer Seite sind.
  String _for(bool declarer) {
    final players = _side(declarer);
    if (!players.contains(game.human)) {
      return declarer ? namesOf(game, players) : tr('Gegner', 'Opponents');
    }
    return players.length == 1 ? tr('Du', 'You') : tr('Ihr', 'Your side');
  }
}
