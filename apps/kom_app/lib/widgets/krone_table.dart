import 'package:krone_core/krone_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../card_table_controller.dart';
import '../krone_controller.dart';
import '../theme.dart';
import 'die_view.dart';
import 'krone_figures.dart';
import 'krone_question.dart';
import 'playing_card.dart';
import 'seat_view.dart';
import 'table_corner.dart';
import 'table_scaffold.dart';
import 'table_view.dart';

/// „Pack 3“ oder „den Packs 1, 2 und 3“.
String packsInWords(List<int> packs) => packs.length == 1
    ? 'Pack ${packs.single}'
    : 'den Packs ${packs.take(packs.length - 1).join(', ')} '
          'und ${packs.last}';

/// Die Spielfläche einer Partie Kronenkampf.
class KroneTable extends StatelessWidget {
  const KroneTable({
    super.key,
    required this.game,
    required this.matchOverActions,
    this.nextRoundHint,
    this.banner,
  });

  final KroneController game;

  /// Tasten unter dem Endstand.
  final List<Widget> matchOverActions;

  /// Steht statt der Taste „Nächste Runde“, wenn jemand anderes sie startet.
  final String? nextRoundHint;

  /// Hinweis über dem Tisch, z. B. wenn die Verbindung weg ist.
  final Widget? banner;

  static const _human = KroneController.human;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: game,
    builder: (context, _) => TableScaffold(
      game: game,
      title: 'Runde ${game.roundNumber} von ${game.rules.rounds}',
      banner: banner,
      table: TableView(
        // Neue Partie, neuer Tisch.
        key: ObjectKey(game),
        game: game,
        seatLook: _seat,
        corners: [if (_hasEffects) _EffectsCorner(game: game)],
      ),
      panel: _panel(),
      scores: Column(
        children: [
          _ScoreTable(game: game, byScore: true),
          if (game.log.isNotEmpty) _Log(game.log),
        ],
      ),
      prompt: _prompt,
      onInspect: (card) =>
          showKroneCard(context, card, spent: game.isSpent(card)),
      actions: _actions(context),
    ),
  );

  bool get _hasEffects => game.bans.isNotEmpty || game.lockedFor(_human) > 0;

  String get _prompt {
    if (game.message case final message?) return message;
    if (game.question case final question?) return kroneAsk(question);
    if (game.readings.isNotEmpty) return 'Was sollen die Karten sein?';
    switch (game.stage) {
      case TableStage.returnCards:
        final n = game.selected.length;
        if (n == 0) return 'Wähle, was du verschenkst';
        final rank = rankName(game.selected.first.rank);
        return n == 1 ? 'Deine einzige Karte: $rank' : 'Alle $n Karten: $rank';
      case TableStage.yourTurn:
        final toBeat = game.toBeat;
        if (toBeat == null) return 'Du spielst an';
        final over = rankName(toBeat.rank);
        if (game.situation.dragonOnly) return 'Gesperrt, nur der Drache hilft';
        if (game.situation.needsDragon) return 'Hier hilft nur noch der Drache';
        return toBeat.size == 1
            ? 'Eine Karte über $over'
            : '${toBeat.size} gleiche über $over';
      default:
        final p = game.active;
        return p == null || p == _human ? '' : '${game.nameOf(p)} ist dran';
    }
  }

  List<Widget> _actions(BuildContext context) {
    if (game.givesAlms) {
      return [
        FilledButton(
          onPressed: game.selected.isEmpty
              ? null
              : () {
                  thumpHaptic(context);
                  game.giveSelected();
                },
          child: const Text('Schenken'),
        ),
      ];
    }
    if (game.question case final question?) {
      return [
        if (!question.isGift) ...[
          OutlinedButton(
            onPressed: () {
              tickHaptic(context);
              game.decline();
            },
            child: const Text('Nein'),
          ),
          const SizedBox(width: 10),
        ],
        FilledButton(
          onPressed: game.canAnswer
              ? () {
                  thumpHaptic(context);
                  game.answer();
                }
              : null,
          child: Text(question.isGift ? 'Geben' : 'Nutzen'),
        ),
      ];
    }
    if (game.readings.isNotEmpty) {
      return [
        OutlinedButton(onPressed: game.rethink, child: const Text('Zurück')),
      ];
    }
    // Bis jemand anspielt, braucht der Hinweis die ganze Zeile.
    if (game.opening && game.stage != TableStage.yourTurn) return const [];
    return [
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
        onPressed: game.canPlay
            ? () {
                thumpHaptic(context);
                game.playSelected();
              }
            : null,
        child: const Text('Legen'),
      ),
    ];
  }

  /// Tafel über dem Tisch für Tausch, Startwurf und Wertung.
  Widget? _panel() {
    if (game.stage == TableStage.roundOver ||
        game.stage == TableStage.matchOver) {
      return TablePanel(
        child: _ResultPanel(
          game: game,
          matchOverActions: matchOverActions,
          nextRoundHint: nextRoundHint,
        ),
      );
    }
    if (game.roll case final roll?) {
      return TablePanel(
        maxWidth: 640,
        child: _RollPanel(game: game, roll: roll),
      );
    }
    if (game.effect case final effect?) {
      return TablePanel(
        child: _EffectPanel(game: game, effect: effect),
      );
    }
    if (game.demand case final demand?) {
      return TablePanel(
        child: _DemandPanel(game: game, demand: demand),
      );
    }
    if (game.question case final question?) {
      return TablePanel(
        maxWidth: 460,
        child: KroneQuestionPanel(game: game, question: question),
      );
    }
    if (game.readings.isNotEmpty) {
      return TablePanel(child: KroneReadingPanel(game: game));
    }
    if (game.showsExchange) {
      return TablePanel(child: _ExchangePanel(game: game));
    }
    return null;
  }

  SeatLook _seat(int player) {
    final title = game.titles?[player];
    final active = game.active == player;
    final satOut = game.satOut.contains(player);
    final passed = satOut || game.passed.contains(player);
    final locked = game.lockedFor(player);
    final lock = locked == 0 ? null : 'gesperrt: $locked';
    final place = game.places[player];
    final cards = game.handSizes[player];
    final name = game.nameOf(player);
    final score = game.scores[player];
    final note = game.noteOf(player);
    return SeatLook(
      name: name,
      line: note ?? lock ?? title?.label ?? '$score Pkt.',
      spoken: [
        name,
        ?title?.label,
        ?note,
        '$score Punkte',
        if (place != null) 'fertig auf Platz ${place + 1}' else '$cards Karten',
        if (locked > 0) 'gesperrt für ${KroneController.rounds(locked)}',
        if (passed && !satOut) 'passt',
        if (active) 'ist dran',
      ].join(', '),
      active: active,
      cards: cards,
      passed: passed,
      passedText: satOut ? 'gesperrt' : 'passt',
      place: place,
      sash: switch (title) {
        core.KroneTitle.king => const [
          KomColors.red,
          KomColors.paper,
          KomColors.red,
        ],
        core.KroneTitle.prince => const [
          KomColors.blue,
          KomColors.paper,
          KomColors.blue,
        ],
        _ => const [],
      },
      crown: title == core.KroneTitle.king,
    );
  }
}

