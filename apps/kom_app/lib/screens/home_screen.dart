import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;

import '../app_settings.dart';
import '../game_setup.dart';
import '../lan/lan_network.dart';
import '../theme.dart';
import '../widgets/option_row.dart';
import '../widgets/playing_card.dart';
import 'game_screen.dart';
import 'lan_screen.dart';
import 'rules_screen.dart';
import 'settings_screen.dart';

/// Startbildschirm: Partie wählen und losspielen.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _open(BuildContext context, Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  Future<void> _newGame(BuildContext context, AppSettings settings) async {
    if (settings.savedGame != null) {
      final sure = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Neue Partie beginnen?'),
          content: const Text('Die angefangene Partie geht dabei verloren.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Abbrechen'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Neue Partie'),
            ),
          ],
        ),
      );
      if (sure != true || !context.mounted) return;
      settings.savedGame = null;
    }
    _open(context, GameScreen(setup: settings.setup));
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final saved = settings.savedGame;
    return Scaffold(
      body: Container(
        constraints: const BoxConstraints.expand(),
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.6),
            radius: 1.3,
            colors: [settings.cloth.light, settings.cloth.dark],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              final sideBySide = box.maxWidth > 700;
              final intro = KomIntro(compact: box.maxHeight < 700);
              final form = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (saved != null) ...[
                    FilledButton(
                      onPressed: () => _open(
                        context,
                        GameScreen(setup: saved.setup, resumeFrom: saved),
                      ),
                      child: Text(
                        'Fortsetzen: Runde ${saved.completedRounds + 1} '
                        'von ${saved.setup.settings.rounds}',
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  _SetupForm(settings: settings),
                  const SizedBox(height: 12),
                  if (saved == null)
                    FilledButton(
                      onPressed: () => _newGame(context, settings),
                      child: const Text('Neue Partie'),
                    )
                  else
                    OutlinedButton(
                      onPressed: () => _newGame(context, settings),
                      child: const Text('Neue Partie'),
                    ),
                  if (canHost || canJoin) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => _open(context, const LanScreen()),
                      icon: const Icon(Icons.wifi),
                      label: const Text('Gemeinsam im WLAN'),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.spaceEvenly,
                    children: [
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: KomColors.paper,
                        ),
                        onPressed: () => _open(context, const RulesScreen()),
                        child: const Text('Spielregeln'),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: KomColors.paper,
                        ),
                        onPressed: () => _open(context, const SettingsScreen()),
                        child: const Text('Einstellungen'),
                      ),
                    ],
                  ),
                ],
              );
              return SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: sideBySide ? 860 : 440,
                    ),
                    child: sideBySide
                        ? Row(
                            children: [
                              Expanded(child: intro),
                              const SizedBox(width: 32),
                              Expanded(child: form),
                            ],
                          )
                        : Column(
                            children: [intro, const SizedBox(height: 20), form],
                          ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Spielname unter einem Fächer der höchsten Karten.
class KomIntro extends StatelessWidget {
  const KomIntro({super.key, required this.compact});
  final bool compact;

  static const _fan = [
    core.Card(0, core.Rank.king, core.Suit.clubs),
    core.Card(1, core.Rank.ace, core.Suit.hearts),
    core.Card(2, core.Rank.two, core.Suit.spades),
    core.Card(3, core.Rank.joker, core.Suit.none),
  ];

  @override
  Widget build(BuildContext context) {
    final cardWidth = compact ? 64.0 : 88.0;
    final height = cardWidth * cardAspect;
    return Column(
      children: [
        ExcludeSemantics(
          child: SizedBox(
            width: cardWidth * 3.4,
            height: height * 1.3,
            child: Stack(
              children: [
                for (final (i, c) in _fan.indexed)
                  Positioned.fill(
                    child: Transform.rotate(
                      angle: (i - 1.5) * 0.24,
                      alignment: const Alignment(0, 2.2),
                      child: Center(
                        child: PlayingCard(card: c, width: cardWidth),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Text(
          'KoM',
          style: TextStyle(
            fontFamily: displayFont,
            fontWeight: FontWeight.w800,
            fontSize: compact ? 52 : 68,
            height: 1,
          ),
        ),
        const Text(
          'Präsident mit Rommé-Karten',
          style: TextStyle(fontSize: 17),
        ),
      ],
    );
  }
}

class _SetupForm extends StatelessWidget {
  const _SetupForm({required this.settings});
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final setup = settings.setup;
    final rules = setup.settings;
    void change(GameSetup s) => settings.setup = s;
    void changeRules(core.RuleSettings r) =>
        change(setup.copyWith(settings: r));

    return Material(
      color: KomColors.room.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Column(
          children: [
            ChoiceRow<int>(
              label: 'Gegner',
              values: [
                for (
                  var n = GameSetup.minPlayers;
                  n <= GameSetup.maxPlayers;
                  n++
                )
                  n - 1,
              ],
              text: (n) => '$n',
              selected: setup.players - 1,
              onChanged: (n) => change(
                setup.copyWith(
                  players: n + 1,
                  settings: rules.copyWith(
                    packs: core.RuleSettings.suggestedPacks(n + 1),
                  ),
                ),
              ),
            ),
            ChoiceRow<BotLevel>(
              label: 'Spielstärke',
              values: BotLevel.values,
              text: (l) => l.label,
              selected: setup.level,
              onChanged: (l) => change(setup.copyWith(level: l)),
            ),
            Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Regeln der Partie'),
                subtitle: Text(
                  '${rules.rounds == 1 ? '1 Runde' : '${rules.rounds} Runden'}'
                  ' mit ${rules.packs} Päckchen',
                ),
                children: [
                  StepperRow(
                    label: 'Runden',
                    value: rules.rounds,
                    min: 1,
                    max: GameSetup.maxRounds,
                    onChanged: (v) => changeRules(rules.copyWith(rounds: v)),
                  ),
                  StepperRow(
                    label: 'Päckchen zu 55 Karten',
                    hint:
                        'etwa ${rules.packs * core.cardsPerPack ~/ setup.players}'
                        ' Karten für jeden',
                    value: rules.packs,
                    min: 1,
                    max: GameSetup.maxPacks,
                    onChanged: (v) => changeRules(rules.copyWith(packs: v)),
                  ),
                  SwitchRow(
                    label: 'Joker als Platzhalter',
                    hint: 'Zum Beispiel: 9, 9 und Joker sind drei Neunen',
                    value: rules.jokersAreWild,
                    onChanged: (v) =>
                        changeRules(rules.copyWith(jokersAreWild: v)),
                  ),
                  SwitchRow(
                    label: 'Jeder nur einmal',
                    hint: 'Der Stich endet, wenn jeder gelegt oder gepasst hat',
                    value: rules.oneTurnPerTrick,
                    onChanged: (v) =>
                        changeRules(rules.copyWith(oneTurnPerTrick: v)),
                  ),
                  // Kommt jeder nur einmal dran, gibt es kein Wiedereinsteigen.
                  if (!rules.oneTurnPerTrick)
                    SwitchRow(
                      label: 'Wiedereinsteigen',
                      hint:
                          'Wer gepasst hat, darf im selben Stich wieder legen',
                      value: !rules.passIsFinal,
                      onChanged: (v) =>
                          changeRules(rules.copyWith(passIsFinal: !v)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
