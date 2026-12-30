import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;

import '../app_settings.dart';
import '../table_controller.dart';
import '../theme.dart';
import 'player_picture.dart';
import 'playing_card.dart';
import 'round_log_sheet.dart';
import 'seat_view.dart';
import 'table_scaffold.dart';
import 'table_view.dart';

/// Die Spielfläche einer Partie Präsident.
class GameTable extends StatelessWidget {
  const GameTable({
    super.key,
    required this.game,
    required this.matchOverActions,
    this.nextRoundHint,
    this.banner,
  });

  final TableController game;

  /// Tasten unter dem Endstand.
  final List<Widget> matchOverActions;

  /// Steht statt der Taste „Nächste Runde“, wenn jemand anderes sie startet.
  final String? nextRoundHint;

  /// Hinweis über dem Tisch, z. B. wenn die Verbindung weg ist.
  final Widget? banner;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: game,
    builder: (context, _) {
      final settings = SettingsScope.of(context);
      return TableScaffold(
        game: game,
        title: tr(
          'Runde ${game.roundNumber} von ${game.rules.rounds}',
          'Round ${game.roundNumber} of ${game.rules.rounds}',
        ),
        banner: banner,
        table: TableView(
          // Neue Partie, neuer Tisch.
          key: ObjectKey(game),
          game: game,
          seatLook: (p) => praesidentSeat(game, p, settings),
        ),
        panel: _panel(),
        scores: _ScoreTable(game: game, byScore: true),
        prompt: _prompt,
        actions: _actions(context),
        onLog: () => _showLog(context),
      );
    },
  );

  void _showLog(BuildContext context) => showRoundLogs(
    context,
    game,
    tr('Präsident', 'President'),
    () => game.roundLogs,
  );

  String get _prompt {
    final message = game.message;
    if (message != null) return message;
    switch (game.stage) {
      case TableStage.returnCards:
        final n = game.returnCount;
        return n == 1
            ? tr('Wähle eine Karte', 'Choose a card')
            : tr('Wähle $n Karten', 'Choose $n cards');
      case TableStage.yourTurn:
        final current = game.currentCombination;
        if (current == null) return tr('Du spielst an', 'You lead');
        final n = current.size;
        final over = rankName(current.rank);
        return n == 1
            ? tr('Eine Karte über $over', 'One card above $over')
            : tr('$n gleiche über $over', '$n of a kind above $over');
      default:
        final p = game.active;
        if (p == null || p == game.human) return '';
        return tr(
          '${game.nameOf(p)} ist dran',
          "It's ${game.nameOf(p)}'s turn",
        );
    }
  }

  List<Widget> _actions(BuildContext context) => switch (game.stage) {
    TableStage.returnCards => [
      FilledButton(
        onPressed: game.selected.length == game.returnCount
            ? game.returnSelected
            : null,
        child: Text(tr('Zurückgeben', 'Give back')),
      ),
    ],
    TableStage.exchangeResult => [
      FilledButton(
        onPressed: game.confirmExchange,
        child: Text(tr('Weiter', 'Continue')),
      ),
    ],
    TableStage.roundOver ||
    TableStage.matchOver => [LogButton(onPressed: () => _showLog(context))],
    _ => [
      OutlinedButton(
        onPressed: game.canPass
            ? () {
                tickHaptic(context);
                game.pass();
              }
            : null,
        child: Text(tr('Passen', 'Pass')),
      ),
      const SizedBox(width: 10),
      FilledButton(
        onPressed: game.selectedPlay != null
            ? () {
                thumpHaptic(context);
                game.playSelected();
              }
            : null,
        child: Text(tr('Legen', 'Play')),
      ),
    ],
  };

  /// Tafel über dem Tisch für Tausch und Wertung.
  Widget? _panel() => switch (game.stage) {
    TableStage.returnCards ||
    TableStage.exchangeResult => TablePanel(child: _ExchangePanel(game: game)),
    // Wer abgeben musste, sieht das schon, während der andere noch aussucht.
    TableStage.exchanging when game.exchange?.returned == null =>
      game.exchange == null
          ? null
          : TablePanel(child: _ExchangePanel(game: game)),
    TableStage.roundOver || TableStage.matchOver => TablePanel(
      child: _ResultPanel(
        game: game,
        matchOverActions: matchOverActions,
        nextRoundHint: nextRoundHint,
      ),
    ),
    _ => null,
  };
}

