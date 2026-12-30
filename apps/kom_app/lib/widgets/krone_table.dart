import 'dart:math';

import 'package:card_core/card_core.dart' show tr;
import 'package:krone_core/krone_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../card_table_controller.dart';
import '../krone_controller.dart';
import '../theme.dart';
import 'die_view.dart';
import 'krone_figures.dart';
import 'krone_question.dart';
import 'player_picture.dart';
import 'playing_card.dart';
import 'round_log_sheet.dart';
import 'seat_view.dart';
import 'table_corner.dart';
import 'table_scaffold.dart';
import 'table_view.dart';

/// „Pack 3“ oder „den Packs 1, 2 und 3“.
String packsInWords(List<int> packs) => packs.length == 1
    ? tr('Pack ${packs.single}', 'pack ${packs.single}')
    : tr(
        'den Packs ${packs.take(packs.length - 1).join(', ')} '
            'und ${packs.last}',
        'packs ${packs.take(packs.length - 1).join(', ')} and ${packs.last}',
      );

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

  int get _human => game.human;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: game,
    builder: (context, _) => TableScaffold(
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
        seatLook: _seat,
        corners: [if (_hasEffects) _EffectsCorner(game: game)],
      ),
      panel: _panel(),
      scores: Column(
        children: [
          _ScoreTable(game: game, byScore: true),
          if (_effects case final effects when effects.isNotEmpty)
            _Lines(tr('Was gerade wirkt', 'Current effects'), effects),
          if (game.log.isNotEmpty)
            _Lines(tr('Diese Runde', 'This round'), game.log.reversed),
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

  /// Was auf einen selbst wirkt. Für Zuschauer steht alles beim Punktestand.
  bool get _hasEffects => !game.watching && _hasOwnEffects;

  bool get _hasOwnEffects =>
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
              '${game.nameOfCard(c)}${game.isClosed(c) ? tr(' (verdeckt)', ' (face down)') : ''}',
          ]
          case final all when all.isNotEmpty)
        '${game.nameOf(p)}: ${all.join(', ')}',
  ];

  String get _prompt {
    if (game.message case final message?) return message;
    if (game.question case final question?) {
      return kroneAsk(question, game.nameOf);
    }
    if (game.readings.isNotEmpty) {
      return tr('Was sollen die Karten sein?', 'What should the cards be?');
    }
    switch (game.stage) {
      case TableStage.returnCards:
        final n = game.selected.length;
        if (n == 0) {
          return tr('Wähle, was du verschenkst', 'Choose what you give away');
        }
        final rank = rankName(game.selected.first.rank);
        return n == 1
            ? tr('Deine einzige Karte: $rank', 'Your only card: $rank')
            : tr('Alle $n Karten: $rank', 'All $n cards: $rank');
      case TableStage.yourTurn:
        final toBeat = game.toBeat;
        if (toBeat == null) {
          return switch (game.situation.only) {
            null => tr('Du spielst an', 'You lead'),
            final card => tr(
              'Du spielst mit ${game.nameOfCard(card)} an',
              'You lead with ${game.nameOfCard(card)}',
            ),
          };
        }
        final over = rankName(toBeat.rank);
        if (game.situation.only case final card?) {
          if (game.lookOf(card) == core.KroneAbility.aftershock) {
            return tr(
              'Nachbeben: noch einmal stechen?',
              'Aftershock: beat once more?',
            );
          }
          return tr(
            'Gefesselt, nur mit ${game.nameOfCard(card)} über $over',
            'Shackled, only with ${game.nameOfCard(card)} above $over',
          );
        }
        if (game.situation.mustBeat) {
          return tr(
            'Du musst stechen, höher als $over',
            'You have to beat, higher than $over',
          );
        }
        if (game.situation.dragonOnly) {
          return tr(
            'Gesperrt, nur der Drache hilft',
            'Locked, only the dragon helps',
          );
        }
        if (game.situation.needsDragon) {
          return tr(
            'Hier hilft nur noch der Drache',
            'Only the dragon can help here',
          );
        }
        return '${_count(toBeat.size)} ${_height(toBeat.rank)}';
      default:
        if (game.canJumpIn) {
          return tr('Jägerin jetzt möglich', 'Huntress possible now');
        }
        final p = game.active;
        return p == null || p == _human
            ? ''
            : tr('${game.nameOf(p)} ist dran', "It's ${game.nameOf(p)}'s turn");
    }
  }

  /// Wie viele Karten es sein müssen, mit Feenhain oder Kaserne auch andere.
  String _count(int size) {
    final least = max(1, size - game.situation.aid);
    final most = size + game.situation.extra;
    return least < most
        ? tr('$least bis $most gleiche', '$least to $most of a kind')
        : size == 1
        ? tr('Eine Karte', 'One card')
        : tr('$size gleiche', '$size of a kind');
  }

  /// Wie hoch sie sein müssen, bei Turnierplatz und Stadtmauer anders.
  String _height(core.Rank rank) {
    final core.KroneSituation(:wall, :tilt) = game.situation;
    if (rank == core.Rank.joker) {
      return tr('über ${rankName(rank)}', 'above ${rankName(rank)}');
    }
    if (wall > 0) {
      return tr(
        'mindestens $wall über ${rankName(rank)}',
        'at least $wall above ${rankName(rank)}',
      );
    }
    return tilt > 0
        ? tr(
            'ab ${rankName(core.Rank.values[max(0, rank.index - tilt + 1)])}',
            'from ${rankName(core.Rank.values[max(0, rank.index - tilt + 1)])} '
                'upwards',
          )
        : tr('über ${rankName(rank)}', 'above ${rankName(rank)}');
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
          child: Text(tr('Schenken', 'Give away')),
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
          child: Text(tr('Verhindern', 'Prevent')),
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
        OutlinedButton(
          onPressed: game.rethink,
          child: Text(tr('Zurück', 'Back')),
        ),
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
        child: Text(tr('Passen', 'Pass')),
      ),
      const SizedBox(width: 10),
      FilledButton(
        onPressed: game.canPlay
            ? () {
                thumpHaptic(context);
                game.playSelected();
              }
            : null,
        child: Text(tr('Legen', 'Play')),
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
      line: note ?? status ?? title?.label ?? tr('$score Pkt.', '$score pts'),
      spoken: [
        name,
        ?title?.label,
        ?note,
        tr('$score Punkte', '$score points'),
        if (place != null)
          tr('fertig auf Platz ${place + 1}', 'finished in place ${place + 1}')
        else
          tr('$cards Karten', '$cards cards'),
        ...statuses.map(longStatus),
        for (final c in laid)
          '${game.isClosed(c) ? tr('verdeckt', 'face down') : tr('vor sich', 'in front of them')}: '
              '${game.nameOfCard(c)}',
        if (resting)
          tr('setzt aus', 'sits out')
        else if (passed && !satOut)
          tr('passt', 'passes'),
        if (active) tr('ist dran', 'to play'),
      ].join(', '),
      active: active,
      cards: cards,
      passed: passed,
      passedText: satOut
          ? tr('gesperrt', 'locked')
          : resting
          ? tr('setzt aus', 'sits out')
          : tr('passt', 'passes'),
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
  core.KroneMark.raised => tr(
    'Höhe +${status.amount}: ${status.rounds}',
    'Rank +${status.amount}: ${status.rounds}',
  ),
  core.KroneMark.lowered => tr(
    'Höhe −${status.amount}: ${status.rounds}',
    'Rank −${status.amount}: ${status.rounds}',
  ),
  core.KroneMark.leaden => tr(
    'Blei −${status.amount}',
    'Lead −${status.amount}',
  ),
  core.KroneMark.echoing => tr(
    'Bergecho: ${status.rounds}',
    'Echo: ${status.rounds}',
  ),
  core.KroneMark.silenced => tr(
    'machtlos: ${status.rounds}',
    'powerless: ${status.rounds}',
  ),
  core.KroneMark.immune => tr(
    'gefeit: ${status.rounds}',
    'immune: ${status.rounds}',
  ),
  core.KroneMark.presiding => tr(
    'Geheimrat: ${status.rounds}',
    'Adviser: ${status.rounds}',
  ),
  core.KroneMark.cowed => tr(
    'Hydra: noch ${status.amount}',
    'Hydra: ${status.amount} left',
  ),
  core.KroneMark.muted => tr(
    '${_suitOf(status)} zählt nicht: ${status.rounds}',
    'No ${_suitOf(status).toLowerCase()}: ${status.rounds}',
  ),
  core.KroneMark.sealed => tr(
    '${_rankOf(status)} verboten: ${status.rounds}',
    'No ${_rankOf(status)}: ${status.rounds}',
  ),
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
    core.KroneMark.muted => [
      tr('${_suitOf(status)} zählt nicht', '${_suitOf(status)} do not count'),
    ],
    core.KroneMark.sealed => [
      tr('${_rankOf(status)} verboten', '${_rankOf(status)} banned'),
    ],
    core.KroneMark.cowed => [
      tr(
        'ohne Fähigkeiten, bis die Hydra noch '
            '${status.amount == 1 ? 'eine' : '${status.amount}'} bekommt',
        'without abilities until the hydra gets '
            '${status.amount == 1 ? 'one' : '${status.amount}'} more',
      ),
    ],
    final mark => [
      if (status.amount > 0) tr('um ${status.amount}', '${status.amount}'),
      mark.label,
    ],
  },
  if (status.rounds > 0)
    tr(
      'für ${KroneController.rounds(status.rounds)}',
      'for ${KroneController.rounds(status.rounds)}',
    ),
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
          game.rollsForMask
              ? core.KroneAbility.nameless.label
              : tr('Wer beginnt?', 'Who starts?'),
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
    final receives = (tribute?.to ?? alms!.from) == game.human;
    final partner = receives
        ? tribute?.from ?? alms!.to
        : tribute?.to ?? alms!.from;
    final who = '${game.nameOf(partner)} (${titles[partner].label})';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelHeading(
          tr(
            'Du bist ${titles[game.human].label}',
            'You are ${titles[game.human].label}',
          ),
        ),
        const SizedBox(height: 12),
        if (tribute != null)
          _row(
            receives
                ? tr('Tribut von $who:', 'Tribute from $who:')
                : tr('Dein Tribut an $who:', 'Your tribute to $who:'),
            tribute.cards!,
          ),
        const SizedBox(height: 12),
        if (alms != null)
          _row(tr('Als Almosen bekommst du:', 'You get as alms:'), alms.cards!)
        else
          Text(
            receives
                ? tr(
                    'Wähle eine Höhe für die Almosen. ${game.nameOf(partner)} '
                        'bekommt alle deine Karten davon.',
                    'Choose a rank for the alms. ${game.nameOf(partner)} gets all your '
                        'cards of it.',
                  )
                : tr(
                    '${game.nameOf(partner)} sucht gerade aus, was du dafür '
                        'bekommst.',
                    '${game.nameOf(partner)} is choosing what you get in return.',
                  ),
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
      core.KroneAbility.echo || core.KroneAbility.blackCat => tr(
        '$by gegen '
            '${cast.target == game.human ? 'dich' : game.nameOf(cast.target!)}',
        '$by against '
            '${cast.target == game.human ? 'you' : game.nameOf(cast.target!)}',
      ),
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
        tr(
          'Gesperrt: ${game.nameOf(target)}',
          'Locked: ${game.nameOf(target)}',
        ),
      ),
      core.KroneBanned(:final card, :final roll, :final rounds) => (
        core.KroneAbility.judge,
        core.Die.d8,
        [roll],
        rounds,
        tr(
          'Verboten: ${game.nameOfCard(card)}',
          'Banned: ${game.nameOfCard(card)}',
        ),
      ),
      core.KroneWard(:final player, :final attack, :final roll) => (
        core.KroneAbility.ward,
        core.Die.d4,
        [roll],
        (effect as core.KroneWard).rounds,
        attack
            ? tr(
                'Fähigkeiten nur für: ${game.nameOf(player)}',
                'Abilities only for: ${game.nameOf(player)}',
              )
            : tr(
                'Vor Negativem geschützt: ${game.nameOf(player)}',
                'Safe from negatives: ${game.nameOf(player)}',
              ),
      ),
      core.KroneShielded(:final player, :final against, :final roll) => (
        core.KroneAbility.figurehead,
        core.Die.d4,
        [roll],
        core.kroneOneAsFive(roll),
        tr(
          '${game.nameOf(player)} wehrt ab: ${against.label}',
          '${game.nameOf(player)} fends off: ${against.label}',
        ),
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
      core.KroneAbility.goldenScepter => tr('höher', 'higher'),
      core.KroneAbility.schemer => tr('niedriger', 'lower'),
      _ => null,
    };
    // Hier sagt der Würfel nicht, wie lange.
    final (String, String)? outcome = switch (effect) {
      core.KroneCast(ability: core.KroneAbility.tavern, :final value) => (
        tr('Was wirkt?', 'What applies?'),
        switch (value) {
          1 => tr('Höher', 'Higher'),
          2 => tr('Mehr Karten', 'More cards'),
          _ => tr('Höher und mehr Karten', 'Higher and more cards'),
        },
      ),
      core.KroneCast(ability: core.KroneAbility.dungeon, :final target) => (
        tr('Wen trifft es?', 'Who is hit?'),
        game.nameOf(target!),
      ),
      final core.KroneCast cast when cast.ability == core.KroneAbility.sphinx =>
        (
          cast.player == game.human
              ? tr('Was trifft dich?', 'What hits you?')
              : tr(
                  'Was trifft ${game.nameOf(cast.player)}?',
                  'What hits ${game.nameOf(cast.player)}?',
                ),
          switch (cast.value) {
            1 => tr('Niedrigere Karten', 'Lower cards'),
            2 => tr('Zwei Karten weniger', 'Two cards fewer'),
            _ => tr('Keine Fähigkeiten', 'No abilities'),
          },
        ),
      core.KroneCast(ability: core.KroneAbility.secretSociety, :final roll) => (
        tr('Wie viele mehr?', 'How many more?'),
        tr(
          'Bis zu ${core.kroneOneAsFive(roll)} mehr',
          'Up to ${core.kroneOneAsFive(roll)} more',
        ),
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
              ? tr('Wie viel und wie lange?', 'How much and how long?')
              : change != null
              ? (game.rollSettled
                    ? tr('Um $rounds $change', '$rounds $change')
                    : tr('Um wie viel $change?', 'How much $change?'))
              : game.rollSettled
              ? '${doubled ? tr('Verdoppelt: ', 'Doubled: ') : ''}${KroneController.rounds(rounds)}'
              : ability == core.KroneAbility.gambler
              ? tr('Wen und wie lange?', 'Who and how long?')
              : tr('Wie lange?', 'How long?'),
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
        tr(
          'für ${gifts.player == game.human ? 'dich' : game.nameOf(gifts.player)}',
          'for '
              '${gifts.player == game.human ? 'you' : game.nameOf(gifts.player)}',
        ),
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
            tr(
              'von ${player == game.human ? 'dir' : game.nameOf(player)}',
              'by ${player == game.human ? 'you' : game.nameOf(player)}',
            ),
            if (target != null && target != player)
              tr(
                'gegen ${target == game.human ? 'dich' : game.nameOf(target)}',
                'against ${target == game.human ? 'you' : game.nameOf(target)}',
              ),
          ].join(' '),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17),
        ),
        if (game.canPrevent) ...[
          const SizedBox(height: 10),
          Text(
            tr(
              'Du kannst das mit dem Runenschild verhindern.',
              'You can prevent this with the rune shield.',
            ),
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
              semanticsLabel: tr(
                'Zeit für den Runenschild',
                'Time left for the rune shield',
              ),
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
    final gets = demand.to == game.human;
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
        PanelHeading(
          gets
              ? tr('Zöllner zu $other', 'Toll collector to $other')
              : tr('Zöllner von $other', 'Toll collector from $other'),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            side(
              tr('Du gibst', 'You give'),
              gets ? [demand.collector] : demand.cards!,
            ),
            side(
              tr('Du bekommst', 'You get'),
              gets ? demand.cards! : [demand.collector],
            ),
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
        _ when game.isClosed(card) => tr(': zu', ': closed'),
        core.KroneAbility.klabauter => tr(': Höhe −1', ': rank −1'),
        core.KroneAbility.darkMage || core.KroneAbility.masterBuilder => ': ×2',
        core.KroneAbility.scholar => tr(
          ': ${game.usesOf(card) ?? 0} von 2',
          ': ${game.usesOf(card) ?? 0} of 2',
        ),
        // Was darin liegt, steht eine Zeile höher.
        core.KroneAbility.treasury =>
          game.usesOf(card) == null ? tr(': leer', ': empty') : '',
        _ => switch (game.usesOf(card)) {
          null => '',
          final n when core.kroneLiesOpen(card) => tr(': noch $n', ': $n left'),
          final n => n > 1 ? ': $n×' : '',
        },
      };

  /// Dasselbe wie [_laidNote], ausgeschrieben.
  String _laidInWords(core.Card card) =>
      switch ((game.situation.ownAbilityOf(card), game.usesOf(card))) {
        _ when game.isClosed(card) => tr(', verdeckt', ', face down'),
        (core.KroneAbility.scholar, final n) => tr(
          ', kann ${n ?? 0} von 2 Fähigkeiten',
          ', knows ${n ?? 0} of 2 abilities',
        ),
        (core.KroneAbility.treasury, final n) => tr(
          ', mit ${n ?? 0} Karten',
          ', with ${n ?? 0} cards',
        ),
        (_, null) => '',
        (_, final n?) when core.kroneLiesOpen(card) => tr(
          ', noch ${KroneController.rounds(n)} Zeit',
          ', ${KroneController.rounds(n)} left',
        ),
        (_, final n?) => tr(', noch ${n}mal', ', $n more times'),
      };

  @override
  Widget build(BuildContext context) {
    final human = game.human;
    final stored = KroneController.inWords([
      for (final c in game.sortedHand)
        if (game.situation.stored.contains(c)) game.nameOfCard(c),
    ]);
    final lines = [
      if (game.situation.betrayed)
        (
          tr('Verräter: machtlos', 'Traitor: powerless'),
          tr(
            'mit dem Verräter auf der Hand nur negative Fähigkeiten',
            'only negative abilities while holding the traitor',
          ),
        ),
      for (final s in game.statusesOf(human)) (shortStatus(s), longStatus(s)),
      for (final MapEntry(key: card, value: left) in game.bans.entries)
        (
          tr(
            'Verbot ${game.nameOfCard(card)}: $left',
            'Ban ${game.nameOfCard(card)}: $left',
          ),
          tr(
            '${game.nameOfCard(card)} verboten für ${KroneController.rounds(left)}',
            '${game.nameOfCard(card)} banned for '
                '${KroneController.rounds(left)}',
          ),
        ),
      for (final MapEntry(key: card, value: amount) in game.lifted.entries)
        (
          '${cardName(card)}: ${amount < 0 ? '−' : '+'}${amount.abs()}',
          tr(
            '${cardName(card)} um ${amount.abs()} '
                '${amount < 0 ? 'niedriger' : 'höher'}',
            '${cardName(card)} ${amount.abs()} '
                '${amount < 0 ? 'lower' : 'higher'}',
          ),
        ),
      for (final MapEntry(key: card, value: n) in game.counting.entries)
        game.lookOf(card) == core.KroneAbility.phantom
            ? (
                tr('Phantom: noch $n', 'Phantom: $n left'),
                tr(
                  'das Phantom noch ${KroneController.rounds(n)}',
                  'the phantom for ${KroneController.rounds(n)} more',
                ),
              )
            : (
                tr(
                  'Sammlerin: ${n == 1 ? '1 Stich' : '$n Stiche'}',
                  'Collector: ${n == 1 ? '1 trick' : '$n tricks'}',
                ),
                tr(
                  'die Sammlerin zählt ${n == 1 ? 'einen Stich' : '$n Stiche'}',
                  'the collector counts ${n == 1 ? 'one trick' : '$n tricks'}',
                ),
              ),
      if (stored.isNotEmpty)
        (
          tr('Sicher: $stored', 'Safe: $stored'),
          tr('sicher verwahrt: $stored', 'safely stored: $stored'),
        ),
      for (final card in game.laidBy(human))
        (
          '${game.nameOfCard(card)}${_laidNote(card)}',
          tr(
            'vor dir: ${game.nameOfCard(card)}${_laidInWords(card)}',
            'in front of you: ${game.nameOfCard(card)}${_laidInWords(card)}',
          ),
        ),
    ];
    return Semantics(
      label: lines.map((l) => l.$2).join(', '),
      excludeSemantics: true,
      child: TableCorner(
        label: tr('Bei dir', 'On you'),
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
      _ when !over && game.watching => tr(
        'Runde ${game.roundNumber} ist vorbei',
        'Round ${game.roundNumber} is over',
      ),
      _ when !over => tr(
        'Du bist ${game.titles![game.human].label}',
        'You are ${game.titles![game.human].label}',
      ),
      [final p] when p == game.human => tr(
        'Du gewinnst die Partie',
        'You win the game',
      ),
      [final p] => tr(
        '${game.nameOf(p)} gewinnt die Partie',
        '${game.nameOf(p)} wins the game',
      ),
      _ => tr('Unentschieden', 'Draw'),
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
          ScoreRow(
            game: game,
            players: [p],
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
                  tr('${scores[p]} Pkt.', '${scores[p]} pts'),
                  textAlign: TextAlign.right,
                  style: style,
                ),
              ),
            ],
          ),
      ],
    );
  }
}
