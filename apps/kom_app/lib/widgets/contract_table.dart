import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';
import 'package:schnapsen_core/schnapsen_core.dart' as core;

import '../card_table_controller.dart';
import '../contract_controller.dart';
import '../theme.dart';
import 'player_picture.dart';
import 'playing_card.dart';
import 'schnapsen_log.dart';
import 'schnapsen_parts.dart';
import 'seat_view.dart';
import 'table_corner.dart';
import 'table_scaffold.dart';
import 'table_view.dart';

/// Was für [contract] zu tun ist, in einem Satz.
String contractHint(core.Contract contract, core.ContractSeats seats) {
  final quick = seats.pairs
      ? tr(
          'mit einem Vierziger in einem Stich, mit einem Zwanziger in zwei, '
              'sonst in drei Stichen',
          'within one trick with a forty, within two with a twenty, '
              'otherwise within three tricks',
        )
      : tr(
          'mit einem Vierziger in zwei Stichen, mit einem Zwanziger in drei, '
              'sonst in vier Stichen',
          'within two tricks with a forty, within three with a twenty, '
              'otherwise within four tricks',
        );
  return switch (contract) {
    core.Contract.normal => tr(
      'Als Erster 66 Augen melden, sonst zählt der letzte Stich.',
      'Be the first to claim 66 card points, otherwise the last trick '
          'counts.',
    ),
    core.Contract.bettler => tr(
      'Ohne Trumpf keinen einzigen Stich machen. Alle gelegten Karten bleiben '
          'offen liegen.',
      'Without trumps, take not a single trick. All cards played stay '
          'face up.',
    ),
    core.Contract.schnapser => tr(
      'Mit Trumpf 66 Augen, ohne einen Stich abzugeben: $quick.',
      'With trumps, 66 card points without losing a trick: $quick.',
    ),
    core.Contract.zehnergang => tr(
      'Ohne Trumpf alle Stiche machen. Der Zehner ist die höchste Karte, das '
          'Ass die niedrigste.',
      'Without trumps, take all tricks. The ten is the highest card, the '
          'ace the lowest.',
    ),
    core.Contract.gang => tr(
      'Ohne Trumpf alle Stiche machen.',
      'Without trumps, take all tricks.',
    ),
    core.Contract.bauernschnapser => tr(
      'Mit Trumpf alle Stiche machen.',
      'With trumps, take all tricks.',
    ),
    core.Contract.kontraschnapser => tr(
      'Ein Schnapser gegen den Rufer: Er spielt an, sein Trumpf gilt.',
      'A Schnapser against the caller: the caller leads and their trumps '
          'apply.',
    ),
    core.Contract.farbenringerl => tr(
      'Alle fünf Karten einer Farbe auf der Hand, die nicht Trumpf ist, und '
          'ohne Trumpf alle Stiche machen.',
      'Hold all five cards of a suit that is not trumps, and take all '
          'tricks without trumps.',
    ),
    core.Contract.kontrabauernschnapser => tr(
      'Ein Bauernschnapser gegen den Rufer: Er spielt an, sein Trumpf gilt.',
      'A Bauernschnapser against the caller: the caller leads and their '
          'trumps apply.',
    ),
    core.Contract.trumpfringerl => tr(
      'Alle fünf Trümpfe auf der Hand und alle Stiche machen.',
      'Hold all five trumps and take all tricks.',
    ),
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
  bool get _playing => switch (game.board.step) {
    core.ContractStep.discard ||
    core.ContractStep.kontra ||
    core.ContractStep.play => true,
    _ => false,
  };

  /// Alle gelegten Karten bleiben offen liegen.
  bool get _open =>
      game.board.contract.open &&
      switch (game.board.step) {
        core.ContractStep.play || core.ContractStep.done => true,
        _ => false,
      };

  /// „Gang ×2: Resi“.
  String get _running {
    final board = game.board;
    final factor = board.factor > 1 ? ' ×${board.factor}' : '';
    return '${board.contract.label}$factor: ${game.nameOf(board.declarer)}';
  }

  String get _standing =>
      (game.pairs ? game.scores.take(2) : game.scores).join(' : ');

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: game,
    builder: (context, _) => TableScaffold(
      game: game,
      title: _playing
          ? _running
          : tr(
              'Runde ${game.roundNumber}, Stand $_standing',
              'Round ${game.roundNumber}, score $_standing',
            ),
      banner: banner,
      table: TableView(
        // Neue Partie, neuer Tisch.
        key: ObjectKey(game),
        game: game,
        seatLook: _seat,
        apart: true,
        laidOut: game.board.laidDown != null,
        rowLength: _open ? game.board.seats.handSize : null,
        settled: game.settled,
        highlighted: game.winning?.id,
        turnedUp: switch (game.board.turnedUp) {
          // Nach der Runde liegen dort die aufgelegten Karten.
          final card? when game.board.step != core.ContractStep.done => (
            player: game.board.caller,
            card: card,
          ),
          _ => null,
        },
        corners: [
          _TrumpCorner(board: game.board),
          // Im offenen Spiel liegt schon alles auf dem Tisch.
          if (!_open)
            TricksCorner(
              closed: game.watching,
              own: game.board.taken[game.ownSide],
              other: game.board.taken[1 - game.ownSide],
              ownTitle: _alone(game.ownSide)
                  ? tr('Deine Stiche', 'Your tricks')
                  : tr('Eure Stiche', "Your side's tricks"),
              otherTitle: _alone(1 - game.ownSide)
                  ? tr(
                      'Erster Stich von ${game.nameOf(game.board.declarer)}',
                      "${game.nameOf(game.board.declarer)}'s first trick",
                    )
                  : tr('Erster Stich der Gegner', "The opponents' first trick"),
            ),
        ],
      ),
      panel: switch (game.stage) {
        TableStage.roundOver || TableStage.matchOver => TablePanel(
          child: _ResultPanel(game: game, matchOverActions: matchOverActions),
        ),
        _
            when game.raising ||
                game.task == core.ContractStep.bid &&
                    game.biddable.isNotEmpty =>
          TablePanel(
            // Damit im Querformat alles ohne Scrollen zu sehen ist.
            maxWidth: 560,
            child: _BidPanel(game: game),
          ),
        _ => null,
      },
      scores: _ScoreTable(game: game, withRound: false),
      prompt: _prompt,
      actions: _actions(context),
      onLog: () => showContractLog(context, game),
    ),
  );

  /// Ob auf [side] nur einer Stiche sammelt: der Alleinspieler zu dritt.
  bool _alone(int side) => side == 0 && !game.pairs;

  List<Widget> _actions(BuildContext context) {
    void Function() thump(void Function() action) => () {
      thumpHaptic(context);
      action();
    };
    final log = LogButton(onPressed: () => showContractLog(context, game));
    // Neben dem Hinweis statt auf der Tafel: Im Querformat müsste man dort
    // erst zur Taste scrollen.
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
    if (game.confirmingClaim) {
      return claimActions(
        game.selectedMeld,
        cancel: () => game.askToClaim(false),
        onlyMeld: thump(game.onlyMeld),
        claim: thump(game.claim),
      );
    }
    if (game.confirmingLayDown) {
      return confirmActions(
        tr('Aufgelegt', 'Laid down'),
        no: () => game.askToLayDown(false),
        yes: thump(game.layDown),
      );
    }
    final confirm = game.canConfirm ? thump(game.confirm) : null;
    switch (game.task) {
      case core.ContractStep.nameTrump:
        return [
          game.selected.isEmpty
              ? OutlinedButton(
                  onPressed: thump(game.turnUp),
                  child: Text(tr('Aufschlagen', 'Turn up')),
                )
              : FilledButton(
                  onPressed: confirm,
                  child: Text(
                    tr(
                      '${suitName(game.selected.single.suit)} rufen',
                      'Call ${suitName(game.selected.single.suit)}',
                    ),
                  ),
                ),
        ];
      case core.ContractStep.bid:
        return [
          FilledButton(
            onPressed: thump(game.bid),
            child: Text(
              game.chosen == null ? tr('Weiter', 'Pass') : tr('Ansagen', 'Bid'),
            ),
          ),
        ];
      case core.ContractStep.discard when game.raising:
        return [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: KomColors.paper),
            onPressed: () => game.askToRaise(false),
            child: Text(tr('Zurück', 'Back')),
          ),
          const SizedBox(width: 4),
          FilledButton(
            onPressed: game.chosen == null ? null : thump(game.bid),
            child: Text(tr('Erhöhen', 'Raise')),
          ),
        ];
      case core.ContractStep.discard:
        // Beide Tasten bleiben stehen, auch wenn schon Karten gewählt sind.
        // Schmal, damit daneben Platz für den Hinweis ist.
        const narrow = EdgeInsets.symmetric(horizontal: 12);
        return [
          if (game.canRaise) ...[
            OutlinedButton(
              style: OutlinedButton.styleFrom(padding: narrow),
              onPressed: () => game.askToRaise(true),
              child: Text(tr('Erhöhen', 'Raise')),
            ),
            const SizedBox(width: 6),
          ],
          FilledButton(
            style: game.canRaise
                ? FilledButton.styleFrom(padding: narrow)
                : null,
            onPressed: confirm,
            child: Text(tr('Ablegen', 'Discard')),
          ),
        ];
      case core.ContractStep.kontra:
        return [
          OutlinedButton(
            onPressed: () => game.kontra(said: false),
            child: Text(tr('Weiter', 'Pass')),
          ),
          const SizedBox(width: 6),
          FilledButton(
            onPressed: thump(() => game.kontra(said: true)),
            child: Text(
              game.board.factor == 1
                  ? tr('Kontra', 'Double')
                  : tr('Re', 'Redouble'),
            ),
          ),
        ];
      default:
        final meld = game.selectedMeld;
        // Neben „66“ und „40 ansagen“ ist auf schmalen Handys kein Platz.
        final layDown = game.canLayDown && meld == 0;
        const narrow = EdgeInsets.symmetric(horizontal: 12);
        return [
          if (game.canClaim)
            ClaimButton(onPressed: () => game.askToClaim(true)),
          if (layDown)
            OutlinedButton(
              style: OutlinedButton.styleFrom(padding: narrow),
              onPressed: () => game.askToLayDown(true),
              child: Text(tr('Aufgelegt', 'Lay down')),
            ),
          // Ohne gewählte Karte ließe sich ohnehin nichts legen.
          if (!layDown || confirm != null) ...[
            if (layDown) const SizedBox(width: 6),
            FilledButton(
              style: layDown
                  ? FilledButton.styleFrom(
                      padding: narrow,
                      minimumSize: const Size(64, 48),
                    )
                  : null,
              onPressed: confirm,
              child: Text(
                meld > 0
                    ? tr('$meld ansagen', 'Declare $meld')
                    : tr('Legen', 'Play'),
              ),
            ),
          ],
        ];
    }
  }

  String get _prompt {
    if (game.stage == TableStage.roundOver) return nextRoundHint ?? '';
    switch (game.task) {
      case core.ContractStep.nameTrump:
        return game.selected.isEmpty
            ? tr(
                'Wähle eine Karte in der Trumpffarbe',
                'Choose a card of the trump suit',
              )
            : tr('Diese Farbe wird Trumpf', 'This suit becomes trumps');
      case core.ContractStep.bid:
        if (game.chosen case final chosen?) {
          return chosen.contract == core.Contract.normal
              ? tr(
                  'Normales Spiel ohne Talon, 1 Punkt mehr',
                  'Normal game without talon, 1 point more',
                )
              : tr(
                  '${chosen.label} für ${chosen.value} Punkte',
                  '${chosen.label} for ${chosen.value} points',
                );
        }
        final call = game.board.call;
        if (call != core.Contract.normal.plain) {
          return tr(
            '${game.nameOf(game.board.declarer)} sagt ${call.label}',
            '${game.nameOf(game.board.declarer)} bids ${call.label}',
          );
        }
        return game.board.caller == game.human
            ? tr('Weiter heißt: normales Spiel', 'Passing means: normal game')
            : tr('Willst du etwas ansagen?', 'Do you want to bid?');
      case core.ContractStep.discard:
        if (game.raising) {
          final chosen = game.chosen;
          return chosen == null
              ? tr('Auf welches Spiel?', 'Raise to which game?')
              : tr(
                  '${chosen.label} für ${chosen.value} Punkte',
                  '${chosen.label} for ${chosen.value} points',
                );
        }
        // Sonst sucht man vergeblich nach der Taste zum Erhöhen.
        return game.canRaise || !game.board.mayBid(game.human)
            ? tr('Lege zwei Karten ab', 'Discard two cards')
            : tr(
                'Lege zwei Karten ab, höher geht es nicht',
                'Discard two cards, there is nothing higher',
              );
      case core.ContractStep.kontra:
        return game.board.factor == 1
            ? tr('Willst du spritzen?', 'Do you want to double?')
            : tr('Spritzt du zurück?', 'Do you redouble?');
      case core.ContractStep.play:
        return _playPrompt;
      case core.ContractStep.done || null:
        break;
    }
    if (game.message case final message?) return message;
    if (!game.watching && game.board.sitsOut(game.human)) {
      return tr('Du setzt aus', 'You sit out');
    }
    final p = game.active;
    if (p == null || p == game.human) return '';
    return tr('${game.nameOf(p)} ist dran', "It's ${game.nameOf(p)}'s turn");
  }

  String get _playPrompt {
    if (game.confirmingClaim) {
      final meld = game.selectedMeld;
      return meld > 0
          ? tr('$meld ansagen und 66 melden?', 'Declare $meld and claim 66?')
          : tr('Hast du 66 Augen?', 'Do you have 66 card points?');
    }
    if (game.confirmingLayDown) {
      return tr('Sicher nicht zu verlieren?', "Sure you can't lose?");
    }
    if (game.selected.isNotEmpty) {
      return game.canLayDown && game.selectedMeld == 0
          ? tr('Noch einmal tippen', 'Tap again')
          : tr('Noch einmal tippen zum Legen', 'Tap again to play');
    }
    final board = game.board;
    if (board.trick.isEmpty) return tr('Du spielst an', 'You lead');
    final led = board.trick.first.card.suit;
    final suit = suitName(led);
    final card = game.playableCards.first;
    final beats = board.contract.beats(
      card,
      game.winning!.cards.single,
      board.trump,
    );
    if (card.suit == led) {
      return beats
          ? tr('Stich mit $suit', 'Beat with ${suit.toLowerCase()}')
          : tr('Bediene $suit', 'Follow suit: ${suit.toLowerCase()}');
    }
    if (card.suit != board.trump) {
      return tr('Kein $suit: abwerfen', 'No ${suit.toLowerCase()}: discard');
    }
    return beats
        ? tr(
            'Kein $suit: Du musst stechen',
            'No ${suit.toLowerCase()}: you have to beat',
          )
        : tr(
            'Kein $suit: Trumpf legen',
            'No ${suit.toLowerCase()}: play a trump',
          );
  }

  SeatLook _seat(int player) {
    final name = game.nameOf(player);
    final board = game.board;
    final note = game.noteOf(player);
    final active = game.active == player;
    final plays = _playing && player == board.declarer;
    // Zu dritt halten die beiden Gegner des Alleinspielers zusammen.
    final partner = game.watching
        ? false
        : game.pairs
        ? board.seats.together(player, game.human)
        : _playing && !plays && board.declarer != game.human;
    final role = game.watching && (game.pairs || !_playing)
        ? game.pairs
              ? tr(
                  'mit ${game.nameOf((player + 2) % 4)}',
                  'with ${game.nameOf((player + 2) % 4)}',
                )
              : ''
        : partner
        ? tr('Partner', 'partner')
        : game.pairs || _playing
        ? tr('Gegner', 'opponent')
        : tr('Mitspieler', 'player');
    final line = switch (board.step) {
      core.ContractStep.nameTrump || core.ContractStep.bid
          when !board.bids.containsKey(player) =>
        player == board.caller
            ? tr('Rufer', 'caller')
            : player == game.dealer
            ? tr('gibt', 'dealer')
            : role,
      core.ContractStep.bid =>
        board.bids[player]?.label ?? tr('weiter', 'pass'),
      _ =>
        board.sitsOut(player)
            ? tr('setzt aus', 'sits out')
            : plays && !(game.pairs && board.contract == core.Contract.normal)
            ? (board.call.fromHand
                  ? tr('ohne Talon', 'without talon')
                  : tr('spielt allein', 'plays alone'))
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
        if (active) tr('ist dran', 'to play'),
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
      label: suit == null
          ? tr('Kein Trumpf', 'No trumps')
          : tr('Trumpf: ${suitName(suit)}', 'Trumps: ${suitName(suit)}'),
      excludeSemantics: true,
      child: TableCorner(
        label: tr('Trumpf', 'Trumps'),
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

/// Auswahl der möglichen Ansagen.
class _BidPanel extends StatelessWidget {
  const _BidPanel({required this.game});
  final ContractController game;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Stack(
        clipBehavior: Clip.none,
        children: [
          Center(
            heightFactor: 1,
            child: PanelHeading(
              game.raising ? tr('Erhöhen', 'Raise') : tr('Ansagen', 'Bid'),
            ),
          ),
          // Die Tafel verdeckt den Tisch, die aufgeschlagene Karte soll aber
          // zu sehen bleiben. In der Ecke kostet sie keine Höhe.
          if (game.board.turnedUp case final card?)
            Positioned(
              left: -8,
              top: -12,
              child: Semantics(
                label: tr(
                  'Aufgeschlagen: ${cardName(card)}',
                  'Turned up: ${cardName(card)}',
                ),
                excludeSemantics: true,
                child: PlayingCard(card: card, width: 36),
              ),
            ),
        ],
      ),
      const SizedBox(height: 10),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final c in {for (final call in game.biddable) call.contract})
            ChoiceChip(
              label: Text(
                c == core.Contract.normal ? c.label : '${c.label} ${c.points}',
              ),
              selected: game.chosen?.contract == c,
              showCheckmark: false,
              onSelected: (_) {
                tickHaptic(context);
                game.choose(c);
              },
            ),
          if (game.board.seats.talonSize > 0 && !game.raising)
            FilterChip(
              label: Text(tr('Ohne Talon +1', 'No talon +1')),
              avatar: const Icon(Icons.back_hand_outlined, size: 18),
              showCheckmark: false,
              selected: game.chosen?.fromHand ?? false,
              onSelected: game.canSwitchTalon
                  ? (_) {
                      tickHaptic(context);
                      game.switchTalon();
                    }
                  : null,
            ),
        ],
      ),
      const SizedBox(height: 10),
      Text(
        switch (game.chosen) {
          final chosen? => contractHint(chosen.contract, game.board.seats),
          null when game.raising => tr(
            'Tippe ein höheres Spiel an.',
            'Tap a higher game.',
          ),
          null => tr(
            'Tippe ein Spiel an oder sag weiter.',
            'Tap a game or pass.',
          ),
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
        if (game.board.laidDown case final laid?) ...[
          const SizedBox(height: 6),
          Text(_proof(laid), textAlign: TextAlign.center, style: _text),
        ],
        if (_eyes case final eyes?) ...[
          const SizedBox(height: 6),
          Text(eyes, textAlign: TextAlign.center, style: _text),
        ],
        if (_factor case final factor?) ...[
          const SizedBox(height: 6),
          Text(factor, textAlign: TextAlign.center, style: _text),
        ],
        const SizedBox(height: 10),
        _ScoreTable(game: game, withRound: true),
        if (game.board.laidDown case final laid?) ...[
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 8,
            children: [
              for (final p in {laid.player, ?laid.beatenBy?.$1})
                if (laid.hands[p].isNotEmpty)
                  _OpenHand(name: game.nameOf(p), cards: laid.hands[p]),
            ],
          ),
        ],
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
      core.Contract.normal => tr('das normale Spiel', 'the normal game'),
      core.Contract.farbenringerl || core.Contract.trumpfringerl => tr(
        'das ${board.contract.label}',
        'the ${board.contract.label}',
      ),
      _ => tr('den ${board.contract.label}', 'the ${board.contract.label}'),
    };
    final verb = board.declarer == game.human
        ? tr('schaffst', board.result!.declarerWon ? 'make' : "don't make")
        : tr('schafft', board.result!.declarerWon ? 'makes' : "doesn't make");
    final talon = board.call.fromHand
        ? tr(' ohne Talon', ' without talon')
        : '';
    final not = board.result!.declarerWon ? '' : tr(' nicht', '');
    return '${game.nameOf(board.declarer)} $verb $what$talon$not';
  }

  /// Ob das aufgelegte Spiel wirklich nicht zu verlieren war.
  String _proof(core.ContractLaidDown laid) {
    if (laid.holds) {
      return tr(
        'Aufgelegt: nicht mehr zu verlieren',
        'Laid down: impossible to lose',
      );
    }
    if (laid.beatenBy case (final p, final card)) {
      final makes = p == game.human
          ? tr('machst', 'take')
          : tr('macht', 'takes');
      return tr(
        'Aufgelegt, aber ${p == game.human ? 'du' : game.nameOf(p)} '
            '$makes einen Stich mit ${cardName(card)}',
        'Laid down, but ${p == game.human ? 'you' : game.nameOf(p)} $makes '
            'a trick with the ${cardName(card)}',
      );
    }
    return tr(
      'Aufgelegt, aber es werden keine 66 Augen',
      'Laid down, but it does not reach 66 card points',
    );
  }

  String? get _factor => switch (game.board.factor) {
    2 => tr('Gespritzt: Es zählt doppelt', 'Doubled: it counts twice'),
    4 => tr(
      'Zurückgespritzt: Es zählt vierfach',
      'Redoubled: it counts four times',
    ),
    _ => null,
  };

  String? get _eyes {
    final board = game.board;
    if (!board.contract.melds || board.laidDown != null) return null;
    if (board.claimedBy case final p? when board.claimFailed) {
      final claimed = p == game.human
          ? tr('Du hast', 'You')
          : tr('${game.nameOf(p)} hat', game.nameOf(p));
      return tr(
        '$claimed 66 gemeldet, aber es sind nur '
            '${board.eyes(board.sideOf(p))} Augen$_expired',
        '$claimed claimed 66, but it is only '
            '${board.eyes(board.sideOf(p))} card points$_expired',
      );
    }
    final own = game.ownSide;
    final eyes = game.pairs && game.watching
        ? tr(
            '${game.nameOf(0)} und ${game.nameOf(2)} haben ${board.eyes(own)} '
                'Augen, ${game.nameOf(1)} und ${game.nameOf(3)} '
                '${board.eyes(1 - own)}',
            '${game.nameOf(0)} and ${game.nameOf(2)} have ${board.eyes(own)} '
                'card points, ${game.nameOf(1)} and ${game.nameOf(3)} '
                '${board.eyes(1 - own)}',
          )
        : game.pairs
        ? tr(
            'Ihr habt ${board.eyes(own)} Augen, die Gegner ${board.eyes(1 - own)}',
            'You have ${board.eyes(own)} card points, the opponents '
                '${board.eyes(1 - own)}',
          )
        : tr(
            '${board.eyes(0)} Augen allein, ${board.eyes(1)} bei den Gegnern',
            '${board.eyes(0)} card points alone, ${board.eyes(1)} for the '
                'opponents',
          );
    return board.result!.lastTrick
        ? tr(
            '$eyes, der letzte Stich entscheidet',
            '$eyes, the last trick decides',
          )
        : '$eyes$_expired';
  }

  /// Erklärt, warum eine Ansage beim verlorenen Schnapser nicht mitzählt.
  String get _expired {
    final board = game.board;
    if (board.result!.declarerWon || board.tricksOf(0) == 0) return '';
    final meld = board
        .meldsOf(0)
        .where((meld) => !board.meldCounts(meld))
        .firstOrNull;
    if (meld == null) return '';
    final last = board.seats.quickTricksWith(meld);
    return tr(
      '. Der ${meld == 40 ? 'Vierziger' : 'Zwanziger'} zählt nur bis zum '
          '$last. Stich',
      '. The ${meld == 40 ? 'forty' : 'twenty'} only counts up to trick '
          '$last',
    );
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
          p == game.human ? tr('du', 'you') : game.nameOf(p),
      ];
      final verb = winners.contains(game.human)
          ? tr('gewinnt', 'win')
          : tr('gewinnen', 'win');
      final text = tr(
        '${names.reversed.join(' und ')} $verb die Partie',
        '${names.reversed.join(' and ')} $verb the game',
      );
      return text[0].toUpperCase() + text.substring(1);
    }
    return winners.single == game.human
        ? tr('Du gewinnst die Partie', 'You win the game')
        : tr(
            '${game.nameOf(winners.single)} gewinnt die Partie',
            '${game.nameOf(winners.single)} wins the game',
          );
  }

  String get _bummerl {
    final losers = [
      for (var p = 0; p < game.scores.length; p++)
        if (!_winners.contains(p)) p,
    ];
    String names(Iterable<int> players) => [
      for (final p in players)
        p == game.human ? tr('dich', 'you') : game.nameOf(p),
    ].join(tr(' und ', ' and '));
    final one = losers.where((p) => game.scores[p] > 0);
    final two = losers.where((p) => game.scores[p] == 0);
    return [
      if (one.isNotEmpty)
        tr('Ein Bummerl für ${names(one)}', 'A bummerl for ${names(one)}'),
      if (two.isNotEmpty)
        tr(
          'Schneider! Zwei Bummerl für ${names(two)}',
          'Schneider! Two bummerls for ${names(two)}',
        ),
    ].join('. ');
  }
}

/// Was jemand noch auf der Hand hatte, als aufgelegt wurde.
class _OpenHand extends StatelessWidget {
  const _OpenHand({required this.name, required this.cards});
  final String name;
  final List<core.Card> cards;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(name, style: const TextStyle(fontSize: 16)),
      const SizedBox(height: 4),
      OverlappingCards(core.schnapsenSorted(cards)),
    ],
  );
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
          ScoreRow(
            game: game,
            players: game.pairs ? [p, p + 2] : [p],
            padding: 6,
            children: [
              Expanded(
                child: Text(
                  game.pairs
                      ? tr(
                          '${game.nameOf(p)} und ${game.nameOf(p + 2)}',
                          '${game.nameOf(p)} and ${game.nameOf(p + 2)}',
                        )
                      : game.nameOf(p),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (result != null && board.withDeclarer(p) == result.declarerWon)
                Text(
                  '+${result.points}',
                  style: const TextStyle(fontSize: 16, color: KomColors.brass),
                ),
              SizedBox(
                width: 62,
                child: Text(
                  tr('$score Pkt.', '$score pts'),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
