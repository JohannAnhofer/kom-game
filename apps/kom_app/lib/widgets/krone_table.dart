import 'dart:math';

import 'package:krone_core/krone_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../card_table_controller.dart';
import '../krone_controller.dart';
import '../theme.dart';
import 'die_view.dart';
import 'krone_figures.dart';
import 'krone_question.dart';
import 'playing_card.dart';
import 'round_log_sheet.dart';
import 'seat_view.dart';
import 'table_corner.dart';
import 'table_scaffold.dart';
import 'table_view.dart';

/// „Pack 3“ oder „den Packs 1, 2 und 3“.
String packsInWords(List<int> packs) => packs.length == 1
    ? 'Pack ${packs.single}'
    : 'den Packs ${packs.take(packs.length - 1).join(', ')} '
          'und ${packs.last}';

/// Die Spielfläche einer Partie Kingsrush.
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
      onInspect: (card) => showKroneCard(
        context,
        card,
        game.lookOf(card)!,
        spent: game.isSpent(card),
        idle: game.isIdle(card),
        learned: game.situation.learned[card] ?? const [],
      ),
      actions: _actions(context),
      onLog: () => _showLog(context),
    ),
  );

  void _showLog(BuildContext context) =>
      showRoundLogs(context, game, 'Kingsrush', () => game.roundLogs);

  bool get _hasEffects =>
      game.bans.isNotEmpty ||
      game.lifted.isNotEmpty ||
      game.situation.betrayed ||
      game.situation.stored.isNotEmpty ||
      game.statusesOf(_human).isNotEmpty ||
      game.counting.isNotEmpty ||
      game.laidBy(_human).isNotEmpty;

  /// Je Spieler eine Zeile mit allem, was auf ihn wirkt und vor ihm liegt.
  List<String> get _effects => [
    for (var p = 0; p < game.playerCount; p++)
      if ([
            ...game.statusesOf(p).map(longStatus),
            for (final c in game.laidBy(p))
              '${game.nameOfCard(c)}${game.isClosed(c) ? ' (verdeckt)' : ''}',
          ]
          case final all when all.isNotEmpty)
        '${game.nameOf(p)}: ${all.join(', ')}',
  ];

  String get _prompt {
    if (game.message case final message?) return message;
    if (game.question case final question?) {
      return kroneAsk(question, game.nameOf);
    }
    if (game.readings.isNotEmpty) return 'Was sollen die Karten sein?';
    switch (game.stage) {
      case TableStage.returnCards:
        final n = game.selected.length;
        if (n == 0) return 'Wähle, was du verschenkst';
        final rank = rankName(game.selected.first.rank);
        return n == 1 ? 'Deine einzige Karte: $rank' : 'Alle $n Karten: $rank';
      case TableStage.yourTurn:
        final toBeat = game.toBeat;
        if (toBeat == null) {
          return switch (game.situation.only) {
            null => 'Du spielst an',
            final card => 'Du spielst mit ${game.nameOfCard(card)} an',
          };
        }
        final over = rankName(toBeat.rank);
        if (game.situation.only case final card?) {
          if (game.lookOf(card) == core.KroneAbility.aftershock) {
            return 'Nachbeben: noch einmal stechen?';
          }
          return 'Gefesselt, nur mit ${game.nameOfCard(card)} über $over';
        }
        if (game.situation.mustBeat) {
          return 'Du musst stechen, höher als $over';
        }
        if (game.situation.dragonOnly) {
          final help = {
            for (final c in game.playableCards)
              if (game.lookOf(c) case final ability?
                  when const {
                    core.KroneAbility.dragon,
                    core.KroneAbility.rebel,
                  }.contains(ability))
                ability,
          };
          return switch (help.toList()) {
            [core.KroneAbility.rebel] => 'Gesperrt, nur die Rebellin hilft',
            [_, _] => 'Gesperrt, nur Drache oder Rebellin',
            _ => 'Gesperrt, nur der Drache hilft',
          };
        }
        if (game.situation.needsDragon) return 'Hier hilft nur noch der Drache';
        return '${_count(toBeat.size)} ${_height(toBeat.rank)}';
      default:
        if (game.canJumpIn) return 'Jägerin jetzt möglich';
        final p = game.active;
        return p == null || p == _human ? '' : '${game.nameOf(p)} ist dran';
    }
  }

  /// Wie viele Karten es sein müssen, mit Feenhain oder Kaserne auch andere.
  String _count(int size) {
    final least = max(1, size - game.situation.aid);
    final most = size + game.situation.extra;
    return least < most
        ? '$least bis $most gleiche'
        : size == 1
        ? 'Eine Karte'
        : '$size gleiche';
  }

  /// Wie hoch sie sein müssen, bei Turnierplatz und Stadtmauer anders.
  String _height(core.Rank rank) {
    final core.KroneSituation(:wall, :tilt) = game.situation;
    if (rank == core.Rank.joker) return 'über ${rankName(rank)}';
    if (wall > 0) return 'mindestens $wall über ${rankName(rank)}';
    return tilt > 0
        ? 'ab ${rankName(core.Rank.values[max(0, rank.index - tilt + 1)])}'
        : 'über ${rankName(rank)}';
  }

  List<Widget> _actions(BuildContext context) {
    if (game.stage == TableStage.roundOver ||
        game.stage == TableStage.matchOver) {
      return [LogButton(onPressed: () => _showLog(context))];
    }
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
    if (game.canPrevent) {
      return [
        FilledButton(
          onPressed: () {
            thumpHaptic(context);
            game.prevent();
          },
          child: const Text('Verhindern'),
        ),
      ];
    }
    if (game.question case final question?) {
      final (no, yes) = kroneAnswers(question);
      return [
        if (question.optional && no.isNotEmpty) ...[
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
    if (game.opening && game.stage != TableStage.yourTurn && !game.canJumpIn) {
      return const [];
    }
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
    if (game.announced case final announced?) {
      return TablePanel(
        child: _AnnouncedPanel(
          key: ObjectKey(announced),
          game: game,
          announced: announced,
        ),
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
        for (final c in laid)
          '${game.isClosed(c) ? 'verdeckt' : 'vor sich'}: '
              '${game.nameOfCard(c)}',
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
      signs: [
        for (final c in laid)
          if (!game.isClosed(c)) kroneIcon(game.lookOf(c)!),
      ],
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
  core.KroneMark.leaden => 'Blei −${status.amount}',
  core.KroneMark.echoing => 'Bergecho: ${status.rounds}',
  core.KroneMark.silenced => 'machtlos: ${status.rounds}',
  core.KroneMark.immune => 'gefeit: ${status.rounds}',
  core.KroneMark.presiding => 'Geheimrat: ${status.rounds}',
  core.KroneMark.cowed => 'Hydra: noch ${status.amount}',
  core.KroneMark.muted => '${_suitOf(status)} zählt nicht: ${status.rounds}',
  core.KroneMark.sealed => '${_rankOf(status)} verboten: ${status.rounds}',
  _ when status.rounds == 0 => status.mark.label,
  _ => '${status.mark.label}: ${status.rounds}',
};

String _suitOf(core.KroneStatus status) =>
    suitName(core.Suit.values[status.amount]);

String _rankOf(core.KroneStatus status) =>
    rankName(core.Rank.values[status.amount]);

/// „gesperrt für 2 Runden“ oder „um 3 niedriger für eine Runde“.
String longStatus(core.KroneStatus status) => [
  ...switch (status.mark) {
    core.KroneMark.muted => ['${_suitOf(status)} zählt nicht'],
    core.KroneMark.sealed => ['${_rankOf(status)} verboten'],
    core.KroneMark.cowed => [
      'ohne Fähigkeiten, bis die Hydra noch '
          '${status.amount == 1 ? 'eine' : '${status.amount}'} bekommt',
    ],
    final mark => [if (status.amount > 0) 'um ${status.amount}', mark.label],
  },
  if (status.rounds > 0) 'für ${KroneController.rounds(status.rounds)}',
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
        PanelHeading(
          game.rollsForMask ? core.KroneAbility.nameless.label : 'Wer beginnt?',
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          runSpacing: 8,
          children: [
            for (final MapEntry(key: p, :value) in roll.rolls.entries)
              _PlayerDie(
                // Ein neuer Wurf rollt neu, auch mit derselben Zahl.
                key: ValueKey((roll, p)),
                game: game,
                player: p,
                die: core.Die.d20,
                value: value,
                highlighted: best.contains(p),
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

  /// Worum es bei [cast] geht.
  String _castTarget(core.KroneCast cast) {
    final by = game.nameOf(cast.player);
    return switch (cast.ability) {
      core.KroneAbility.coiner =>
        '$by: ${suitName(core.Suit.values[cast.value!])}',
      core.KroneAbility.banSeal =>
        '$by: ${rankName(core.Rank.values[cast.value!])}',
      core.KroneAbility.shackle =>
        '${game.nameOf(cast.target!)}: ${game.nameOfCard(cast.card!)}',
      core.KroneAbility.secretSociety => '$by: ${game.nameOfCard(cast.card!)}',
      core.KroneAbility.echo || core.KroneAbility.blackCat =>
        '$by gegen '
            '${cast.target == KroneController.human ? 'dich' : game.nameOf(cast.target!)}',
      core.KroneAbility.goldenScepter || core.KroneAbility.schemer =>
        '${game.nameOf(cast.target ?? cast.player)}: '
            '${game.nameOfCard(cast.card!)}',
      _ => by,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (effect case final core.KroneGiftsRolled gifts) {
      return _GiftsPanel(game: game, gifts: gifts);
    }
    final (ability, die, dice, rounds, what) = switch (effect) {
      final core.KroneCast cast => (
        cast.ability,
        switch (cast.ability) {
          core.KroneAbility.gambler || core.KroneAbility.phantom => core.Die.d6,
          core.KroneAbility.dungeon => core.kroneDungeonDie(game.playerCount),
          _ => core.Die.d4,
        },
        [cast.roll],
        cast.rounds == 0 ? core.kroneOneAsFive(cast.roll) : cast.rounds,
        _castTarget(cast),
      ),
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
        'Verboten: ${game.nameOfCard(card)}',
      ),
      core.KroneWard(:final player, :final attack, :final roll) => (
        core.KroneAbility.ward,
        core.Die.d4,
        [roll],
        (effect as core.KroneWard).rounds,
        attack
            ? 'Fähigkeiten nur für: ${game.nameOf(player)}'
            : 'Vor Negativem geschützt: ${game.nameOf(player)}',
      ),
      core.KroneShielded(:final player, :final against, :final roll) => (
        core.KroneAbility.figurehead,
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
    final change = switch (ability) {
      core.KroneAbility.goldenScepter => 'höher',
      core.KroneAbility.schemer => 'niedriger',
      _ => null,
    };
    // Hier sagt der Würfel nicht, wie lange.
    final (String, String)? outcome = switch (effect) {
      core.KroneCast(ability: core.KroneAbility.tavern, :final value) => (
        'Was wirkt?',
        switch (value) {
          1 => 'Höher',
          2 => 'Mehr Karten',
          _ => 'Höher und mehr Karten',
        },
      ),
      core.KroneCast(ability: core.KroneAbility.dungeon, :final target) => (
        'Wen trifft es?',
        game.nameOf(target!),
      ),
      core.KroneCast(ability: core.KroneAbility.sphinx, :final value) => (
        'Was trifft dich?',
        switch (value) {
          1 => 'Niedrigere Karten',
          2 => 'Zwei Karten weniger',
          _ => 'Keine Fähigkeiten',
        },
      ),
      core.KroneCast(ability: core.KroneAbility.secretSociety, :final roll) => (
        'Wie viele mehr?',
        'Bis zu ${core.kroneOneAsFive(roll)} mehr',
      ),
      _ => null,
    };
    // So lange wäre es ohne die Schwarzmagierin.
    final plain = switch (ability) {
      core.KroneAbility.gambler => dice.single.isOdd ? 1 : 2,
      core.KroneAbility.banSeal ||
      core.KroneAbility.blackCat ||
      core.KroneAbility.secretPassage ||
      core.KroneAbility.echo ||
      core.KroneAbility.ironDwarf ||
      core.KroneAbility.pitLord => core.kroneOneAsFive(dice.single),
      _ => dice.first,
    };
    // Bei der Galionsfigur zählt 1 als 5, verdoppelt wird sie nie.
    final doubled = ability.doubles && rounds != null && rounds > plain;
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
          outcome != null
              ? (game.rollSettled ? outcome.$2 : outcome.$1)
              : rounds == null
              ? 'Wie viel und wie lange?'
              : change != null
              ? (game.rollSettled
                    ? 'Um $rounds $change'
                    : 'Um wie viel $change?')
              : game.rollSettled
              ? '${doubled ? 'Verdoppelt: ' : ''}${KroneController.rounds(rounds)}'
              : ability == core.KroneAbility.gambler
              ? 'Wen und wie lange?'
              : 'Wie lange?',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

/// Wie viele Karten jeder beim Füllhorn schenkt.
class _GiftsPanel extends StatelessWidget {
  const _GiftsPanel({required this.game, required this.gifts});

  final KroneController game;
  final core.KroneGiftsRolled gifts;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      PanelHeading(core.KroneAbility.cornucopia.label),
      const SizedBox(height: 6),
      Text(
        'für ${gifts.player == KroneController.human ? 'dich' : game.nameOf(gifts.player)}',
        style: const TextStyle(fontSize: 17),
      ),
      const SizedBox(height: 10),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 4,
        runSpacing: 8,
        children: [
          for (final MapEntry(key: p, :value) in gifts.rolls.entries)
            _PlayerDie(
              key: ValueKey((gifts, p)),
              game: game,
              player: p,
              die: core.Die.d4,
              value: value,
              highlighted: false,
            ),
        ],
      ),
    ],
  );
}

/// Der Würfel eines Spielers mit seinem Namen.
class _PlayerDie extends StatelessWidget {
  const _PlayerDie({
    super.key,
    required this.game,
    required this.player,
    required this.die,
    required this.value,
    required this.highlighted,
  });

  final KroneController game;
  final int player;
  final core.Die die;
  final int value;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 68,
    child: Column(
      children: [
        DieView(
          die: die,
          value: value,
          size: 60,
          rollTime: game.rollTime,
          highlighted: highlighted,
        ),
        const SizedBox(height: 2),
        Text(
          game.nameOf(player),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: highlighted ? KomColors.brass : null,
          ),
        ),
      ],
    ),
  );
}

/// Was gleich geschieht, mit der Zeit, die für den Runenschild noch bleibt.
class _AnnouncedPanel extends StatelessWidget {
  const _AnnouncedPanel({
    super.key,
    required this.game,
    required this.announced,
  });

  final KroneController game;
  final core.KroneAnnounced announced;

  @override
  Widget build(BuildContext context) {
    final core.KroneAnnounced(:player, :ability, :target) = announced;
    // Quer ist auf dem Handy unter dem Bild kein Platz mehr für Text.
    final beside = MediaQuery.sizeOf(context).height < 480;
    final picture = FigurePicture(
      CardFigure(
        name: ability.label,
        icon: kroneIcon(ability),
        picture: kronePicture(ability),
      ),
      width: beside ? 72 : 88,
    );
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(ability.label),
        const SizedBox(height: 8),
        if (!beside) ...[picture, const SizedBox(height: 8)],
        Text(
          [
            'von ${player == KroneController.human ? 'dir' : game.nameOf(player)}',
            if (target != null && target != player)
              'gegen ${target == KroneController.human ? 'dich' : game.nameOf(target)}',
          ].join(' '),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17),
        ),
        if (game.canPrevent) ...[
          const SizedBox(height: 10),
          const Text(
            'Du kannst das mit dem Runenschild verhindern.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 10),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 1, end: 0),
            duration: game.announceTime,
            builder: (context, left, _) => LinearProgressIndicator(
              value: left,
              minHeight: 6,
              color: KomColors.brass,
              backgroundColor: KomColors.ink,
              borderRadius: BorderRadius.circular(3),
              semanticsLabel: 'Zeit für den Runenschild',
            ),
          ),
        ],
      ],
    );
    if (!beside) return text;
    return Row(
      children: [
        picture,
        const SizedBox(width: 14),
        Expanded(child: text),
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

  String _laidNote(core.Card card) =>
      switch (game.situation.ownAbilityOf(card)) {
        _ when game.isClosed(card) => ': zu',
        core.KroneAbility.klabauter => ': Höhe −1',
        core.KroneAbility.darkMage || core.KroneAbility.masterBuilder => ': ×2',
        core.KroneAbility.scholar => ': ${game.usesOf(card) ?? 0} von 2',
        // Was darin liegt, steht eine Zeile höher.
        core.KroneAbility.treasury => game.usesOf(card) == null ? ': leer' : '',
        _ => switch (game.usesOf(card)) {
          null => '',
          final n when core.kroneLiesOpen(card) => ': noch $n',
          final n => n > 1 ? ': $n×' : '',
        },
      };

  /// Dasselbe wie [_laidNote], ausgeschrieben.
  String _laidInWords(core.Card card) =>
      switch ((game.situation.ownAbilityOf(card), game.usesOf(card))) {
        _ when game.isClosed(card) => ', verdeckt',
        (core.KroneAbility.scholar, final n) =>
          ', kann ${n ?? 0} von 2 Fähigkeiten',
        (core.KroneAbility.treasury, final n) => ', mit ${n ?? 0} Karten',
        (_, null) => '',
        (_, final n?) when core.kroneLiesOpen(card) =>
          ', noch ${KroneController.rounds(n)} Zeit',
        (_, final n?) => ', noch ${n}mal',
      };

  @override
  Widget build(BuildContext context) {
    const human = KroneController.human;
    final stored = KroneController.inWords([
      for (final c in game.sortedHand)
        if (game.situation.stored.contains(c)) game.nameOfCard(c),
    ]);
    final lines = [
      if (game.situation.betrayed)
        (
          'Verräter: machtlos',
          'mit dem Verräter auf der Hand nur negative Fähigkeiten',
        ),
      for (final s in game.statusesOf(human)) (shortStatus(s), longStatus(s)),
      for (final MapEntry(key: card, value: left) in game.bans.entries)
        (
          'Verbot ${game.nameOfCard(card)}: $left',
          '${game.nameOfCard(card)} verboten für ${KroneController.rounds(left)}',
        ),
      for (final MapEntry(key: card, value: amount) in game.lifted.entries)
        (
          '${cardName(card)}: ${amount < 0 ? '−' : '+'}${amount.abs()}',
          '${cardName(card)} um ${amount.abs()} '
              '${amount < 0 ? 'niedriger' : 'höher'}',
        ),
      for (final MapEntry(key: card, value: n) in game.counting.entries)
        game.lookOf(card) == core.KroneAbility.phantom
            ? (
                'Phantom: noch $n',
                'das Phantom noch ${KroneController.rounds(n)}',
              )
            : (
                'Sammlerin: ${n == 1 ? '1 Stich' : '$n Stiche'}',
                'die Sammlerin zählt ${n == 1 ? 'einen Stich' : '$n Stiche'}',
              ),
      if (stored.isNotEmpty) ('Sicher: $stored', 'sicher verwahrt: $stored'),
      for (final card in game.laidBy(human))
        (
          '${game.nameOfCard(card)}${_laidNote(card)}',
          'vor dir: ${game.nameOfCard(card)}${_laidInWords(card)}',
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
