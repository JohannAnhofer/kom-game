import 'package:material_ui/material_ui.dart';
import 'package:schnapsen_core/schnapsen_core.dart' as core;

import '../card_table_controller.dart';
import '../contract_controller.dart';
import '../hosted_table_controller.dart';
import '../schnapsen_controller.dart';
import '../theme.dart';
import 'playing_card.dart';
import 'schnapsen_parts.dart';
import 'table_scaffold.dart';

const _human = CardTableController.human;
const _text = TextStyle(fontSize: 16);

/// Zeigt das Protokoll einer Partie zu zweit.
void showSchnapsenLog(BuildContext context, SchnapsenController game) =>
    _showLog(context, game, _duelLog);

/// Zeigt das Protokoll einer Partie mit Ansagen.
void showContractLog(BuildContext context, ContractController game) =>
    _showLog(context, game, _contractLog);

void _showLog<S>(
  BuildContext context,
  HostedTableController<S> game,
  _RoundLog Function(S table, String Function(int) nameOf) logOf,
) => showModalBottomSheet<void>(
  context: context,
  backgroundColor: KomColors.room,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => ListenableBuilder(
    // Der Tisch kann weiterspielen, während das Protokoll offen ist.
    listenable: game,
    builder: (context, _) => _LogSheet([
      for (final table in game.playedRounds) logOf(table, game.nameOf),
    ]),
  ),
);

/// Ein Stich im Protokoll.
class _Trick {
  final List<(int, core.Card)> plays = [];

  /// `null`, solange er nicht fertig ist.
  int? winner;

  /// Ob seine Karten schon zu sehen sind.
  bool visible = true;

  /// Ansagen mit einer Karte dieses Stichs.
  final List<String> melds = [];
}

/// Eine Zeile Text, wenn nötig mit Karten.
typedef _Line = (String text, List<core.Card> cards);

/// Was in einer Runde passiert ist, soweit man es schon wissen darf.
class _RoundLog {
  _RoundLog(this.round, this.nameOf);

  final int round;
  final String Function(int) nameOf;

  /// Was gespielt wird und wie es ausgegangen ist.
  String summary = '';

  /// Zeilen vor dem ersten Stich.
  final List<_Line> bids = [];

  /// Stiche ([_Trick]) und was dazwischen gesagt wurde ([_Line]).
  final List<Object> course = [];
  final List<_Line> talon = [];

  /// Der letzte Stich, wenn er noch nicht fertig ist, sonst ein neuer.
  _Trick get openTrick {
    if (course.lastOrNull case final _Trick trick when trick.winner == null) {
      return trick;
    }
    final trick = _Trick();
    course.add(trick);
    return trick;
  }

  void play(int player, core.Card card, int meld) {
    final trick = openTrick;
    trick.plays.add((player, card));
    if (meld > 0) {
      trick.melds.add(does(player, 'sagst $meld an', 'sagt $meld an'));
    }
  }

  void say(int player, String you, String other, [List<core.Card>? cards]) =>
      course.add((does(player, you, other), cards ?? const []));

  /// „Du sagst“ oder „Resi sagt“.
  String does(int player, String you, String other) =>
      '${nameOf(player)} ${player == _human ? you : other}';

  /// Deckt alle Stiche auf, für die [seen] gilt, und von den anderen den ersten.
  void reveal(bool Function(int winner) seen) {
    var first = true;
    for (final trick in course.whereType<_Trick>()) {
      final winner = trick.winner;
      if (winner == null || seen(winner)) continue;
      trick.visible = first;
      first = false;
    }
  }
}

const _later = 'Wird nach der Runde aufgedeckt.';

