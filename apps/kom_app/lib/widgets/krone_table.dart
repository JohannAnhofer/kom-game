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
          if (_effects case final effects when effects.isNotEmpty)
            _Lines('Was gerade wirkt', effects),
          if (game.log.isNotEmpty) _Lines('Diese Runde', game.log.reversed),
        ],
      ),
      prompt: _prompt,
      onInspect: (card) =>
          showKroneCard(context, card, spent: game.isSpent(card)),
      actions: _actions(context),
    ),
  );

  bool get _hasEffects =>
      game.bans.isNotEmpty ||
      game.statusesOf(_human).isNotEmpty ||
      game.laidBy(_human).isNotEmpty;

  /// Je Spieler eine Zeile mit allem, was auf ihn wirkt und vor ihm liegt.
  List<String> get _effects => [
    for (var p = 0; p < game.playerCount; p++)
      if ([
            ...game.statusesOf(p).map(longStatus),
            ...game.laidBy(p).map(kroneCardName),
          ]
          case final all when all.isNotEmpty)
        '${game.nameOf(p)}: ${all.join(', ')}',
  ];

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
        if (game.situation.mustBeat) {
          return 'Du musst stechen, höher als $over';
        }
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
      final (no, yes) = kroneAnswers(question);
      return [
        if (question.optional) ...[
          OutlinedButton(
            onPressed: () {
              tickHaptic(context);
              game.decline();
            },
            child: Text(no),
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
          child: Text(yes),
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
    if (game.reveal case final reveal?) {
      return TablePanel(
        child: _RevealPanel(game: game, reveal: reveal),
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
    final resting = game.resting.contains(player);
    final passed = satOut || resting || game.passed.contains(player);
    final statuses = game.statusesOf(player);
    final status = statuses.map(shortStatus).firstOrNull;
    final laid = game.laidBy(player);
    final place = game.places[player];
    final cards = game.handSizes[player];
    final name = game.nameOf(player);
    final score = game.scores[player];
    final note = game.noteOf(player);
    return SeatLook(
      name: name,
      line: note ?? status ?? title?.label ?? '$score Pkt.',
      spoken: [
        name,
        ?title?.label,
        ?note,
        '$score Punkte',
        if (place != null) 'fertig auf Platz ${place + 1}' else '$cards Karten',
        ...statuses.map(longStatus),
        for (final c in laid) 'vor sich: ${kroneCardName(c)}',
        if (resting) 'setzt aus' else if (passed && !satOut) 'passt',
        if (active) 'ist dran',
      ].join(', '),
      active: active,
      cards: cards,
      passed: passed,
      passedText: satOut
          ? 'gesperrt'
          : resting
          ? 'setzt aus'
          : 'passt',
      signs: [for (final c in laid) kroneIcon(core.kroneAbilityOf(c)!)],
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

/// „gesperrt: 2“ oder „Höhe −3: 1“.
String shortStatus(core.KroneStatus status) => switch (status.mark) {
  core.KroneMark.raised => 'Höhe +${status.amount}: ${status.rounds}',
  core.KroneMark.lowered => 'Höhe −${status.amount}: ${status.rounds}',
  core.KroneMark.silenced => 'machtlos: ${status.rounds}',
  core.KroneMark.immune => 'gefeit: ${status.rounds}',
  _ => '${status.mark.label}: ${status.rounds}',
};

/// „gesperrt für 2 Runden“ oder „um 3 niedriger für eine Runde“.
String longStatus(core.KroneStatus status) => [
  if (status.amount > 0) 'um ${status.amount}',
  status.mark.label,
  'für ${KroneController.rounds(status.rounds)}',
].join(' ');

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

/// Eine Fähigkeit mit ihren Würfeln.
class _EffectPanel extends StatelessWidget {
  const _EffectPanel({required this.game, required this.effect});

  final KroneController game;
  final core.KroneEvent effect;

  @override
  Widget build(BuildContext context) {
    final (ability, die, dice, rounds, what) = switch (effect) {
      core.KroneJailed(:final ability, :final target, :final roll) => (
        ability,
        ability == core.KroneAbility.jailer ? core.Die.d6 : core.Die.d4,
        [roll],
        (effect as core.KroneJailed).rounds,
        'Gesperrt: ${game.nameOf(target)}',
      ),
      core.KroneBanned(:final card, :final roll, :final rounds) => (
        core.KroneAbility.judge,
        core.Die.d8,
        [roll],
        rounds,
        'Verboten: ${kroneCardName(card)}',
      ),
      core.KroneEmber(:final player, :final attack, :final roll) => (
        core.KroneAbility.ember,
        core.Die.d4,
        [roll],
        (effect as core.KroneEmber).rounds,
        attack
            ? 'Fähigkeiten nur für: ${game.nameOf(player)}'
            : 'Vor Negativem geschützt: ${game.nameOf(player)}',
      ),
      core.KroneShielded(:final player, :final against, :final roll) => (
        core.KroneAbility.shieldmaiden,
        core.Die.d4,
        [roll],
        core.kroneOneAsFive(roll),
        '${game.nameOf(player)} wehrt ab: ${against.label}',
      ),
      core.KroneThrown(:final player, :final ability, :final dice) => (
        ability,
        core.Die.d4,
        dice,
        null,
        game.nameOf(player),
      ),
      _ => throw ArgumentError.value(effect),
    };
    // Bei der Schildmaid zählt 1 als 5, verdoppelt wird sie nie.
    final doubled = ability.doubles && rounds != null && rounds > dice.single;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(ability.label),
        const SizedBox(height: 6),
        Text(
          what,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          children: [
            for (final (i, value) in dice.indexed)
              DieView(
                key: ValueKey((effect, i)),
                die: die,
                value: value,
                size: 72,
                rollTime: game.rollTime,
                highlighted: game.rollSettled,
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          rounds == null
              ? 'Wie viel und wie lange?'
              : game.rollSettled
              ? '${doubled ? 'Verdoppelt: ' : ''}${KroneController.rounds(rounds)}'
              : 'Wie lange?',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

/// Karten, die eine Fähigkeit zeigt.
class _RevealPanel extends StatelessWidget {
  const _RevealPanel({required this.game, required this.reveal});

  final KroneController game;
  final KroneReveal reveal;

  @override
  Widget build(BuildContext context) {
    final cards = reveal.cards;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(reveal.title),
        const SizedBox(height: 8),
        Text(
          reveal.text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16),
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final c in cards)
              PlayingCard(
                card: c,
                width: cards.length > 10 ? 32 : 46,
                figure: game.figureOf(c),
              ),
          ],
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
    Widget side(String text, List<core.Card> cards) => Column(
      children: [
        Text(text, style: const TextStyle(fontSize: 16)),
        const SizedBox(height: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            for (final card in cards)
              PlayingCard(card: card, width: 60, figure: game.figureOf(card)),
          ],
        ),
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
            side('Du gibst', gets ? [demand.collector] : demand.cards!),
            side('Du bekommst', gets ? demand.cards! : [demand.collector]),
          ],
        ),
      ],
    );
  }
}

/// Was gerade auf den Menschen wirkt, mit den Runden, die es noch dauert,
/// verbotene Karten und was offen vor ihm liegt.
class _EffectsCorner extends StatelessWidget {
  const _EffectsCorner({required this.game});
  final KroneController game;

  @override
  Widget build(BuildContext context) {
    const human = KroneController.human;
    final lines = [
      for (final s in game.statusesOf(human)) (shortStatus(s), longStatus(s)),
      for (final MapEntry(key: card, value: left) in game.bans.entries)
        (
          'Verbot ${kroneCardName(card)}: $left',
          '${kroneCardName(card)} verboten für ${KroneController.rounds(left)}',
        ),
      for (final card in game.laidBy(human))
        (
          core.kroneLiesOpen(card)
              ? '${kroneCardName(card)}: Höhe −1'
              : KroneController.isAlchemist(card)
              ? '${kroneCardName(card)}: ×2'
              : kroneCardName(card),
          'vor dir: ${kroneCardName(card)}',
        ),
    ];
    return Semantics(
      label: lines.map((l) => l.$2).join(', '),
      excludeSemantics: true,
      child: TableCorner(
        label: 'Bei dir',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (short, _) in lines)
              Text(
                short,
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

/// Ein Abschnitt unter dem Punktestand.
class _Lines extends StatelessWidget {
  const _Lines(this.heading, this.lines);
  final String heading;
  final Iterable<String> lines;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 20),
      PanelHeading(heading),
      const SizedBox(height: 8),
      for (final line in lines)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Text(line, style: const TextStyle(fontSize: 16)),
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
