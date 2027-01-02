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
  core.TarockContract.piccolo => tr(
    'Du spielst allein, spielst selbst aus und machst genau einen Stich. Alle '
        'müssen stechen, wenn sie können. Der Talon bleibt liegen.',
    'You play alone, lead to the first trick yourself and take exactly one '
        'trick. Everyone has to beat the trick if they can. The talon is not '
        'used.',
  ),
  core.TarockContract.bettler => tr(
    'Du spielst allein, spielst selbst aus und machst keinen einzigen Stich. '
        'Alle müssen stechen, wenn sie können. Der Talon bleibt liegen.',
    'You play alone, lead to the first trick yourself and take not a single '
        'trick. Everyone has to beat the trick if they can. The talon is not '
        'used.',
  ),
  core.TarockContract.farbensolo => tr(
    'Du spielst allein und ohne Talon. Tarock sticht die Farben nicht, und '
        'man spielt es erst an, wenn man nichts anderes mehr hat. Wer die '
        'Farbe nicht hat, muss trotzdem Tarock zugeben.',
    'You play alone and without the talon. Tarocks do not beat the suits, and '
        'you may only lead them when you have nothing else. Whoever is out of '
        'the suit still has to play a tarock.',
  ),
  core.TarockContract.piccoloOuvert => tr(
    'Ein Piccolo, bei dem alle ihre Karten auflegen, sobald die erste Karte '
        'zum zweiten Stich liegt.',
    'A Piccolo in which everyone lays their cards open as soon as the first '
        'card of the second trick is played.',
  ),
  core.TarockContract.bettlerOuvert => tr(
    'Ein Bettler, bei dem alle ihre Karten auflegen, sobald die erste Karte '
        'zum zweiten Stich liegt.',
    'A Bettler in which everyone lays their cards open as soon as the first '
        'card of the second trick is played.',
  ),
  core.TarockContract.solorufer => tr(
    'Ein Rufer ohne Talon. Er gehört den Gegnern, außer der gerufene König '
        'liegt darin.',
    'A Rufer without the talon. It belongs to the opponents unless the '
        'called king is in it.',
  ),
  core.TarockContract.besserrufer => tr(
    'Ein Rufer, bei dem du vor dem ersten Stich mindestens einen Vogel '
        'ansagst. Der zählt dann doppelt. Dafür brauchst du einen auf der '
        'Hand: Pagat, Uhu, Kakadu oder Quapil (I bis IIII).',
    'A Rufer in which you announce at least one bird before the first trick. '
        'It then counts double. You need one in your hand for that: Pagat, '
        'Uhu, Kakadu or Quapil (I to IIII).',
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

/// Was [contract] wert ist, kurz.
String tarockWorth(core.TarockContract contract) =>
    contract == core.TarockContract.besserrufer
    ? tr('${contract.value} + Vogel', '${contract.value} + bird')
    : '${contract.value}';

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

  /// Einer spielt allein oder mit Partner gegen die anderen.
  bool get _hasDeclarer => _board.contract?.hasDeclarer ?? false;

  /// „Rufer: Resi und Poldi“.
  String get _running {
    final declarer = _board.declarer!;
    final who = _hasDeclarer
        ? ': ${namesOf(game, [declarer, ?_board.partner])}'
        : '';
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
      banner: _banner,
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
          if (_decided && _board.contract!.goal != null)
            _TricksCorner(
              _board.tricksOf(_board.declarer!),
              goal: _board.contract!.goal,
              own: _board.declarer == game.human && !game.watching,
            )
          else if (_decided && !game.watching)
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

  Widget? get _banner {
    final running = _decided && !game.isRoundOver;
    final parts = [
      ?banner,
      if (running && _board.claims.isNotEmpty) _ClaimsLine(game: game),
      if (running && _board.contract!.open) _OpenHands(game: game),
    ];
    return parts.length < 2
        ? parts.firstOrNull
        : Column(mainAxisSize: MainAxisSize.min, children: parts);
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
      core.TarockStep.announce when game.task != null => TablePanel(
        maxWidth: wide,
        child: _SayPanel(game: game),
      ),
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
      core.TarockStep.announce => [
        button(
          game.chosenSays.isEmpty && !_board.needsBird
              ? tr('Weiter', 'Pass')
              : tr('Ansagen', 'Announce'),
          game.canAnnounce,
          game.announce,
        ),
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
      core.TarockStep.announce =>
        game.chosenSays.isNotEmpty
            ? game.chosenSays.map(tarockSayName).join(', ')
            : _board.needsBird
            ? tr('Sag einen Vogel an', 'Announce a bird')
            : tr(
                'Willst du etwas ansagen?',
                'Do you want to announce anything?',
              ),
      core.TarockStep.play => _playPrompt,
      _ => waitingPrompt,
    };
  }

  String get _bidPrompt {
    if (game.chosenContract case final chosen?) {
      if (chosen == core.TarockContract.besserrufer) {
        return '${chosen.label}: ${tarockWorth(chosen)}';
      }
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
    final due = game.playableCards.singleOrNull;
    if (_board.reserved[due] == _board.tricks.length) {
      final name = cardName(due!);
      return tr(
        'Angesagt: $name gehört in diesen Stich',
        'Announced: $name belongs in this trick',
      );
    }
    final led = game.led?.suit;
    if (led == null) return tr('Du spielst an', 'You lead');
    final playable = game.playableCards;
    final suit = playable.first.suit;
    bool same(core.TarockCard c) => c.suit == suit;
    // In den negativen Spielen fehlt in der Auswahl, was nicht sticht.
    final best = game.winning!.cards.single;
    final mustBeat =
        _board.contract!.negative &&
        playable.length < game.hand.where(same).length &&
        playable.every((c) => core.tarockBeats(c, best));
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
    final declares = _decided && _hasDeclarer && player == _board.declarer;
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
    } else if (_board.step == core.TarockStep.announce &&
        _board.said[player] != null) {
      final says = _board.said[player]!;
      line = switch (says.length) {
        0 => tr('weiter', 'pass'),
        1 => tarockSayName(says.single),
        final n => tr('$n Ansagen', '$n announced'),
      };
    } else if (declares) {
      // „Piccolo ouvert“ wäre hier zu breit, es steht schon im Titel.
      line = _board.contract!.label.split(' ').first;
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
  const _TricksCorner(this.tricks, {this.goal, this.own = true});
  final int tricks;

  /// So viele braucht der Spieler genau, wenn es um die Stiche geht.
  final int? goal;

  /// Ob es die eigenen Stiche sind, sonst sind es die des Spielers.
  final bool own;

  @override
  Widget build(BuildContext context) {
    final text = (goal ?? 0) == 0 ? '$tricks' : '$tricks / $goal';
    return Semantics(
      label: [
        own
            ? tr('Deine Stiche: $tricks', 'Your tricks: $tricks')
            : tr("Stiche des Spielers: $tricks", "Declarer's tricks: $tricks"),
        if (goal case final goal?)
          goal == 0
              ? tr('erlaubt ist keiner', 'none allowed')
              : tr('genau $goal', 'exactly $goal'),
      ].join(', '),
      excludeSemantics: true,
      child: TableCorner(
        label: own ? tr('Stiche', 'Tricks') : tr('Spieler', 'Declarer'),
        child: Text(
          text,
          textScaler: TextScaler.noScaling,
          style: TableCorner.numbers,
        ),
      ),
    );
  }
}

/// Die offenen Hände der anderen bei einem Spiel ouvert. Der Platz ist von
/// Anfang an da, damit der Tisch beim Auflegen nicht springt.
class _OpenHands extends StatelessWidget {
  const _OpenHands({required this.game});
  final TarockController game;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    // In der Reihenfolge, in der gespielt wird.
    final players = [
      for (var p = game.watching ? 0 : 1; p < core.tarockPlayers; p++) p,
    ];
    final flat = screen.height < 500;
    final line = screen.shortestSide < 600 ? 25.0 : 34.0;
    final open = game.board.open;
    final rows = [
      if (open != null)
        for (final p in players)
          SizedBox(height: line, child: _hand(p, open[p], line * 0.72)),
    ];
    return Container(
      height: (flat ? 1 : players.length) * line + 8,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: KomColors.paper.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(8),
      ),
      child: open == null
          ? Center(
              child: Text(
                tr(
                  'Ab dem zweiten Stich liegen hier alle Karten offen',
                  'From the second trick on, all cards lie open here',
                ),
                textAlign: TextAlign.center,
                maxLines: flat ? 1 : 2,
                style: const TextStyle(fontSize: 16, color: KomColors.ink),
              ),
            )
          : flat
          ? Row(
              spacing: 14,
              children: [for (final row in rows) Expanded(child: row)],
            )
          : Column(children: rows),
    );
  }

  /// Wie in der Ecke der Karte; dort hat der Sküs nur ein Zeichen.
  static String _short(core.TarockCard card) =>
      card.isSkues ? 'Sküs' : card.label;

  Widget _hand(int player, List<core.TarockCard> cards, double size) {
    final name = game.nameOf(player);
    final style = TextStyle(
      fontSize: size,
      height: 1.1,
      fontWeight: FontWeight.w700,
      color: KomColors.ink,
    );
    return Semantics(
      label: tr(
        'Hand von $name: ${cards.map(cardName).join(', ')}',
        "$name's hand: ${cards.map(cardName).join(', ')}",
      ),
      excludeSemantics: true,
      child: Row(
        children: [
          SizedBox(
            width: size * 3.1,
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style.copyWith(
                fontSize: size * 0.8,
                fontWeight: player == game.board.declarer
                    ? FontWeight.w800
                    : FontWeight.w400,
              ),
            ),
          ),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final suit in {for (final c in cards) c.suit}) ...[
                    if (suit != core.Suit.none) ...[
                      SuitIcon(suit, size: size),
                      SizedBox(width: size * 0.18),
                    ],
                    Text(
                      [
                        for (final c in cards)
                          if (c.suit == suit) _short(c),
                      ].join(' '),
                      textScaler: TextScaler.noScaling,
                      style: suit == core.Suit.none
                          ? style.copyWith(color: KomColors.tarock)
                          : style,
                    ),
                    SizedBox(width: size * 0.6),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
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
              label: Text('${contract.label} ${tarockWorth(contract)}'),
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

/// Was angesagt und kontriert ist, in einer Zeile über dem Tisch.
class _ClaimsLine extends StatelessWidget {
  const _ClaimsLine({required this.game});
  final TarockController game;

  @override
  Widget build(BuildContext context) {
    final claims = game.board.claims;
    final text = [
      for (final c in claims)
        [
          c.bonus?.label ?? tr('Spiel', 'Game'),
          if (c.level > 0) '×${1 << c.level}',
          if (c.bonus != null) '(${game.nameOf(c.player)})',
        ].join(' '),
    ].join(' · ');
    final large = MediaQuery.sizeOf(context).shortestSide >= 600;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: KomColors.paper.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        tr('Angesagt: $text', 'Announced: $text'),
        textAlign: TextAlign.center,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: large ? 19 : 15,
          height: 1.2,
          fontWeight: FontWeight.w700,
          color: KomColors.ink,
        ),
      ),
    );
  }
}

/// Auswahl der Ansagen vor dem ersten Stich.
class _SayPanel extends StatelessWidget {
  const _SayPanel({required this.game});
  final TarockController game;

  @override
  Widget build(BuildContext context) {
    final contract = game.board.contract!;
    final says = game.sayable;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final say in says)
              ChoiceChip(
                label: Text('${tarockSayName(say)} ${_worth(say, contract)}'),
                selected: game.chosenSays.contains(say),
                showCheckmark: false,
                onSelected: (_) {
                  tickHaptic(context);
                  game.toggleSay(say);
                },
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          _hint(says),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16),
        ),
      ],
    );
  }

  /// Bei einer Prämie ihr Wert, beim Spiel das Vielfache.
  static String _worth(
    core.TarockSay say,
    core.TarockContract contract,
  ) => switch (say.bonus) {
    null => '×${1 << say.level}',
    final bonus =>
      '${core.TarockBonusResult(bonus, forDeclarer: true, announced: true, level: say.level).value(contract)}',
  };

  String _hint(List<core.TarockSay> says) {
    if (game.board.needsBird) {
      return tr(
        'Beim Besserrufer sagst du mindestens einen Vogel an.',
        'In a Besserrufer you announce at least one bird.',
      );
    }
    if (game.board.contract!.bonuses.isEmpty) {
      return tr('Kontra verdoppelt das Spiel.', 'A Kontra doubles the game.');
    }
    if (!says.any((s) => s.level == 0) &&
        game.board.attacks(game.human) == null) {
      return tr(
        'Kontra verdoppelt. Damit wissen alle, dass du ein Gegner bist, und du '
            'kannst dazu auch Prämien ansagen.',
        'A Kontra doubles. It shows everyone that you are an opponent, and you '
            'can then announce bonuses as well.',
      );
    }
    return tr(
          'Angesagte Prämien zählen doppelt, aber für die anderen, wenn sie '
              'nicht gelingen.',
          'Announced bonuses count double, but for the others if they fail.',
        ) +
        (game.board.attacks(game.human) == null
            ? tr(
                ' Mit einer Ansage wissen alle, zu wem du gehörst.',
                ' Announcing shows everyone which side you are on.',
              )
            : '');
  }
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
          detail: _result.contract.hasDeclarer ? null : _cardPoints,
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
    final sides = _result.contract.hasDeclarer;
    final players = sides
        ? _side(true)
        : [
            for (final (p, n) in _result.points.indexed)
              if (n < 0) p,
          ];
    final won = sides && _result.won;
    final german = switch (_result.contract) {
      core.TarockContract.trischaken ||
      core.TarockContract.farbensolo => 'das $what',
      _ => 'den $what',
    };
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
    final who = own && sides ? tr('Ihr', 'You both') : namesOf(game, players);
    final verb = own
        ? (won ? 'gewinnt' : 'verliert')
        : (won ? 'gewinnen' : 'verlieren');
    return tr('$who $verb $german', '$who ${won ? 'win' : 'lose'} the $what');
  }

  List<String> get _details {
    if (!_result.contract.hasDeclarer) return const [];
    if (_result.contract.goal case final goal?) {
      final tricks = _result.tricks;
      final made = switch (tricks) {
        0 => tr('Kein Stich', 'No trick'),
        1 => tr('Ein Stich', 'One trick'),
        _ => tr('$tricks Stiche', '$tricks tricks'),
      };
      return [
        _result.won
            ? made
            : goal == 0
            ? tr('$made, erlaubt war keiner', '$made, none was allowed')
            : tr('$made statt genau einem', '$made instead of exactly one'),
        ?_raised,
      ];
    }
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
      ?_raised,
      for (final declarer in const [true, false])
        if (_bonuses(declarer) case final text when text.isNotEmpty)
          '${_for(declarer)}: $text',
    ];
  }

  /// „Kontra: Spiel ×2“.
  String? get _raised {
    final level = _result.level;
    if (level == 0) return null;
    return '${tarockRaises[level - 1]}: ${tr('Spiel', 'Game')} ×${1 << level}';
  }

  /// Angesagtes trägt ein Rufzeichen: „Pagat! +2“.
  String _bonuses(bool declarer) => [
    for (final b in _result.bonuses)
      if (b.forDeclarer == declarer)
        '${b.bonus.label}${b.announced ? '!' : ''} '
            '+${b.value(_result.contract)}',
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
