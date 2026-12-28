import 'dart:math';

import 'package:card_core/card_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../hosted_table_controller.dart';
import '../round_log.dart';
import '../theme.dart';
import 'playing_card.dart';
import 'table_scaffold.dart';

const _text = TextStyle(fontSize: 16);

/// Zeigt das Protokoll einer Partie, deren Runden sich aus ihren Ständen
/// ergeben.
void showTableLog<S>(
  BuildContext context,
  HostedTableController<S> game,
  RoundLog Function(S table, String Function(int) nameOf) logOf,
) => showRoundLogs(
  context,
  game,
  () => [for (final table in game.playedRounds) logOf(table, game.nameOf)],
);

/// Zeigt das Protokoll mit allen [rounds], die laufende zuletzt.
void showRoundLogs(
  BuildContext context,
  Listenable game,
  List<RoundLog> Function() rounds,
) => showModalBottomSheet<void>(
  context: context,
  backgroundColor: KomColors.room,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => ListenableBuilder(
    // Der Tisch kann weiterspielen, während das Protokoll offen ist.
    listenable: game,
    builder: (context, _) => _LogSheet(rounds()),
  ),
);

/// Das Protokoll, aufgeschlagen bei der letzten Runde.
class _LogSheet extends StatefulWidget {
  const _LogSheet(this.rounds);
  final List<RoundLog> rounds;

  @override
  State<_LogSheet> createState() => _LogSheetState();
}

class _LogSheetState extends State<_LogSheet> {
  /// Die gewählte Runde; `null` ist immer die letzte.
  int? _round;

  @override
  Widget build(BuildContext context) {
    final rounds = widget.rounds;
    final chosen = rounds.indexWhere((log) => log.round == _round);
    final at = chosen < 0 ? rounds.length - 1 : chosen;
    final log = rounds[at];
    VoidCallback? go(int to) => to < 0 || to >= rounds.length
        ? null
        : () => setState(
            () => _round = to == rounds.length - 1 ? null : rounds[to].round,
          );
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Vorige Runde',
                  onPressed: go(at - 1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: PanelHeading('Protokoll ${log.title}'),
                  ),
                ),
                IconButton(
                  tooltip: 'Folgende Runde',
                  onPressed: go(at + 1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              // Jede Runde beginnt wieder oben.
              key: ValueKey(log.round),
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: SizedBox(width: double.infinity, child: _LogPage(log)),
            ),
          ),
        ],
      ),
    );
  }
}

class _LogPage extends StatelessWidget {
  const _LogPage(this.log);
  final RoundLog log;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (log.summary.isNotEmpty)
        SizedBox(
          width: double.infinity,
          child: Text(log.summary, textAlign: TextAlign.center, style: _text),
        ),
      if (log.opening.isNotEmpty) ...[
        _Title(log.openingTitle),
        for (final line in log.opening) _LineView(line, log),
      ],
      const _Title('Gespielte Karten'),
      if (log.course.isEmpty) const Text('Noch keine', style: _text),
      if (log.onlyLastTrick &&
          log.course.whereType<LogTrick>().any((t) => !log.shows(t)))
        const Text(
          'Ältere Stiche bleiben bis zum Ende der Runde verdeckt.',
          style: _text,
        ),
      ..._course(),
      if (log.closing.isNotEmpty) ...[
        _Title(log.closingTitle),
        for (final line in log.closing) _LineView(line, log),
      ],
    ],
  );

  /// Stiche und Zeilen. Verdeckte Stiche, zu denen es nichts zu sagen gibt,
  /// stehen zusammen in einer Zeile.
  List<Widget> _course() {
    final views = <Widget>[];
    var number = 0;
    var folded = 0;
    void unfold() {
      if (folded == 0) return;
      final from = number - folded + 1;
      final which = switch (folded) {
        1 => '$number.',
        2 => '$from. und $number.',
        _ => '$from. bis $number.',
      };
      views.add(_LineView(('$which Stich: $_covered', const []), log));
      folded = 0;
    }

    for (final entry in log.course) {
      if (entry is LogTrick && log.onlyLastTrick && !log.shows(entry)) {
        if (entry.remarks.isEmpty) {
          number++;
          folded++;
          continue;
        }
        unfold();
        number++;
        final winner = log.nameOf(entry.winner!);
        views
          ..add(
            _LineView(('$number. Stich ($winner): $_covered', const []), log),
          )
          ..addAll([
            for (final text in entry.remarks) Text(text, style: _text),
          ]);
        continue;
      }
      unfold();
      views.add(
        entry is LogTrick
            ? _TrickView(entry, ++number, log)
            : _LineView(entry as LogLine, log),
      );
    }
    unfold();
    return views;
  }
}