_RoundLog _duelLog(core.SchnapsenSnapshot table, String Function(int) nameOf) {
  final log = _RoundLog(table.roundNumber, nameOf);
  final board = core.SchnapsenBoard(table.turnUp);
  final drawn = [<core.Card>[], <core.Card>[]];
  for (final event in table.events) {
    final p = event.player;
    switch (event) {
      case core.SchnapsenPlayed(:final card, :final meld):
        log.play(p, card, meld);
      case core.SchnapsenTrickWon():
        log.openTrick.winner = p;
      case core.SchnapsenDrew(:final card):
        drawn[p].addAll([?card]);
      case core.SchnapsenSwapped():
        log.say(p, 'tauschst den Buben gegen', 'tauscht den Buben gegen', [
          board.trumpCard,
        ]);
      case core.SchnapsenClosed():
        log.say(p, 'drehst zu', 'dreht zu');
      case core.SchnapsenClaimed():
        log.say(p, 'meldest 66', 'meldet 66');
    }
    board.apply(event);
  }
  final over = table.phase != core.SchnapsenPhase.playing;
  log
    ..summary = [
      'Trumpf ${suitName(board.trump)}',
      if (over)
        if (board.result case final result?)
          'Punkte: ${nameOf(result.winner)} +${result.points}',
    ].join('. ')
    ..reveal((winner) => over || winner == _human)
    ..talon.addAll([
      ('Offene Trumpfkarte', [table.turnUp]),
      for (final (p, cards) in drawn.indexed)
        if (cards.isNotEmpty && (over || p == _human))
          (log.does(p, 'hast gezogen', 'hat gezogen'), cards),
      if (table.talon case final rest?)
        rest.isEmpty
            ? ('Der Talon ist aufgebraucht.', const [])
            : ('Liegen geblieben', rest)
      else
        ('Der Rest wird nach der Runde aufgedeckt.', const []),
    ]);
  return log;
}

_RoundLog _contractLog(
  core.ContractSnapshot table,
  String Function(int) nameOf,
) {
  final log = _RoundLog(table.roundNumber, nameOf);
  final board = core.ContractBoard(table.format, caller: table.caller);
  final over = table.phase != core.SchnapsenPhase.playing;
  List<core.Card>? taken;
  _Line? discarded;
  void bid(int player, String you, String other) =>
      log.bids.add((log.does(player, you, other), const []));
  for (final event in table.events) {
    final p = event.player;
    final raises = board.step == core.ContractStep.discard;
    board.apply(event);
    switch (event) {
      case core.ContractTrumpNamed(:final suit, :final turned):
        final name = suitName(suit);
        turned == null
            ? bid(p, 'rufst $name', 'ruft $name')
            : bid(p, 'schlägst auf: $name', 'schlägt auf: $name');
      case core.ContractBid(call: final call?) when raises:
        bid(p, 'erhöhst auf ${call.label}', 'erhöht auf ${call.label}');
      case core.ContractBid(:final call):
        log.bids.add(('${nameOf(p)}: ${call?.label ?? 'weiter'}', const []));
      case core.ContractTalonTaken(:final cards):
        taken = cards;
        bid(p, 'nimmst den Talon', 'nimmt den Talon');
      case core.ContractDiscarded(:final cards):
        if (cards != null) {
          discarded = (log.does(p, 'hast abgelegt', 'hat abgelegt'), cards);
        }
        bid(p, 'legst zwei Karten ab', 'legt zwei Karten ab');
      case core.ContractDoubled(:final said):
        if (!said) break;
        board.factor == 2
            ? bid(p, 'spritzt: doppelt', 'spritzt: doppelt')
            : bid(p, 'spritzt zurück: vierfach', 'spritzt zurück: vierfach');
      case core.ContractPlayed(:final card, :final meld):
        log.play(p, card, meld);
      case core.ContractTrickWon():
        log.openTrick.winner = p;
      case core.ContractClaimed():
        log.say(p, 'meldest 66', 'meldet 66');
      case core.ContractLaidDown(:final hands):
        log.say(p, 'legst auf', 'legt auf');
        for (final (q, cards) in hands.indexed) {
          if (cards.isEmpty) continue;
          log.say(q, 'hattest noch', 'hatte noch', core.schnapsenSorted(cards));
        }
    }
  }
  final decided = switch (board.step) {
    core.ContractStep.nameTrump || core.ContractStep.bid => false,
    _ => true,
  };
  final result = over ? board.result : null;
  final winners = [
    if (result != null)
      for (var p = 0; p < table.seats.length; p++)
        if (board.withDeclarer(p) == result.declarerWon) nameOf(p),
  ];
  log
    ..summary = [
      if (decided) '${board.call.label}: ${nameOf(board.declarer)}',
      if (result != null) 'Punkte: ${winners.join(' und ')} +${result.points}',
    ].join('. ')
    ..reveal(
      (winner) =>
          over ||
          board.contract.open ||
          board.sideOf(winner) == (board.withDeclarer(_human) ? 0 : 1),
    );
  if (table.format.talonSize > 0) {
    log.talon.addAll([
      if (table.talon ?? taken case final cards?)
        (
          over && board.call.fromHand
              ? 'Lag im Talon, nicht genommen'
              : 'Lag im Talon',
          cards,
        )
      else
        (_later, const []),
      ?discarded,
    ]);
  }
  return log;
}

