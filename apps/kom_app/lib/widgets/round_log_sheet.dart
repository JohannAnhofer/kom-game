import 'dart:math';

import 'package:card_core/card_core.dart' as core;
import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../app_settings.dart';
import '../hosted_table_controller.dart';
import '../log_pdf.dart';
import '../round_log.dart';
import '../theme.dart';
import 'playing_card.dart';
import 'table_scaffold.dart';

const _text = TextStyle(fontSize: 16);

/// Zeigt das Protokoll einer Partie, deren Runden sich aus ihren Ständen
/// ergeben.
void showTableLog<S extends core.MatchSnapshot>(
  BuildContext context,
  HostedTableController<S, core.TableCard> game,
  String name,
  RoundLog Function(S table, String Function(int) nameOf) logOf,
) => showRoundLogs(
  context,
  game,
  name,
  () => [for (final table in game.playedRounds) logOf(table, game.nameOf)],
);

/// Zeigt das Protokoll mit allen [rounds], die laufende zuletzt. [name] ist
/// der Name des Spiels.
void showRoundLogs(
  BuildContext context,
  Listenable game,
  String name,
  List<RoundLog> Function() rounds,
) => showModalBottomSheet<void>(
  context: context,
  backgroundColor: KomColors.room,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => ListenableBuilder(
    // Der Tisch kann weiterspielen, während das Protokoll offen ist.
    listenable: game,
    builder: (context, _) => _LogSheet(name, rounds()),
  ),
);

/// Das Protokoll, aufgeschlagen bei der letzten Runde.
class _LogSheet extends StatefulWidget {
  const _LogSheet(this.name, this.rounds);
  final String name;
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
                  tooltip: tr('Vorige Runde', 'Previous round'),
                  onPressed: go(at - 1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: PanelHeading(
                      tr('Protokoll ${log.title}', 'Log ${log.title}'),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: tr('Folgende Runde', 'Next round'),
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
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  children: [
                    _ShareButtons(name: widget.name, log: log, rounds: rounds),
                    _LogPage(log),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Verschickt die gezeigte Runde oder die ganze Partie als PDF.
class _ShareButtons extends StatefulWidget {
  const _ShareButtons({
    required this.name,
    required this.log,
    required this.rounds,
  });

  final String name;
  final RoundLog log;
  final List<RoundLog> rounds;

  @override
  State<_ShareButtons> createState() => _ShareButtonsState();
}

class _ShareButtonsState extends State<_ShareButtons> {
  bool _busy = false;
  bool _failed = false;

  /// [button] gibt an, wo das Teilen-Menü auf dem iPad erscheint.
  Future<void> _share(
    BuildContext button,
    List<RoundLog> rounds,
    String title,
  ) async {
    final box = button.findRenderObject()! as RenderBox;
    // Beide Ecken einzeln, denn auf Tablets ist die Oberfläche vergrößert.
    final origin = Rect.fromPoints(
      box.localToGlobal(Offset.zero),
      box.localToGlobal(box.size.bottomRight(Offset.zero)),
    );
    final you = SettingsScope.of(context).playerName;
    setState(() {
      _busy = true;
      _failed = false;
    });
    var failed = false;
    try {
      final pdf = await roundLogPdf(
        game: widget.name,
        you: you,
        time: DateTime.now(),
        rounds: rounds,
      );
      final file = '$title.pdf';
      await SharePlus.instance.share(
        ShareParams(
          title: title,
          subject: title,
          files: [XFile.fromData(pdf, mimeType: 'application/pdf', name: file)],
          fileNameOverrides: [file],
          sharePositionOrigin: origin,
        ),
      );
    } on Object catch (e) {
      debugPrint('Teilen fehlgeschlagen: $e');
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = failed;
    });
  }

  Widget _button(String label, List<RoundLog> rounds, String title) => Builder(
    builder: (context) => OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      onPressed: _busy ? null : () => _share(context, rounds, title),
      icon: const Icon(Icons.share, size: 18),
      label: Text(label),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final title = tr('Protokoll ${widget.name}', 'Log ${widget.name}');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              _button(tr('Als PDF teilen', 'Share as PDF'), [
                widget.log,
              ], '$title ${widget.log.title}'),
              if (widget.rounds.length > 1)
                _button(tr('Alle Runden', 'All rounds'), widget.rounds, title),
            ],
          ),
          if (_failed)
            Text(
              tr(
                'Das Teilen hat nicht geklappt. Versuch es noch einmal.',
                'Sharing did not work. Please try again.',
              ),
              textAlign: TextAlign.center,
              style: _text,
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
      _Title(tr('Gespielte Karten', 'Cards played')),
      if (log.course.isEmpty) Text(tr('Noch keine', 'None yet'), style: _text),
      if (log.hidesOlder)
        Text(
          tr(
            'Ältere Stiche bleiben bis zum Ende der Runde verdeckt.',
            'Older tricks stay hidden until the end of the round.',
          ),
          style: _text,
        ),
      for (final row in log.rows)
        switch (row) {
          (final int number, final LogTrick trick) => _TrickView(
            trick,
            number,
            log,
          ),
          _ => _LineView(row as LogLine, log),
        },
      if (log.closing.isNotEmpty) ...[
        _Title(log.closingTitle),
        for (final line in log.closing) _LineView(line, log),
      ],
    ],
  );
}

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
                    Text(tr('$number. Stich', 'Trick $number'), style: _text),
                    if (winner != null || !log.isOver)
                      Text(
                        winner == null
                            ? tr('offen', 'open')
                            : log.nameOf(winner),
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
                    : Text(
                        tr(
                          'verdeckt bis zum Ende der Runde',
                          'hidden until the end of the round',
                        ),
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

  final List<core.TableCard> cards;
  final String name;

  /// Ob die Karten den Stich gewonnen haben.
  final bool wins;
  final Map<core.TableCard, CardFigure> figures;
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
