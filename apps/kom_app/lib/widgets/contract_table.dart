import 'package:material_ui/material_ui.dart';
import 'package:schnapsen_core/schnapsen_core.dart' as core;

import '../card_table_controller.dart';
import '../contract_controller.dart';
import '../theme.dart';
import 'playing_card.dart';
import 'seat_view.dart';
import 'table_corner.dart';
import 'table_scaffold.dart';
import 'table_view.dart';

/// Was für [contract] zu tun ist, in einem Satz.
String contractHint(core.Contract contract, core.ContractSeats seats) {
  final quick =
      'in höchstens ${seats.pairs ? 'drei' : 'vier'} Stichen 66 Augen';
  return switch (contract) {
    core.Contract.normal =>
      'Als Erster 66 Augen, sonst zählt der letzte Stich.',
    core.Contract.bettler => 'Ohne Trumpf keinen einzigen Stich machen.',
    core.Contract.schnapser => 'Mit Trumpf $quick, ohne einen Stich abzugeben.',
    core.Contract.zehnergang =>
      'Ohne Trumpf alle Stiche machen. Der Zehner ist die höchste Karte, das '
          'Ass die niedrigste.',
    core.Contract.gang => 'Ohne Trumpf alle Stiche machen.',
    core.Contract.bauernschnapser => 'Mit Trumpf alle Stiche machen.',
    core.Contract.kontraschnapser =>
      'Ein Schnapser gegen den Rufer: Er spielt an, sein Trumpf gilt.',
    core.Contract.farbenringerl =>
      'Alle fünf Karten einer Farbe auf der Hand, die nicht Trumpf ist, und '
          'ohne Trumpf alle Stiche machen.',
    core.Contract.kontrabauernschnapser =>
      'Ein Bauernschnapser gegen den Rufer: Er spielt an, sein Trumpf gilt.',
    core.Contract.trumpfringerl =>
      'Alle fünf Trümpfe auf der Hand und alle Stiche machen.',
  };
}

/// Die Spielfläche einer Partie Schnapsen mit Ansagen.
class ContractTable extends StatelessWidget {
  const ContractTable({
    super.key,
    required this.game,
    required this.matchOverActions,
    this.nextRoundHint,
    this.banner,
  });

  final ContractController game;

  /// Tasten unter dem Endstand.
  final List<Widget> matchOverActions;

  /// Steht statt der Taste „Nächste Runde“, wenn jemand anderes sie startet.
  final String? nextRoundHint;

  /// Hinweis über dem Tisch, z. B. wenn die Verbindung weg ist.
  final Widget? banner;

  /// Die Ansagen sind vorbei, und die Runde läuft.
  bool get _playing =>
      game.board.step == core.ContractStep.discard ||
      game.board.step == core.ContractStep.play;

