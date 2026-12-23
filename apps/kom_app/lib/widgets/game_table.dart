import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;

import '../app_settings.dart';
import '../table_controller.dart';
import '../theme.dart';
import 'playing_card.dart';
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
        title: 'Runde ${game.roundNumber} von ${game.rules.rounds}',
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
      );
    },
  );

  String get _prompt {
    final message = game.message;
    if (message != null) return message;
    switch (game.stage) {
      case TableStage.returnCards:
        final n = game.returnCount;
        return n == 1 ? 'Wähle eine Karte' : 'Wähle $n Karten';
      case TableStage.yourTurn:
        final current = game.currentCombination;
        if (current == null) return 'Du spielst an';
        final n = current.size;
        final over = rankName(current.rank);
        return n == 1 ? 'Eine Karte über $over' : '$n gleiche über $over';
      default:
        final p = game.active;
        if (p == null || p == TableController.human) return '';
        return '${game.nameOf(p)} ist dran';
    }
  }

  List<Widget> _actions(BuildContext context) => switch (game.stage) {
    TableStage.returnCards => [
      FilledButton(
        onPressed: game.selected.length == game.returnCount
            ? game.returnSelected
            : null,
        child: const Text('Zurückgeben'),
      ),
    ],
    TableStage.exchangeResult => [
      FilledButton(
        onPressed: game.confirmExchange,
        child: const Text('Weiter'),
      ),
    ],
    _ => [
      OutlinedButton(
        onPressed: game.canPass
            ? () {
                tickHaptic(context);
                game.pass();
              }
            : null,
        child: const Text('Passen'),
      ),
      const SizedBox(width: 10),
      FilledButton(
        onPressed: game.selectedPlay != null
            ? () {
                thumpHaptic(context);
                game.playSelected();
              }
            : null,
        child: const Text('Legen'),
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
    final you = settings.titleLabel(titles[TableController.human]);
    final receives = ex.to == TableController.human;
    final partner = receives ? ex.from : ex.to;
    final who =
        '${game.nameOf(partner)} (${settings.titleLabel(titles[partner])})';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading('Du bist $you'),
        const SizedBox(height: 12),
        if (receives) ...[
          _row('$who gibt dir:', ex.forced),
          const SizedBox(height: 12),
          Text(
            ex.count == 1
                ? 'Gib eine beliebige Karte zurück.'
                : 'Gib ${ex.count} beliebige Karten zurück.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16),
          ),
        ] else ...[
          _row('Du gibst ab an $who:', ex.forced),
          const SizedBox(height: 12),
          if (ex.returned case final returned?)
            _row('Dafür bekommst du:', returned)
          else
            Text(
              '${game.nameOf(partner)} sucht gerade aus, was du dafür bekommst.',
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
    final you = match.titles![TableController.human];
    final String heading;
    if (!over) {
      heading = 'Du bist ${SettingsScope.of(context).titleLabel(you)}';
    } else if (match.leaders.length > 1) {
      heading = 'Unentschieden';
    } else if (match.leaders.single == TableController.human) {
      heading = 'Du gewinnst die Partie';
    } else {
      heading = '${game.nameOf(match.leaders.single)} gewinnt die Partie';
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(heading),
        const SizedBox(height: 10),
        _ScoreTable(game: game, byScore: over),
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
          Container(
            decoration: BoxDecoration(
              color: p == TableController.human
                  ? KomColors.brass.withValues(alpha: 0.18)
                  : null,
              borderRadius: BorderRadius.circular(6),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Row(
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
                    style: const TextStyle(
                      fontSize: 16,
                      color: KomColors.brass,
                    ),
                  ),
                SizedBox(
                  width: 58,
                  child: Text(
                    match.scores[p] == 1 ? '1 Pkt.' : '${match.scores[p]} Pkt.',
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
    line: note ?? (titleText.isEmpty ? '$score Pkt.' : titleText),
    spoken: [
      name,
      if (titleText.isNotEmpty) titleText,
      ?note,
      '$score Punkte',
      if (place != null) 'fertig auf Platz ${place + 1}' else '$cards Karten',
      if (passed) 'passt',
      if (active) 'ist dran',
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