class _ExchangePanel extends StatelessWidget {
  const _ExchangePanel({required this.game});
  final TableController game;

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final ex = game.exchange!;
    final titles = game.titles!;
    final you = settings.titleLabel(titles[game.human]);
    final receives = ex.to == game.human;
    final partner = receives ? ex.from : ex.to;
    final who =
        '${game.nameOf(partner)} (${settings.titleLabel(titles[partner])})';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(tr('Du bist $you', 'You are $you')),
        const SizedBox(height: 12),
        if (receives) ...[
          _row(tr('$who gibt dir:', '$who gives you:'), ex.forced),
          const SizedBox(height: 12),
          Text(
            ex.count == 1
                ? tr('Gib eine beliebige Karte zurück.', 'Give back any card.')
                : tr(
                    'Gib ${ex.count} beliebige Karten zurück.',
                    'Give back any ${ex.count} cards.',
                  ),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16),
          ),
        ] else ...[
          _row(tr('Du gibst ab an $who:', 'You give to $who:'), ex.forced),
          const SizedBox(height: 12),
          if (ex.returned case final returned?)
            _row(tr('Dafür bekommst du:', 'In return you get:'), returned)
          else
            Text(
              tr(
                '${game.nameOf(partner)} sucht gerade aus, was du dafür bekommst.',
                '${game.nameOf(partner)} is choosing what you get in return.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16),
            ),
        ],
      ],
    );
  }

  Widget _row(String text, List<core.Card> cards) => Column(
    children: [
      Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [for (final c in cards) PlayingCard(card: c, width: 52)],
      ),
    ],
  );
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({
    required this.game,
    required this.matchOverActions,
    required this.nextRoundHint,
  });

  final TableController game;
  final List<Widget> matchOverActions;
  final String? nextRoundHint;

  @override
  Widget build(BuildContext context) {
    final match = game;
    final over = game.stage == TableStage.matchOver;
    final String heading;
    if (!over) {
      heading = game.watching
          ? tr(
              'Runde ${game.roundNumber} ist vorbei',
              'Round ${game.roundNumber} is over',
            )
          : tr(
              'Du bist ${SettingsScope.of(context).titleLabel(match.titles![game.human])}',
              'You are '
                  '${SettingsScope.of(context).titleLabel(match.titles![game.human])}',
            );
    } else if (match.leaders.length > 1) {
      heading = tr('Unentschieden', 'Draw');
    } else if (match.leaders.single == game.human) {
      heading = tr('Du gewinnst die Partie', 'You win the game');
    } else {
      heading = tr(
        '${game.nameOf(match.leaders.single)} gewinnt die Partie',
        '${game.nameOf(match.leaders.single)} wins the game',
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(heading),
        const SizedBox(height: 10),
        _ScoreTable(game: game, byScore: over),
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
}

/// Alle Spieler mit Titel und Punkten.
class _ScoreTable extends StatelessWidget {
  const _ScoreTable({required this.game, required this.byScore});

  final TableController game;

  /// Nach Punkten statt nach der letzten Platzierung sortieren.
  final bool byScore;

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final match = game;
    final titles = match.titles;
    final order = [
      ...match.lastFinishOrder ??
          [for (var p = 0; p < match.playerCount; p++) p],
    ];
    if (byScore) {
      final place = {for (final (i, p) in order.indexed) p: i};
      order.sort((a, b) {
        final byPoints = match.scores[b].compareTo(match.scores[a]);
        return byPoints != 0 ? byPoints : place[a]!.compareTo(place[b]!);
      });
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final p in order)
          ScoreRow(
            game: game,
            players: [p],
            children: [
              SizedBox(
                width: 96,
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
              Expanded(
                child: Text(
                  titles == null ? '' : settings.titleLabel(titles[p]),
                  style: const TextStyle(fontSize: 16),
                ),
              ),
              if (!byScore && titles![p].points > 0)
                Text(
                  '+${titles[p].points}',
                  style: const TextStyle(fontSize: 16, color: KomColors.brass),
                ),
              SizedBox(
                width: 58,
                child: Text(
                  match.scores[p] == 1
                      ? tr('1 Pkt.', '1 pt')
                      : tr('${match.scores[p]} Pkt.', '${match.scores[p]} pts'),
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

/// Platz eines Mitspielers bei Präsident: Amt, Kartenzahl und Punkte.
SeatLook praesidentSeat(
  TableController game,
  int player,
  AppSettings settings,
) {
  final title = game.titles?[player];
  final titleText = title == null ? '' : settings.titleLabel(title);
  final active = game.active == player;
  final passed = game.passed.contains(player);
  final place = game.places[player];
  final cards = game.handSizes[player];
  final name = game.nameOf(player);
  final score = game.scores[player];
  final note = game.noteOf(player);
  return SeatLook(
    name: name,
    line:
        note ??
        (titleText.isEmpty ? tr('$score Pkt.', '$score pts') : titleText),
    spoken: [
      name,
      if (titleText.isNotEmpty) titleText,
      ?note,
      tr('$score Punkte', '$score points'),
      if (place != null)
        tr('fertig auf Platz ${place + 1}', 'finished in place ${place + 1}')
      else
        tr('$cards Karten', '$cards cards'),
      if (passed) tr('passt', 'passes'),
      if (active) tr('ist dran', 'to play'),
    ].join(', '),
    active: active,
    cards: cards,
    passed: passed,
    place: place,
    sash: switch (title) {
      core.Title.president => const [
        KomColors.red,
        KomColors.paper,
        KomColors.red,
      ],
      core.Title.vicePresident => const [
        KomColors.blue,
        KomColors.paper,
        KomColors.blue,
      ],
      _ => const [],
    },
    crown: title == core.Title.president,
  );
}