  String get _standing =>
      (game.pairs ? game.scores.take(2) : game.scores).join(' : ');

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: game,
    builder: (context, _) => TableScaffold(
      game: game,
      title: _playing
          ? '${game.board.contract.label}: ${game.nameOf(game.board.declarer)}'
          : 'Runde ${game.roundNumber}, Stand $_standing',
      banner: banner,
      table: TableView(
        // Neue Partie, neuer Tisch.
        key: ObjectKey(game),
        game: game,
        seatLook: _seat,
        apart: true,
        highlighted: game.winning?.id,
        corners: [
          _TrumpCorner(board: game.board),
          _CountCorner(game: game),
        ],
      ),
      panel: switch (game.stage) {
        TableStage.roundOver || TableStage.matchOver => TablePanel(
          child: _ResultPanel(game: game, matchOverActions: matchOverActions),
        ),
        _ when game.biddable.isNotEmpty => TablePanel(
          child: _BidPanel(game: game),
        ),
        _ => null,
      },
      scores: _ScoreTable(game: game, withRound: false),
      prompt: _prompt,
      actions: _actions(context),
    ),
  );

  List<Widget> _actions(BuildContext context) {
    void Function() thump(void Function() action) => () {
      thumpHaptic(context);
      action();
    };
    // Neben dem Hinweis statt auf der Tafel: Im Querformat müsste man dort
    // erst zur Taste scrollen.
    if (game.stage == TableStage.roundOver) {
      return [
        if (nextRoundHint == null)
          FilledButton(
            onPressed: game.nextRound,
            child: const Text('Nächste Runde'),
          ),
      ];
    }
    if (game.stage == TableStage.matchOver) return const [];
    final confirm = game.canConfirm ? thump(game.confirm) : null;
    switch (game.task) {
      case core.ContractStep.nameTrump:
        return [
          game.selected.isEmpty
              ? OutlinedButton(
                  onPressed: thump(game.turnUp),
                  child: const Text('Aufschlagen'),
                )
              : FilledButton(
                  onPressed: confirm,
                  child: Text('${suitName(game.selected.single.suit)} rufen'),
                ),
        ];
      case core.ContractStep.bid:
        return [
          FilledButton(
            onPressed: thump(game.bid),
            child: Text(game.chosen == null ? 'Weiter' : 'Ansagen'),
          ),
        ];
      case core.ContractStep.discard:
        return [FilledButton(onPressed: confirm, child: const Text('Ablegen'))];
      default:
        final meld = game.selectedMeld;
        return [
          FilledButton(
            onPressed: confirm,
            child: Text(meld > 0 ? '$meld ansagen' : 'Legen'),
          ),
        ];
    }
  }

  String get _prompt {
    if (game.stage == TableStage.roundOver) return nextRoundHint ?? '';
    switch (game.task) {
      case core.ContractStep.nameTrump:
        return game.selected.isEmpty
            ? 'Wähle eine Karte in der Trumpffarbe'
            : 'Diese Farbe wird Trumpf';
      case core.ContractStep.bid:
        if (game.chosen case final chosen?) {
          return '${chosen.label} für ${chosen.points} Punkte';
        }
        final contract = game.board.contract;
        if (contract != core.Contract.normal) {
          return '${game.nameOf(game.board.declarer)} sagt ${contract.label}';
        }
        return game.board.caller == ContractController.human
            ? 'Weiter heißt: normales Spiel'
            : 'Willst du etwas ansagen?';
      case core.ContractStep.discard:
        return 'Lege zwei Karten ab';
      case core.ContractStep.play:
        return _playPrompt;
      case core.ContractStep.done || null:
        break;
    }
    if (game.message case final message?) return message;
    if (game.board.sitsOut(ContractController.human)) return 'Du setzt aus';
    final p = game.active;
    if (p == null || p == ContractController.human) return '';
    return '${game.nameOf(p)} ist dran';
  }

  String get _playPrompt {
    if (game.selected.isNotEmpty) return 'Noch einmal tippen zum Legen';
    final board = game.board;
    if (board.trick.isEmpty) return 'Du spielst an';
    final led = board.trick.first.card.suit;
    final suit = suitName(led);
    final card = game.playableCards.first;
    final beats = board.contract.beats(
      card,
      game.winning!.cards.single,
      board.trump,
    );
    if (card.suit == led) return beats ? 'Stich mit $suit' : 'Bediene $suit';
    if (card.suit != board.trump) return 'Kein $suit: abwerfen';
    return beats ? 'Kein $suit: Du musst stechen' : 'Kein $suit: Trumpf legen';
  }

  SeatLook _seat(int player) {
    final name = game.nameOf(player);
    final board = game.board;
    final note = game.noteOf(player);
    final active = game.active == player;
    final plays = _playing && player == board.declarer;
    // Zu dritt halten die beiden Gegner des Alleinspielers zusammen.
    final partner = game.pairs
        ? board.seats.together(player, ContractController.human)
        : _playing && !plays && board.declarer != ContractController.human;
    final role = partner
        ? 'Partner'
        : game.pairs || _playing
        ? 'Gegner'
        : 'Mitspieler';
    final line = switch (board.step) {
      core.ContractStep.nameTrump || core.ContractStep.bid
          when !board.bids.containsKey(player) =>
        player == board.caller
            ? 'Rufer'
            : player == game.dealer
            ? 'gibt'
            : role,
      core.ContractStep.bid => board.bids[player]?.label ?? 'weiter',
      _ =>
        board.sitsOut(player)
            ? 'setzt aus'
            : plays && !(game.pairs && board.contract == core.Contract.normal)
            ? 'spielt allein'
            : role,
    };
    return SeatLook(
      name: name,
      line: note ?? line,
      spoken: [
        name,
        if (game.pairs && line != role) role,
        line,
        ?note,
        if (active) 'ist dran',
      ].join(', '),
      active: active,
      crown: plays,
      sash: partner
          ? const [KomColors.brass, KomColors.paper, KomColors.brass]
          : const [],
    );
  }
}