/// Jeder mit seinem Würfel.
class _RollPanel extends StatelessWidget {
  const _RollPanel({required this.game, required this.roll});

  final KroneController game;
  final core.KroneRolled roll;

  @override
  Widget build(BuildContext context) {
    final best = game.rollSettled ? roll.best : const <int>[];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const PanelHeading('Wer beginnt?'),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          runSpacing: 8,
          children: [
            for (final MapEntry(key: p, :value) in roll.rolls.entries)
              SizedBox(
                width: 68,
                child: Column(
                  children: [
                    DieView(
                      // Ein neuer Wurf rollt neu, auch mit derselben Zahl.
                      key: ValueKey((roll, p)),
                      die: core.Die.d20,
                      value: value,
                      size: 60,
                      rollTime: game.rollTime,
                      highlighted: best.contains(p),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      game.nameOf(p),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: best.contains(p) ? KomColors.brass : null,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ExchangePanel extends StatelessWidget {
  const _ExchangePanel({required this.game});
  final KroneController game;

  @override
  Widget build(BuildContext context) {
    final tribute = game.tribute;
    final alms = game.alms;
    final titles = game.titles!;
    final receives = (tribute?.to ?? alms!.from) == KroneController.human;
    final partner = receives
        ? tribute?.from ?? alms!.to
        : tribute?.to ?? alms!.from;
    final who = '${game.nameOf(partner)} (${titles[partner].label})';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading('Du bist ${titles[KroneController.human].label}'),
        const SizedBox(height: 12),
        if (tribute != null)
          _row(
            receives ? 'Tribut von $who:' : 'Dein Tribut an $who:',
            tribute.cards!,
          ),
        const SizedBox(height: 12),
        if (alms != null)
          _row('Als Almosen bekommst du:', alms.cards!)
        else
          Text(
            receives
                ? 'Wähle eine Höhe für die Almosen. ${game.nameOf(partner)} '
                      'bekommt alle deine Karten davon.'
                : '${game.nameOf(partner)} sucht gerade aus, was du dafür '
                      'bekommst.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16),
          ),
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
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final c in cards)
            PlayingCard(
              card: c,
              width: cards.length > 5 ? 38 : 52,
              figure: game.figureOf(c),
            ),
        ],
      ),
    ],
  );
}

/// Kerkermeister oder Richter mit ihrem Würfel.
class _EffectPanel extends StatelessWidget {
  const _EffectPanel({required this.game, required this.effect});

  final KroneController game;
  final core.KroneEvent effect;

  @override
  Widget build(BuildContext context) {
    final (ability, die, value, what) = switch (effect) {
      core.KroneJailed(:final target, :final roll) => (
        core.KroneAbility.jailer,
        core.Die.d6,
        roll,
        'Gesperrt: ${game.nameOf(target)}',
      ),
      core.KroneBanned(:final card, :final roll) => (
        core.KroneAbility.judge,
        core.Die.d8,
        roll,
        'Verboten: ${kroneCardName(card)}',
      ),
      _ => throw ArgumentError.value(effect),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(ability.label),
        const SizedBox(height: 6),
        Text(what, style: const TextStyle(fontSize: 17)),
        const SizedBox(height: 10),
        DieView(
          key: ValueKey(effect),
          die: die,
          value: value,
          size: 72,
          rollTime: game.rollTime,
          highlighted: game.rollSettled,
        ),
        const SizedBox(height: 8),
        Text(
          game.rollSettled ? KroneController.rounds(value) : 'Wie lange?',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

/// Was der Zöllner dem Menschen gebracht oder genommen hat.
class _DemandPanel extends StatelessWidget {
  const _DemandPanel({required this.game, required this.demand});

  final KroneController game;
  final core.KroneDemanded demand;

  @override
  Widget build(BuildContext context) {
    final gets = demand.to == KroneController.human;
    final other = game.nameOf(gets ? demand.from : demand.to);
    Widget side(String text, core.Card card) => Column(
      children: [
        Text(text, style: const TextStyle(fontSize: 16)),
        const SizedBox(height: 8),
        PlayingCard(card: card, width: 60, figure: game.figureOf(card)),
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(gets ? 'Zöllner zu $other' : 'Zöllner von $other'),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            side('Du gibst', gets ? demand.collector : demand.cards!.single),
            side('Du bekommst', gets ? demand.cards!.single : demand.collector),
          ],
        ),
      ],
    );
  }
}

/// Was den Menschen gerade einschränkt: die eigene Sperre und verbotene
/// Karten, jeweils mit den Runden, die es noch dauert.
class _EffectsCorner extends StatelessWidget {
  const _EffectsCorner({required this.game});
  final KroneController game;

  @override
  Widget build(BuildContext context) {
    final locked = game.lockedFor(KroneController.human);
    final lines = [
      if (locked > 0) ('Du', locked),
      for (final MapEntry(key: card, value: left) in game.bans.entries)
        (kroneCardName(card), left),
    ];
    return Semantics(
      label: [
        for (final (what, left) in lines)
          '$what gesperrt für ${KroneController.rounds(left)}',
      ].join(', '),
      excludeSemantics: true,
      child: TableCorner(
        label: 'Gesperrt',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (what, left) in lines)
              Text(
                '$what: $left',
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                  color: KomColors.ink,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Der Verlauf der Runde, das Neueste zuerst.
class _Log extends StatelessWidget {
  const _Log(this.entries);
  final List<String> entries;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 20),
      const PanelHeading('Diese Runde'),
      const SizedBox(height: 8),
      for (final entry in entries.reversed)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Text(entry, style: const TextStyle(fontSize: 16)),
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

  final KroneController game;
  final List<Widget> matchOverActions;
  final String? nextRoundHint;

  @override
  Widget build(BuildContext context) {
    final over = game.stage == TableStage.matchOver;
    final leaders = game.leaders;
    final heading = switch (leaders) {
      _ when !over => 'Du bist ${game.titles![KroneController.human].label}',
      [KroneController.human] => 'Du gewinnst die Partie',
      [final p] => '${game.nameOf(p)} gewinnt die Partie',
      _ => 'Unentschieden',
    };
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

/// Alle Spieler mit Rang und Punkten.
class _ScoreTable extends StatelessWidget {
  const _ScoreTable({required this.game, required this.byScore});

  final KroneController game;

  /// Nach Punkten statt nach der letzten Platzierung sortieren.
  final bool byScore;

  @override
  Widget build(BuildContext context) {
    final scores = game.scores;
    final titles = game.titles;
    final order = [
      ...game.lastFinishOrder ?? [for (var p = 0; p < game.playerCount; p++) p],
    ];
    if (byScore) {
      final place = {for (final (i, p) in order.indexed) p: i};
      order.sort((a, b) {
        final byPoints = scores[b].compareTo(scores[a]);
        return byPoints != 0 ? byPoints : place[a]!.compareTo(place[b]!);
      });
    }
    const style = TextStyle(fontSize: 16);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final p in order)
          Container(
            decoration: BoxDecoration(
              color: p == KroneController.human
                  ? KomColors.brass.withValues(alpha: 0.18)
                  : null,
              borderRadius: BorderRadius.circular(6),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Row(
              children: [
                SizedBox(
                  width: 84,
                  child: Text(
                    game.nameOf(p),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Expanded(
                  child: Text(
                    titles?[p].label ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  ),
                ),
                if (!byScore && titles![p].points > 0)
                  Text(
                    '+${titles[p].points}',
                    style: style.copyWith(color: KomColors.brass),
                  ),
                SizedBox(
                  width: 58,
                  child: Text(
                    '${scores[p]} Pkt.',
                    textAlign: TextAlign.right,
                    style: style,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