/// Das Protokoll, aufgeschlagen bei der letzten Runde.
class _LogSheet extends StatefulWidget {
  const _LogSheet(this.rounds);
  final List<_RoundLog> rounds;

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
                    child: PanelHeading('Protokoll Runde ${log.round}'),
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
  final _RoundLog log;

  @override
  Widget build(BuildContext context) {
    var number = 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (log.summary.isNotEmpty)
          SizedBox(
            width: double.infinity,
            child: Text(log.summary, textAlign: TextAlign.center, style: _text),
          ),
        if (log.bids.isNotEmpty) ...[
          const _Title('Ansagen'),
          for (final line in log.bids) _LineView(line),
        ],
        const _Title('Gespielte Karten'),
        if (log.course.isEmpty) const Text('Noch keine', style: _text),
        for (final entry in log.course)
          if (entry is _Trick)
            _TrickView(entry, ++number, log.nameOf)
          else
            _LineView(entry as _Line),
        if (log.talon.isNotEmpty) ...[
          const _Title('Talon'),
          for (final line in log.talon) _LineView(line),
        ],
      ],
    );
  }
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
  const _LineView(this.line);
  final _Line line;

  @override
  Widget build(BuildContext context) {
    final (text, cards) = line;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: cards.isEmpty
          ? Text(text, style: _text)
          : SizedBox(
              width: double.infinity,
              // Viele Karten rücken auf schmalen Handys unter den Text.
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 4,
                children: [
                  Text(text, style: _text),
                  Semantics(
                    label: cards.map(cardName).join(', '),
                    child: OverlappingCards(cards),
                  ),
                ],
              ),
            ),
    );
  }
}

/// Links, wer den Stich macht, daneben jede Karte mit dem Namen darunter.
class _TrickView extends StatelessWidget {
  const _TrickView(this.trick, this.number, this.nameOf);
  final _Trick trick;
  final int number;
  final String Function(int) nameOf;

  @override
  Widget build(BuildContext context) {
    final winner = trick.winner;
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
                    Text(
                      winner == null ? 'offen' : nameOf(winner),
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
              if (!trick.visible)
                const Expanded(
                  child: Text('verdeckt bis zum Ende der Runde', style: _text),
                )
              else
                for (final (player, card) in trick.plays)
                  Flexible(
                    child: SizedBox(
                      width: 66,
                      child: _Played(
                        card: card,
                        name: nameOf(player),
                        wins: player == winner,
                      ),
                    ),
                  ),
            ],
          ),
          for (final meld in trick.melds) Text(meld, style: _text),
        ],
      ),
    );
  }
}

class _Played extends StatelessWidget {
  const _Played({required this.card, required this.name, required this.wins});
  final core.Card card;
  final String name;

  /// Ob die Karte den Stich gewonnen hat.
  final bool wins;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$name: ${cardName(card)}',
    excludeSemantics: true,
    child: Column(
      children: [
        PlayingCard(card: card, width: 42),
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
  );
}