const _covered = 'verdeckt';

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 6),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: KomColors.brass,
        ),
      ),
    ),
  );
}

class _LineView extends StatelessWidget {
  const _LineView(this.line, this.log);
  final LogLine line;
  final RoundLog log;

  @override
  Widget build(BuildContext context) {
    final (text, cards) = line;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: cards.isEmpty
          ? Text(text, style: _text)
          : SizedBox(
              width: double.infinity,
              child: LayoutBuilder(
                // Viele Karten rücken auf schmalen Handys unter den Text.
                builder: (context, box) => Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    Text(text, style: _text),
                    Semantics(
                      label: [
                        for (final c in cards)
                          log.figures[c]?.name ?? cardName(c),
                      ].join(', '),
                      child: OverlappingCards(
                        cards,
                        maxWidth: box.maxWidth,
                        figureOf: (card) => log.figures[card],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// Links, wer den Stich macht, daneben jede Karte mit dem Namen darunter.
class _TrickView extends StatelessWidget {
  const _TrickView(this.trick, this.number, this.log);
  final LogTrick trick;
  final int number;
  final RoundLog log;

  @override
  Widget build(BuildContext context) {
    final winner = trick.winner;
    final visible = log.shows(trick);
    // Wer mehrmals gelegt hat, gewinnt mit seinen letzten Karten.
    final best = trick.plays.lastIndexWhere((play) => play.$1 == winner);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 78,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$number. Stich', style: _text),
                    if (winner != null || !log.isOver)
                      Text(
                        winner == null ? 'offen' : log.nameOf(winner),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: visible
                    ? LayoutBuilder(
                        builder: (context, box) => Wrap(
                          runSpacing: 6,
                          children: [
                            for (final (i, (player, cards))
                                in trick.plays.indexed)
                              _Played(
                                cards: cards,
                                name: log.nameOf(player),
                                wins: i == best,
                                figures: log.figures,
                                // Vier Karten passen immer nebeneinander.
                                minWidth: (box.maxWidth / trick.plays.length)
                                    .clamp(min(50, box.maxWidth / 4), 66),
                                maxWidth: box.maxWidth,
                              ),
                          ],
                        ),
                      )
                    : const Text(
                        'verdeckt bis zum Ende der Runde',
                        style: _text,
                      ),
              ),
            ],
          ),
          if (visible)
            for (final MapEntry(key: reason, value: players)
                in trick.idle.entries)
              Text(
                '$reason: ${players.map(log.nameOf).join(', ')}',
                style: _text,
              ),
          for (final remark in trick.remarks) Text(remark, style: _text),
          if (visible)
            for (final detail in trick.details) Text(detail, style: _text),
        ],
      ),
    );
  }
}

/// Was einer auf einmal gelegt hat.
class _Played extends StatelessWidget {
  const _Played({
    required this.cards,
    required this.name,
    required this.wins,
    required this.figures,
    required this.minWidth,
    required this.maxWidth,
  });

  final List<core.Card> cards;
  final String name;

  /// Ob die Karten den Stich gewonnen haben.
  final bool wins;
  final Map<core.Card, CardFigure> figures;
  final double minWidth;
  final double maxWidth;

  static const _cardWidth = 42.0;

  @override
  Widget build(BuildContext context) {
    final width = cards.length < 2
        ? minWidth
        : min(maxWidth, _cardWidth * (1 + 0.56 * (cards.length - 1)) + 12);
    return Semantics(
      label:
          '$name: '
          '${[for (final c in cards) figures[c]?.name ?? cardName(c)] //
          .join(', ')}',
      excludeSemantics: true,
      child: SizedBox(
        width: width,
        child: Column(
          children: [
            OverlappingCards(
              cards,
              width: _cardWidth,
              maxWidth: width,
              figureOf: (card) => figures[card],
            ),
            const SizedBox(height: 2),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: wins ? FontWeight.w700 : FontWeight.w400,
                color: wins ? KomColors.brass : KomColors.paper,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
