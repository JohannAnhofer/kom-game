import 'package:card_core/card_core.dart' show tr;
import 'package:kom_games/kom_games.dart';
import 'package:krone_core/krone_core.dart'
    show KroneRules, kroneMaxPlayers, kroneMinPlayers, kronePackCount;
import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;
import 'package:whist_core/whist_core.dart'
    show SoloRules, WhistRules, knockoutMaxPlayers, knockoutMinPlayers;

import '../app_settings.dart';
import '../app_version.dart';
import '../bluetooth/bluetooth.dart';
import '../lan/lan_network.dart';
import '../lan/online_server.dart';
import '../theme.dart';
import '../widgets/option_row.dart';
import 'bluetooth_screen.dart';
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
          title: Text(tr('Neue Partie beginnen?', 'Start a new game?')),
          content: Text(
            tr(
              'Die angefangene Partie geht dabei verloren.',
              'The game in progress will be lost.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(tr('Abbrechen', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(tr('Neue Partie', 'New game')),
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
          tr(
            'Fortsetzen: Runde ${saved.completedRounds + 1} '
                'von ${saved.setup.settings.rounds}',
            'Continue: round ${saved.completedRounds + 1} of '
                '${saved.setup.settings.rounds}',
          ),
          GameScreen(setup: saved.setup, resumeFrom: saved),
        );
      case GameKind.whist:
        final saved = settings.savedWhist;
        if (saved == null) return null;
        return (
          tr(
            'Fortsetzen: ${saved.next}, ${saved.summary}',
            'Continue: ${saved.next}, ${saved.summary}',
          ),
          WhistScreen(setup: saved.setup, resumeFrom: saved),
        );
      case GameKind.schnapsen:
        final saved = settings.savedSchnapsen;
        if (saved == null) return null;
        return (
          tr(
            'Fortsetzen: Runde ${saved.completedRounds + 1}, '
                'Stand ${saved.standing}',
            'Continue: round ${saved.completedRounds + 1}, score '
                '${saved.standing}',
          ),
          SchnapsenScreen(setup: saved.setup, resumeFrom: saved),
        );
      case GameKind.krone:
        final saved = settings.savedKrone;
        if (saved == null) return null;
        return (
          tr(
            'Fortsetzen: Runde ${saved.completedRounds + 1} '
                'von ${saved.setup.rules.rounds}',
            'Continue: round ${saved.completedRounds + 1} of '
                '${saved.setup.rules.rounds}',
          ),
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
                  GameKind.praesident => tr(
                    'Präsident mit Rommé-Karten',
                    'President with rummy cards',
                  ),
                  GameKind.whist => settings.whistSetup.title,
                  GameKind.schnapsen =>
                    switch (settings.schnapsenSetup.players) {
                      2 => tr('Schnapsen zu zweit', 'Schnapsen for two'),
                      3 => tr(
                        'Schnapsen zu dritt mit Ansagen',
                        'Schnapsen for three with bidding',
                      ),
                      _ => tr(
                        'Bauernschnapsen zu viert',
                        'Bauernschnapsen for four',
                      ),
                    },
                  GameKind.krone => tr(
                    '${GameKind.krone.label}: Der Kampf um die Krone',
                    '${GameKind.krone.label}: The Battle for the Crown',
                  ),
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
                  SetupForm(settings: settings),
                  const SizedBox(height: 12),
                  if (resume == null)
                    FilledButton(
                      onPressed: () => _newGame(context, settings),
                      child: Text(tr('Neue Partie', 'New game')),
                    )
                  else
                    OutlinedButton(
                      onPressed: () => _newGame(context, settings),
                      child: Text(tr('Neue Partie', 'New game')),
                    ),
                  if (canHost || canJoin) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => _open(context, const LanScreen()),
                      icon: const Icon(Icons.wifi),
                      label: Text(
                        tr('Gemeinsam im WLAN', 'Play together on Wi-Fi'),
                      ),
                    ),
                  ],
                  if (canUseBluetooth) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => _open(context, const BluetoothScreen()),
                      icon: const Icon(Icons.bluetooth),
                      label: Text(
                        tr(
                          'Gemeinsam über Bluetooth',
                          'Play together over Bluetooth',
                        ),
                      ),
                    ),
                  ],
                  if (onlineServer case final server?) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () =>
                          _open(context, OnlineScreen(server: server)),
                      icon: const Icon(Icons.public),
                      label: Text(tr('Online spielen', 'Play online')),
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
                        child: Text(tr('Spielregeln', 'Rules')),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: KomColors.paper,
                        ),
                        onPressed: () => _open(context, const SettingsScreen()),
                        child: Text(tr('Einstellungen', 'Settings')),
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

