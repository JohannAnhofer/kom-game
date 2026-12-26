import 'package:kom_games/kom_games.dart';
import 'package:krone_core/krone_core.dart'
    show KroneRules, kroneMaxPlayers, kroneMinPlayers, kronePackCount;
import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;
import 'package:whist_core/whist_core.dart'
    show SoloRules, WhistRules, knockoutMaxPlayers, knockoutMinPlayers;

import '../app_settings.dart';
import '../app_version.dart';
import '../lan/lan_network.dart';
import '../lan/online_server.dart';
import '../theme.dart';
import '../widgets/option_row.dart';
import '../widgets/playing_card.dart';
import 'game_screen.dart';
import 'krone_screen.dart';
import 'lan_screen.dart';
import 'online_screen.dart';
import 'rules_screen.dart';
import 'schnapsen_screen.dart';
import 'settings_screen.dart';
import 'whist_screen.dart';

/// Startbildschirm: Partie wählen und losspielen.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _open(BuildContext context, Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  Future<void> _newGame(BuildContext context, AppSettings settings) async {
    final kind = settings.game;
    final hasSaved = switch (kind) {
      GameKind.praesident => settings.savedGame != null,
      GameKind.whist => settings.savedWhist != null,
      GameKind.schnapsen => settings.savedSchnapsen != null,
      GameKind.krone => settings.savedKrone != null,
    };
    if (hasSaved) {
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
    }
    switch (kind) {
      case GameKind.praesident:
        settings.savedGame = null;
        _open(context, GameScreen(setup: settings.setup));
      case GameKind.whist:
        settings.savedWhist = null;
        _open(context, WhistScreen(setup: settings.whistSetup));
      case GameKind.schnapsen:
        settings.savedSchnapsen = null;
        _open(context, SchnapsenScreen(setup: settings.schnapsenSetup));
      case GameKind.krone:
        settings.savedKrone = null;
        _open(context, KroneScreen(setup: settings.kroneSetup));
    }
  }

  /// Beschriftung und Ziel der Taste „Fortsetzen“, falls es eine angefangene
  /// Partie des gewählten Spiels gibt.
  (String, Widget)? _resume(AppSettings settings) {
    switch (settings.game) {
      case GameKind.praesident:
        final saved = settings.savedGame;
        if (saved == null) return null;
        return (
          'Fortsetzen: Runde ${saved.completedRounds + 1} '
              'von ${saved.setup.settings.rounds}',
          GameScreen(setup: saved.setup, resumeFrom: saved),
        );
      case GameKind.whist:
        final saved = settings.savedWhist;
        if (saved == null) return null;
        return (
          'Fortsetzen: ${saved.next}, ${saved.summary}',
          WhistScreen(setup: saved.setup, resumeFrom: saved),
        );
      case GameKind.schnapsen:
        final saved = settings.savedSchnapsen;
        if (saved == null) return null;
        return (
          'Fortsetzen: Runde ${saved.completedRounds + 1}, '
              'Stand ${saved.standing}',
          SchnapsenScreen(setup: saved.setup, resumeFrom: saved),
        );
      case GameKind.krone:
        final saved = settings.savedKrone;
        if (saved == null) return null;
        return (
          'Fortsetzen: Runde ${saved.completedRounds + 1} '
              'von ${saved.setup.rules.rounds}',
          KroneScreen(setup: saved.setup, resumeFrom: saved),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final resume = _resume(settings);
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
              final sideBySide =
                  box.maxWidth > 700 && box.maxWidth > box.maxHeight;
              final intro = KomIntro(
                // Hochkant auf dem Tablet ist die Spielauswahl sonst zu lang.
                compact: box.maxHeight < (box.maxWidth > 600 ? 1000 : 700),
                subtitle: switch (settings.game) {
                  GameKind.praesident => 'Präsident mit Rommé-Karten',
                  GameKind.whist => settings.whistSetup.title,
                  GameKind.schnapsen =>
                    switch (settings.schnapsenSetup.players) {
                      2 => 'Schnapsen zu zweit',
                      3 => 'Schnapsen zu dritt mit Ansagen',
                      _ => 'Bauernschnapsen zu viert',
                    },
                  GameKind.krone => '${GameKind.krone.label}: Wer wird König?',
                },
                fan: switch (settings.game) {
                  GameKind.praesident => KomIntro.praesidentFan,
                  GameKind.whist => KomIntro.whistFan,
                  GameKind.schnapsen => KomIntro.schnapsenFan,
                  GameKind.krone => KomIntro.kroneFan,
                },
              );
              final form = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (onlineServer case final server?)
                    RejoinButton(server: server),
                  if (resume case (final label, final screen)) ...[
                    FilledButton(
                      onPressed: () => _open(context, screen),
                      child: Text(label, textAlign: TextAlign.center),
                    ),
                    const SizedBox(height: 16),
                  ],
                  _SetupForm(settings: settings),
                  const SizedBox(height: 12),
                  if (resume == null)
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
                  if (onlineServer case final server?) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () =>
                          _open(context, OnlineScreen(server: server)),
                      icon: const Icon(Icons.public),
                      label: const Text('Online spielen'),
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
                        onPressed: () =>
                            _open(context, RulesScreen(game: settings.game)),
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
  const KomIntro({
    super.key,
    required this.compact,
    required this.subtitle,
    this.fan = praesidentFan,
  });
  final bool compact;
  final String subtitle;

  /// Die höchsten vier Karten des Spiels.
  final List<core.Card> fan;

  static const praesidentFan = [
    core.Card(0, core.Rank.king, core.Suit.clubs),
    core.Card(1, core.Rank.ace, core.Suit.hearts),
    core.Card(2, core.Rank.two, core.Suit.spades),
    core.Card(3, core.Rank.joker, core.Suit.none),
  ];

  static const whistFan = [
    core.Card(0, core.Rank.jack, core.Suit.clubs),
    core.Card(1, core.Rank.queen, core.Suit.hearts),
    core.Card(2, core.Rank.king, core.Suit.spades),
    core.Card(3, core.Rank.ace, core.Suit.diamonds),
  ];

  static const schnapsenFan = [
    core.Card(0, core.Rank.queen, core.Suit.spades),
    core.Card(1, core.Rank.king, core.Suit.diamonds),
    core.Card(2, core.Rank.ten, core.Suit.clubs),
    core.Card(3, core.Rank.ace, core.Suit.hearts),
  ];

  static const kroneFan = [
    core.Card(0, core.Rank.queen, core.Suit.spades),
    core.Card(1, core.Rank.king, core.Suit.hearts),
    core.Card(2, core.Rank.two, core.Suit.clubs),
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
                for (final (i, c) in fan.indexed)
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
        // Auf schmalen Handys wird der Name kleiner, statt umzubrechen.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            appName,
            style: TextStyle(
              fontFamily: displayFont,
              fontWeight: FontWeight.w800,
              fontSize: compact ? 52 : 68,
              height: 1,
            ),
          ),
        ),
        Text(subtitle, style: const TextStyle(fontSize: 17)),
        const SizedBox(height: 2),
        Text(
          'Version $appVersion ($appBuild)',
          style: TextStyle(
            fontSize: 14,
            color: KomColors.paper.withValues(alpha: 0.75),
          ),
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
    return Material(
      color: KomColors.room.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Column(
          children: [
            ChoiceRow<GameKind>(
              label: 'Spiel',
              values: GameKind.values,
              text: (g) => g.label,
              perRow: 2,
              selected: settings.game,
              onChanged: (g) => settings.game = g,
            ),
            switch (settings.game) {
              GameKind.praesident => _PraesidentForm(settings: settings),
              GameKind.whist => _WhistForm(settings: settings),
              GameKind.schnapsen => _SchnapsenForm(settings: settings),
              GameKind.krone => _KroneForm(settings: settings),
            },
          ],
        ),
      ),
    );
  }
}

