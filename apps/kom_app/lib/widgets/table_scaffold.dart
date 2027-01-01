import 'package:card_core/card_core.dart' as core;
import 'package:card_core/card_core.dart' show tr;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../card_table_controller.dart';
import '../screens/settings_screen.dart';
import '../television.dart';
import '../theme.dart';
import 'card_sound_effects.dart';
import 'hand_view.dart';
import 'player_picture.dart';
import 'table_code.dart';
import 'taunt_sound.dart';
import 'taunts.dart';

/// Kurze Vibration beim Auswählen.
void tickHaptic(BuildContext context) {
  if (SettingsScope.of(context).haptics) HapticFeedback.selectionClick();
}

/// Kräftigere Vibration beim Legen.
void thumpHaptic(BuildContext context) {
  if (SettingsScope.of(context).haptics) HapticFeedback.mediumImpact();
}

/// Aufteilung des Bildschirms für jedes Spiel: Kopfzeile, Tisch, eine Zeile
/// mit Hinweis und Tasten, eigene Hand.
class TableScaffold extends StatelessWidget {
  const TableScaffold({
    super.key,
    required this.game,
    required this.title,
    required this.table,
    required this.scores,
    required this.prompt,
    required this.actions,
    this.panel,
    this.banner,
    this.onInspect,
    this.onLog,
  });

  final CardTableController game;
  final String title;
  final Widget table;

  /// Inhalt des Punktestands, den die Taste oben öffnet.
  final Widget scores;

  /// Was gerade zu tun ist.
  final String prompt;
  final List<Widget> actions;

  /// Tafel über dem Tisch, z. B. nach der Runde.
  final Widget? panel;

  /// Hinweis über dem Tisch, z. B. wenn die Verbindung weg ist.
  final Widget? banner;

  /// Langer Druck auf eine Handkarte mit Figur.
  final void Function(core.TableCard)? onInspect;

  /// Öffnet das Protokoll der Runde; ohne gibt es unter dem Punktestand keine
  /// Taste dafür.
  final VoidCallback? onLog;

  void _showScores(BuildContext table) => showModalBottomSheet<void>(
    context: table,
    backgroundColor: KomColors.room,
    builder: (context) => PhotoScope.carry(
      table,
      SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PanelHeading(tr('Punktestand', 'Scores')),
              const SizedBox(height: 8),
              scores,
              if (onLog case final onLog?) ...[
                const SizedBox(height: 14),
                LogButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    onLog();
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => TauntSound(
    game: game,
    child: CardSoundEffects(
      game: game,
      child: Scaffold(
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) => game.watching
                ? _watching(context, box.biggest)
                : _layout(context, box.biggest),
          ),
        ),
      ),
    ),
  );