class _TrumpCorner extends StatelessWidget {
  const _TrumpCorner({required this.board});
  final core.ContractBoard board;

  @override
  Widget build(BuildContext context) {
    final suit = board.trump;
    return Semantics(
      label: suit == null ? 'Kein Trumpf' : 'Trumpf: ${suitName(suit)}',
      excludeSemantics: true,
      child: TableCorner(
        label: 'Trumpf',
        child: suit == null
            ? const Text(
                '–',
                textScaler: TextScaler.noScaling,
                style: TableCorner.numbers,
              )
            : SuitIcon(suit),
      ),
    );
  }
}

/// Augen oder Stiche der eigenen und der anderen Seite, je nachdem, was im
/// laufenden Spiel zählt.
class _CountCorner extends StatelessWidget {
  const _CountCorner({required this.game});
  final ContractController game;

  @override
  Widget build(BuildContext context) {
    final board = game.board;
    final eyes = board.contract.melds;
    String count(int side) {
      if (!eyes) return '${board.tricksOf(side)}';
      final waiting = board.waitingMeld(side);
      return waiting > 0 ? '($waiting)' : '${board.eyes(side)}';
    }

    final own = count(game.ownSide);
    final other = count(1 - game.ownSide);
    final label = eyes ? 'Augen' : 'Stiche';
    return Semantics(
      label: '$label: eigene Seite $own, Gegenseite $other',
      excludeSemantics: true,
      child: TableCorner(
        label: label,
        child: Text(
          '$own : $other',
          textScaler: TextScaler.noScaling,
          style: TableCorner.numbers,
        ),
      ),
    );
  }
}

