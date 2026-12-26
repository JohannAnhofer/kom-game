import 'package:krone_core/krone_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../krone_controller.dart';
import '../theme.dart';
import 'playing_card.dart';
import 'table_scaffold.dart';

/// Die Frage in einer Zeile.
String kroneAsk(core.KroneQuestion question) => switch (question.ability) {
  _ when question.isGift =>
    question.count == 1
        ? 'Welche Karte gibst du?'
        : 'Welche ${question.count} Karten gibst du?',
  core.KroneAbility.huntress => 'Wen überspringst du?',
  core.KroneAbility.jailer => 'Wen sperrst du?',
  core.KroneAbility.collector => 'Wem gibst du den Zöllner?',
  core.KroneAbility.judge => 'Welche Karte verbietest du?',
  core.KroneAbility.thief => 'Nimmst du eine Karte?',
  core.KroneAbility.revenant => 'Was nimmst du zurück?',
  _ => 'Nutzt du die Fähigkeit?',
};

/// Der Mensch muss etwas entscheiden: wen oder was eine Fähigkeit trifft oder
/// welche von gleich hohen Karten er abgibt.
class KroneQuestionPanel extends StatelessWidget {
  const KroneQuestionPanel({
    super.key,
    required this.game,
    required this.question,
  });

  final KroneController game;
  final core.KroneQuestion question;

  static String _hint(core.KroneQuestion question) =>
      switch (question.ability) {
        core.KroneAbility.huntress =>
          'Alle bis zum gewählten Spieler setzen in diesem Stich und in der '
              'Runde darauf aus.',
        core.KroneAbility.jailer =>
          'Der Sechser-Würfel zeigt, wie viele Runden er aussetzt.',
        core.KroneAbility.collector => 'Du bekommst dafür seine höchste Karte.',
        core.KroneAbility.judge =>
          'Der Achter-Würfel zeigt, wie viele Runden sie niemand legen darf.',
        core.KroneAbility.revenant when question.single.isNotEmpty =>
          'Den Wiedergänger, deine Könige und eine Karte der anderen.',
        core.KroneAbility.revenant => 'Er wurde gestochen, darf aber zurück.',
        _ => 'Du darfst eine Karte aus dem Stich nehmen.',
      };

  /// Was [to] bekommt.
  String _demand(int to) {
    final tied = question.cards.first.rank;
    final sure = [
      if (question.ability == null)
        for (final c in game.sortedHand.reversed)
          if (c.rank > tied) core.kroneAbilityOf(c)?.label ?? cardName(c),
    ];
    final count = question.count == 1 ? 'eine' : '${question.count}';
    return [
      if (question.ability == null)
        '${game.nameOf(to)} bekommt deine höchsten Karten.'
      else
        '${game.nameOf(to)} schickt ihn dir und bekommt deine höchste Karte.',
      if (sure.isEmpty)
        'Wähle $count von den gleich hohen.'
      else
        '${KroneController.inWords(sure)} ist dabei, wähle noch $count.',
    ].join(' ');
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      PanelHeading(question.ability?.label ?? 'Dein Tribut'),
      const SizedBox(height: 6),
      Text(
        question.to == null ? _hint(question) : _demand(question.to!),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16, height: 1.25),
      ),
      const SizedBox(height: 12),
      if (question.players.isNotEmpty)
        _players(context)
      else if (question.ability == core.KroneAbility.judge)
        _CardPicker(game: game, question: question)
      else
        _CardChoices(game: game, cards: question.cards.indexed),
    ],
  );

  Widget _players(BuildContext context) {
    final upTo = question.ability == core.KroneAbility.huntress;
    final chosen = game.choices.firstOrNull;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final (i, p) in question.players.indexed)
          _Choice(
            text: '${game.nameOf(p)} (${game.handSizes[p]})',
            selected: chosen != null && (upTo ? i <= chosen : i == chosen),
            onTap: () {
              tickHaptic(context);
              game.choose(i);
            },
          ),
      ],
    );
  }
}

/// Karten zum Antippen, jeweils mit ihrer Nummer in der Frage.
class _CardChoices extends StatelessWidget {
  const _CardChoices({required this.game, required this.cards});

  final KroneController game;
  final Iterable<(int, core.Card)> cards;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (i, c) in cards)
        Semantics(
          button: true,
          selected: game.choices.contains(i),
          label: [cardName(c), ?game.figureOf(c)?.name].join(', '),
          child: GestureDetector(
            onTap: () {
              tickHaptic(context);
              game.choose(i);
            },
            child: PlayingCard(
              card: c,
              width: 50,
              selected: game.choices.contains(i),
              figure: game.figureOf(c),
            ),
          ),
        ),
    ],
  );
}

/// Eine von vielen Karten: zuerst die Höhe, dann die Karte.
class _CardPicker extends StatefulWidget {
  const _CardPicker({required this.game, required this.question});

  final KroneController game;
  final core.KroneQuestion question;

  @override
  State<_CardPicker> createState() => _CardPickerState();
}

class _CardPickerState extends State<_CardPicker> {
  late core.Rank _rank = widget.question.cards.last.rank;

  @override
  Widget build(BuildContext context) {
    final cards = widget.question.cards;
    final ranks = {for (final c in cards) c.rank};
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 0,
          children: [
            for (final rank in ranks)
              _Choice(
                text: rank.label,
                selected: rank == _rank,
                onTap: () {
                  tickHaptic(context);
                  setState(() => _rank = rank);
                },
              ),
          ],
        ),
        const SizedBox(height: 10),
        _CardChoices(
          game: widget.game,
          cards: cards.indexed.where((e) => e.$2.rank == _rank),
        ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 40),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        backgroundColor: selected ? KomColors.brass : null,
        foregroundColor: selected ? KomColors.ink : KomColors.paper,
      ),
      onPressed: onTap,
      child: Text(text),
    ),
  );
}

/// Dieselben Karten können Verschiedenes bedeuten: Was ist gemeint?
class KroneReadingPanel extends StatelessWidget {
  const KroneReadingPanel({super.key, required this.game});
  final KroneController game;

  static String label(core.KronePlay play) {
    final rank = rankName(play.rank);
    final what = play.size == 1 ? rank : '${play.size} × $rank';
    final ability = switch (play.copied) {
      null => null,
      final copied => core.kroneAbilityOf(copied),
    };
    return ability == null ? what : '$what mit ${ability.label}';
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const PanelHeading('Wie legst du?'),
      const SizedBox(height: 10),
      for (final reading in game.readings)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () {
                thumpHaptic(context);
                game.playAs(reading);
              },
              child: Text(label(reading), textAlign: TextAlign.center),
            ),
          ),
        ),
    ],
  );
}