  Widget _tableArea(bool taunts) => Stack(
    clipBehavior: Clip.none,
    children: [
      Positioned.fill(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: table,
        ),
      ),
      if (panel case final panel?) Positioned.fill(child: panel),
      // Auch über der Wertung: Da wird am liebsten gestichelt.
      if (taunts)
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: TauntLayer(game: game),
          ),
        ),
    ],
  );

  /// Für ein Gerät, das nur den Tisch zeigt: keine Hand und keine Tasten zum
  /// Spielen, dafür steht der Punktestand immer daneben.
  Widget _watching(BuildContext context, Size size) {
    final area = _tableArea(SettingsScope.of(context).taunts);
    final over =
        game.stage == TableStage.roundOver ||
        game.stage == TableStage.matchOver;
    final buttons = [
      if (over)
        for (final action in actions)
          if (action is ButtonStyleButton && action is! LogButton) action,
    ];
    final beside = size.width > size.height;
    final heading = Row(
      children: [
        // Auf dem Fernseher gibt es dafür eine Taste auf der Fernbedienung.
        if (!isTelevision)
          IconButton(
            tooltip: tr('Tisch schließen', 'Close table'),
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back),
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  maxLines: 1,
                  style: const TextStyle(
                    fontFamily: displayFont,
                    fontWeight: FontWeight.w600,
                    fontSize: 20,
                  ),
                ),
              ),
              if (TableCodeScope.of(context) case final code?)
                SmallTableCode(code),
            ],
          ),
        ),
      ],
    );
    final now = Semantics(
      liveRegion: true,
      child: Text(
        prompt,
        maxLines: 4,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 18,
          height: 1.15,
          fontWeight: FontWeight.w700,
          color: KomColors.brass,
        ),
      ),
    );
    final standing = SingleChildScrollView(child: scores);
    if (!beside) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 14, 4),
            child: heading,
          ),
          ?banner,
          Expanded(flex: 3, child: area),
          Padding(padding: const EdgeInsets.all(10), child: now),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: standing,
            ),
          ),
          ...buttons,
          const SizedBox(height: 8),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              children: [
                ?banner,
                Expanded(child: area),
              ],
            ),
          ),
        ),
        SizedBox(
          width: (size.width * 0.28).clamp(200, 300),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                heading,
                const SizedBox(height: 10),
                Expanded(child: standing),
                const SizedBox(height: 10),
                // Bleibt gleich hoch, damit der Punktestand nicht springt.
                SizedBox(
                  height: 86,
                  child: Align(alignment: Alignment.bottomLeft, child: now),
                ),
                for (final button in buttons) ...[
                  const SizedBox(height: 10),
                  button,
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _layout(BuildContext context, Size size) {
    final taunts = SettingsScope.of(context).taunts;
    final hand = HandLayout.forScreen(size, size.width - 16);
    return Column(
      children: [
        _TopBar(
          title: title,
          taunts: taunts ? TauntButton(game: game) : null,
          onBack: () => Navigator.of(context).maybePop(),
          onScores: () => _showScores(context),
          onSettings: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
          ),
        ),
        ?banner,
        Expanded(child: _tableArea(taunts)),
        _ActionBar(
          prompt: prompt,
          highlighted: game.stage == TableStage.yourTurn,
          actions: actions,
        ),
        HandView(
          game: game,
          layout: hand,
          // Der Platz für die Hand bleibt während der Runde gleich, damit der
          // Tisch nicht springt.
          height: hand.heightFor(game.dealtHandSize),
          onTap: (c) {
            tickHaptic(context);
            game.toggle(c);
          },
          onInspect: onInspect,
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.title,
    required this.taunts,
    required this.onBack,
    required this.onScores,
    required this.onSettings,
  });

  final String title;

  /// Taste für Sprüche; `null`, wenn sie ausgeschaltet sind.
  final Widget? taunts;
  final VoidCallback onBack;
  final VoidCallback onScores;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: Row(
      children: [
        IconButton(
          tooltip: tr('Partie verlassen', 'Leave game'),
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back),
        ),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                Text(
                  title,
                  maxLines: 1,
                  style: const TextStyle(
                    fontFamily: displayFont,
                    fontWeight: FontWeight.w600,
                    fontSize: 20,
                  ),
                ),
                if (TableCodeScope.of(context) case final code?)
                  SmallTableCode(code),
              ],
            ),
          ),
        ),
        ?taunts,
        IconButton(
          tooltip: tr('Punktestand', 'Scores'),
          onPressed: onScores,
          icon: const Icon(Icons.leaderboard_outlined),
        ),
        IconButton(
          tooltip: tr('Einstellungen', 'Settings'),
          onPressed: onSettings,
          icon: const Icon(Icons.tune),
        ),
      ],
    ),
  );
}

/// Eine Zeile zwischen Tisch und Hand: was zu tun ist und die Tasten dazu.
class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.prompt,
    required this.highlighted,
    required this.actions,
  });

  final String prompt;
  final bool highlighted;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
    child: SizedBox(
      height: 48,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                prompt,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  height: 1.15,
                  fontWeight: highlighted ? FontWeight.w700 : FontWeight.w400,
                  color: highlighted ? KomColors.brass : KomColors.paper,
                ),
              ),
            ),
          ),
          ...actions,
        ],
      ),
    ),
  );
}

/// Tafel über dem Tisch, z. B. für die Wertung.
class TablePanel extends StatelessWidget {
  const TablePanel({super.key, required this.child, this.maxWidth = 380});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      constraints: BoxConstraints(maxWidth: maxWidth),
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      decoration: BoxDecoration(
        color: KomColors.room.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: KomColors.brass, width: 1.5),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: child,
      ),
    ),
  );
}

/// Taste zum Protokoll der Runde.
class LogButton extends StatelessWidget {
  const LogButton({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    // Schmal, damit daneben „Nächste Runde“ Platz hat.
    style: OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 12),
    ),
    onPressed: onPressed,
    child: Text(tr('Protokoll', 'Log')),
  );
}

class PanelHeading extends StatelessWidget {
  const PanelHeading(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: const TextStyle(
      fontFamily: displayFont,
      fontWeight: FontWeight.w800,
      fontSize: 28,
      height: 1.1,
    ),
  );
}

/// Was unter dem Ergebnis einer Runde steht: die Taste für die nächste, ein
/// Hinweis darauf oder nach der Partie [matchOverActions].
class ResultActions extends StatelessWidget {
  const ResultActions({
    super.key,
    required this.matchOver,
    required this.matchOverActions,
    required this.nextRoundHint,
    required this.onNextRound,
  });

  final bool matchOver;
  final List<Widget> matchOverActions;

  /// Steht statt der Taste, wenn jemand anderes die nächste Runde startet.
  final String? nextRoundHint;
  final VoidCallback onNextRound;

  @override
  Widget build(BuildContext context) {
    if (matchOver) {
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: 10,
        runSpacing: 8,
        children: matchOverActions,
      );
    }
    if (nextRoundHint case final hint?) {
      return Text(
        hint,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16),
      );
    }
    return FilledButton(
      onPressed: onNextRound,
      child: Text(tr('Nächste Runde', 'Next round')),
    );
  }
}