class _WhistForm extends StatelessWidget {
  const _WhistForm({required this.settings});
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final setup = settings.whistSetup;
    return Column(
      children: [
        ChoiceRow<WhistVariant>(
          label: 'Variante',
          values: WhistVariant.values,
          text: (v) => v.label,
          selected: setup.variant,
          onChanged: (v) => settings.whistSetup = setup.copyWith(variant: v),
        ),
        ChoiceRow<BotLevel>(
          label: 'Spielstärke',
          values: BotLevel.values,
          text: (l) => l.label,
          selected: setup.level,
          onChanged: (l) => settings.whistSetup = setup.copyWith(level: l),
        ),
        switch (setup.variant) {
          WhistVariant.knockout => ChoiceRow<int>(
            label: 'Spieler',
            values: [
              for (var n = knockoutMinPlayers; n <= knockoutMaxPlayers; n++) n,
            ],
            text: (n) => '$n',
            selected: setup.players,
            onChanged: (n) =>
                settings.whistSetup = setup.copyWith(knockoutPlayers: n),
          ),
          WhistVariant.solo => ChoiceRow<int>(
            label: 'Runden',
            values: SoloRules.lengths,
            text: (n) => '$n',
            selected: setup.soloRules.rounds,
            onChanged: (n) => settings.whistSetup = setup.copyWith(
              soloRules: SoloRules(rounds: n),
            ),
          ),
          WhistVariant.classic || WhistVariant.duel => ChoiceRow<int>(
            label: 'Punkte zum Sieg',
            values: WhistRules.targets,
            text: (n) => '$n',
            selected: setup.rules.target,
            onChanged: (n) => settings.whistSetup = setup.copyWith(
              rules: setup.rules.copyWith(target: n),
            ),
          ),
        },
        if (setup.variant == WhistVariant.classic)
          SwitchRow(
            label: 'Honneurs',
            hint: 'Punkte für Ass, König, Dame und Bube in Trumpf',
            value: setup.rules.honours,
            onChanged: (on) => settings.whistSetup = setup.copyWith(
              rules: setup.rules.copyWith(honours: on),
            ),
          ),
        if (setup.variant == WhistVariant.classic)
          SwitchRow(
            label: 'Robber',
            hint: 'Zwei gewonnene Partien entscheiden',
            value: setup.rules.rubber,
            onChanged: (on) => settings.whistSetup = setup.copyWith(
              rules: setup.rules.copyWith(rubber: on),
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _SchnapsenForm extends StatelessWidget {
  const _SchnapsenForm({required this.settings});
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final setup = settings.schnapsenSetup;
    return Column(
      children: [
        ChoiceRow<int>(
          label: 'Spieler',
          values: [
            for (
              var n = SchnapsenSetup.minPlayers;
              n <= SchnapsenSetup.maxPlayers;
              n++
            )
              n,
          ],
          text: (n) => '$n',
          selected: setup.players,
          onChanged: (n) =>
              settings.schnapsenSetup = setup.copyWith(players: n),
        ),
        ChoiceRow<BotLevel>(
          label: 'Spielstärke',
          values: BotLevel.values,
          text: (l) => l.label,
          selected: setup.level,
          onChanged: (l) => settings.schnapsenSetup = setup.copyWith(level: l),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _KroneForm extends StatelessWidget {
  const _KroneForm({required this.settings});
  final AppSettings settings;

  /// Mehr Karten sind auf einem Handy kaum noch zu lesen.
  static const _roomyHand = 45;

  @override
  Widget build(BuildContext context) {
    final setup = settings.kroneSetup;
    void changeRules(KroneRules rules) =>
        settings.kroneSetup = setup.copyWith(rules: rules);
    final cards = setup.cardsEach;
    return Column(
      children: [
        ChoiceRow<int>(
          label: 'Spieler',
          values: [for (var n = kroneMinPlayers; n <= kroneMaxPlayers; n++) n],
          text: (n) => '$n',
          selected: setup.players,
          onChanged: (n) => settings.kroneSetup = setup.copyWith(players: n),
        ),
        ChoiceRow<BotLevel>(
          label: 'Spielstärke',
          values: KroneSetup.levels,
          text: (l) => l.label,
          selected: setup.level,
          onChanged: (l) => settings.kroneSetup = setup.copyWith(level: l),
        ),
        ChoiceRow<int>(
          label: 'Runden',
          values: KroneRules.lengths,
          text: (n) => '$n',
          selected: setup.rules.rounds,
          onChanged: (n) => changeRules(setup.rules.copyWith(rounds: n)),
        ),
        MultiChoiceRow<int>(
          label: 'Packs zu 55 Karten',
          hint: cards > _roomyHand
              ? 'Etwa $cards Karten für jeden. Auf dem Handy wird das eng.'
              : 'Etwa $cards Karten für jeden',
          values: [for (var n = 1; n <= kronePackCount; n++) n],
          text: (n) => '$n',
          perRow: 5,
          selected: setup.rules.packs.toSet(),
          onChanged: (packs) => changeRules(setup.rules.copyWith(packs: packs)),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _PraesidentForm extends StatelessWidget {
  const _PraesidentForm({required this.settings});
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final setup = settings.setup;
    final rules = setup.settings;
    void change(GameSetup s) => settings.setup = s;
    void changeRules(core.RuleSettings r) =>
        change(setup.copyWith(settings: r));

    return Column(
      children: [
        ChoiceRow<int>(
          label: 'Gegner',
          values: [
            for (var n = GameSetup.minPlayers; n <= GameSetup.maxPlayers; n++)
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
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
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
                onChanged: (v) => changeRules(rules.copyWith(jokersAreWild: v)),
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
                  hint: 'Wer gepasst hat, darf im selben Stich wieder legen',
                  value: !rules.passIsFinal,
                  onChanged: (v) =>
                      changeRules(rules.copyWith(passIsFinal: !v)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