/// Spielname unter dem Zauberer aus dem App-Icon.
class KomIntro extends StatelessWidget {
  const KomIntro({super.key, required this.compact, required this.subtitle});
  final bool compact;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Image.asset(
          'assets/logo/wizard.webp',
          height: compact ? 116 : 160,
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true,
        ),
        SizedBox(height: compact ? 4 : 8),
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
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17),
        ),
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

/// Spiel und Regeln der nächsten Partie.
class SetupForm extends StatelessWidget {
  const SetupForm({super.key, required this.settings, this.watching = false});
  final AppSettings settings;

  /// Das Gerät spielt nicht mit: Es zählt, wie viele am Tisch sitzen.
  final bool watching;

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
              label: tr('Spiel', 'Game'),
              values: GameKind.values,
              text: (g) => g.label,
              perRow: 2,
              selected: settings.game,
              onChanged: (g) => settings.game = g,
            ),
            switch (settings.game) {
              GameKind.praesident => _PraesidentForm(
                settings: settings,
                watching: watching,
              ),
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
          label: tr('Variante', 'Variant'),
          values: WhistVariant.values,
          text: (v) => v.label,
          selected: setup.variant,
          onChanged: (v) => settings.whistSetup = setup.copyWith(variant: v),
        ),
        ChoiceRow<BotLevel>(
          label: tr('Spielstärke', 'Difficulty'),
          values: BotLevel.values,
          text: (l) => l.label,
          selected: setup.level,
          onChanged: (l) => settings.whistSetup = setup.copyWith(level: l),
        ),
        switch (setup.variant) {
          WhistVariant.knockout => ChoiceRow<int>(
            label: tr('Spieler', 'Players'),
            values: [
              for (var n = knockoutMinPlayers; n <= knockoutMaxPlayers; n++) n,
            ],
            text: (n) => '$n',
            selected: setup.players,
            onChanged: (n) =>
                settings.whistSetup = setup.copyWith(knockoutPlayers: n),
          ),
          WhistVariant.solo => ChoiceRow<int>(
            label: tr('Runden', 'Rounds'),
            values: SoloRules.lengths,
            text: (n) => '$n',
            selected: setup.soloRules.rounds,
            onChanged: (n) => settings.whistSetup = setup.copyWith(
              soloRules: SoloRules(rounds: n),
            ),
          ),
          WhistVariant.classic || WhistVariant.duel => ChoiceRow<int>(
            label: tr('Punkte zum Sieg', 'Points to win'),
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
            label: tr('Honneurs', 'Honours'),
            hint: tr(
              'Punkte für Ass, König, Dame und Bube in Trumpf',
              'Points for ace, king, queen and jack of trumps',
            ),
            value: setup.rules.honours,
            onChanged: (on) => settings.whistSetup = setup.copyWith(
              rules: setup.rules.copyWith(honours: on),
            ),
          ),
        if (setup.variant == WhistVariant.classic)
          SwitchRow(
            label: tr('Robber', 'Rubber'),
            hint: tr(
              'Zwei gewonnene Partien entscheiden',
              'Two games won decide',
            ),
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
          label: tr('Spieler', 'Players'),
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
          label: tr('Spielstärke', 'Difficulty'),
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
          label: tr('Spieler', 'Players'),
          values: [for (var n = kroneMinPlayers; n <= kroneMaxPlayers; n++) n],
          text: (n) => '$n',
          selected: setup.players,
          onChanged: (n) => settings.kroneSetup = setup.copyWith(players: n),
        ),
        ChoiceRow<BotLevel>(
          label: tr('Spielstärke', 'Difficulty'),
          values: BotLevel.values,
          text: (l) => l.label,
          selected: setup.level,
          onChanged: (l) => settings.kroneSetup = setup.copyWith(level: l),
        ),
        ChoiceRow<int>(
          label: tr('Runden', 'Rounds'),
          values: KroneRules.lengths,
          text: (n) => '$n',
          selected: setup.rules.rounds,
          onChanged: (n) => changeRules(setup.rules.copyWith(rounds: n)),
        ),
        MultiChoiceRow<int>(
          label: tr('Packs zu 55 Karten', 'Packs of 55 cards'),
          hint: cards > _roomyHand
              ? tr(
                  'Etwa $cards Karten für jeden. Auf dem Handy wird das eng.',
                  'About $cards cards each. That gets tight on a phone.',
                )
              : tr('Etwa $cards Karten für jeden', 'About $cards cards each'),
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
  const _PraesidentForm({required this.settings, required this.watching});
  final AppSettings settings;
  final bool watching;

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
          label: watching
              ? tr('Spieler', 'Players')
              : tr('Gegner', 'Opponents'),
          values: [
            for (var n = GameSetup.minPlayers; n <= GameSetup.maxPlayers; n++)
              n - 1,
          ],
          text: (n) => watching ? '${n + 1}' : '$n',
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
          label: tr('Spielstärke', 'Difficulty'),
          values: BotLevel.values,
          text: (l) => l.label,
          selected: setup.level,
          onChanged: (l) => change(setup.copyWith(level: l)),
        ),
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(tr('Regeln der Partie', 'Game rules')),
            subtitle: Text(
              tr(
                '${rules.rounds == 1 ? '1 Runde' : '${rules.rounds} Runden'}'
                    ' mit ${rules.packs} Päckchen',
                '${rules.rounds == 1 ? '1 round' : '${rules.rounds} rounds'} with '
                    '${rules.packs} ${rules.packs == 1 ? 'pack' : 'packs'}',
              ),
            ),
            children: [
              StepperRow(
                label: tr('Runden', 'Rounds'),
                value: rules.rounds,
                min: 1,
                max: GameSetup.maxRounds,
                onChanged: (v) => changeRules(rules.copyWith(rounds: v)),
              ),
              StepperRow(
                label: tr('Päckchen zu 55 Karten', 'Packs of 55 cards'),
                hint: tr(
                  'etwa ${rules.packs * core.cardsPerPack ~/ setup.players}'
                      ' Karten für jeden',
                  'about ${rules.packs * core.cardsPerPack ~/ setup.players} cards '
                      'each',
                ),
                value: rules.packs,
                min: 1,
                max: GameSetup.maxPacks,
                onChanged: (v) => changeRules(rules.copyWith(packs: v)),
              ),
              SwitchRow(
                label: tr('Joker als Platzhalter', 'Jokers are wild'),
                hint: tr(
                  'Zum Beispiel: 9, 9 und Joker sind drei Neunen',
                  'For example: 9, 9 and joker make three nines',
                ),
                value: rules.jokersAreWild,
                onChanged: (v) => changeRules(rules.copyWith(jokersAreWild: v)),
              ),
              SwitchRow(
                label: tr('Jeder nur einmal', 'One turn each'),
                hint: tr(
                  'Der Stich endet, wenn jeder gelegt oder gepasst hat',
                  'The trick ends once everyone has played or passed',
                ),
                value: rules.oneTurnPerTrick,
                onChanged: (v) =>
                    changeRules(rules.copyWith(oneTurnPerTrick: v)),
              ),
              // Kommt jeder nur einmal dran, gibt es kein Wiedereinsteigen.
              if (!rules.oneTurnPerTrick)
                SwitchRow(
                  label: tr('Wiedereinsteigen', 'Re-enter'),
                  hint: tr(
                    'Wer gepasst hat, darf im selben Stich wieder legen',
                    'After passing you may play again in the same trick',
                  ),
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