/// Auswahl der möglichen Ansagen.
class _BidPanel extends StatelessWidget {
  const _BidPanel({required this.game});
  final ContractController game;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const PanelHeading('Ansagen'),
      const SizedBox(height: 10),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final c in game.biddable)
            ChoiceChip(
              label: Text('${c.label} ${c.points}'),
              selected: game.chosen == c,
              showCheckmark: false,
              onSelected: (_) {
                tickHaptic(context);
                game.choose(c);
              },
            ),
        ],
      ),
      const SizedBox(height: 10),
      Text(
        switch (game.chosen) {
          final chosen? => contractHint(chosen, game.board.seats),
          null => 'Tippe ein Spiel an oder sag weiter.',
        },
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16),
      ),
    ],
  );
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({required this.game, required this.matchOverActions});

  final ContractController game;
  final List<Widget> matchOverActions;

  static const _text = TextStyle(fontSize: 16);

  @override
  Widget build(BuildContext context) {
    final over = game.stage == TableStage.matchOver;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(over ? _matchWinners : _outcome),
        if (over) ...[
          const SizedBox(height: 6),
          Text(_outcome, textAlign: TextAlign.center, style: _text),
        ],
        if (_eyes case final eyes?) ...[
          const SizedBox(height: 6),
          Text(eyes, textAlign: TextAlign.center, style: _text),
        ],
        const SizedBox(height: 10),
        _ScoreTable(game: game, withRound: true),
        if (over) ...[
          const SizedBox(height: 10),
          Text(_bummerl, textAlign: TextAlign.center, style: _text),
        ],
        if (over) ...[
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: matchOverActions,
          ),
        ],
      ],
    );
  }

  /// „Resi schafft den Bettler nicht“.
  String get _outcome {
    final board = game.board;
    final what = switch (board.contract) {
      core.Contract.normal => 'das normale Spiel',
      core.Contract.farbenringerl ||
      core.Contract.trumpfringerl => 'das ${board.contract.label}',
      _ => 'den ${board.contract.label}',
    };
    final verb = board.declarer == ContractController.human
        ? 'schaffst'
        : 'schafft';
    final not = board.result!.declarerWon ? '' : ' nicht';
    return '${game.nameOf(board.declarer)} $verb $what$not';
  }

  String? get _eyes {
    final board = game.board;
    if (!board.contract.melds) return null;
    final own = game.ownSide;
    final eyes = game.pairs
        ? 'Ihr habt ${board.eyes(own)} Augen, die Gegner ${board.eyes(1 - own)}'
        : '${board.eyes(0)} Augen allein, ${board.eyes(1)} bei den Gegnern';
    return board.result!.lastTrick ? '$eyes, letzter Stich zählt' : eyes;
  }

  List<int> get _winners {
    final best = game.scores.reduce((a, b) => a > b ? a : b);
    return [
      for (final (p, score) in game.scores.indexed)
        if (score == best) p,
    ];
  }

  String get _matchWinners {
    final winners = _winners;
    if (winners.length > 1) {
      final names = [
        for (final p in winners)
          p == ContractController.human ? 'du' : game.nameOf(p),
      ];
      final verb = winners.contains(ContractController.human)
          ? 'gewinnt'
          : 'gewinnen';
      final text = '${names.reversed.join(' und ')} $verb die Partie';
      return text[0].toUpperCase() + text.substring(1);
    }
    return winners.single == ContractController.human
        ? 'Du gewinnst die Partie'
        : '${game.nameOf(winners.single)} gewinnt die Partie';
  }

  String get _bummerl {
    final losers = [
      for (var p = 0; p < game.scores.length; p++)
        if (!_winners.contains(p)) p,
    ];
    String names(Iterable<int> players) => [
      for (final p in players)
        p == ContractController.human ? 'dich' : game.nameOf(p),
    ].join(' und ');
    final one = losers.where((p) => game.scores[p] > 0);
    final two = losers.where((p) => game.scores[p] == 0);
    return [
      if (one.isNotEmpty) 'Ein Bummerl für ${names(one)}',
      if (two.isNotEmpty) 'Schneider! Zwei Bummerl für ${names(two)}',
    ].join('. ');
  }
}

/// Alle Spieler oder Paare mit Punkten, nach einer Runde auch mit dem Zuwachs.
class _ScoreTable extends StatelessWidget {
  const _ScoreTable({required this.game, required this.withRound});

  final ContractController game;
  final bool withRound;

  @override
  Widget build(BuildContext context) {
    final board = game.board;
    final result = withRound ? board.result : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (p, score) in game.scores.take(game.pairs ? 2 : 3).indexed)
          Container(
            decoration: BoxDecoration(
              color: p == ContractController.human
                  ? KomColors.brass.withValues(alpha: 0.18)
                  : null,
              borderRadius: BorderRadius.circular(6),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    game.pairs
                        ? '${game.nameOf(p)} und ${game.nameOf(p + 2)}'
                        : game.nameOf(p),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (result != null &&
                    board.withDeclarer(p) == result.declarerWon)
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
                    '$score Pkt.',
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
