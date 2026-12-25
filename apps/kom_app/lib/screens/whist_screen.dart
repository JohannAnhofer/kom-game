import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart';
import 'package:whist_core/whist_core.dart'
    show
        DuelSnapshot,
        KnockoutBoard,
        KnockoutSnapshot,
        SoloSnapshot,
        WhistPhase,
        WhistSnapshot;

import '../app_settings.dart';
import '../duel_controller.dart';
import '../knockout_controller.dart';
import '../solo_controller.dart';
import '../whist_controller.dart';
import '../widgets/duel_table.dart';
import '../widgets/knockout_table.dart';
import '../widgets/solo_table.dart';
import '../widgets/whist_table.dart';
import 'local_table_screen.dart';

/// Eine Partie Whist gegen die KI.
class WhistScreen extends StatelessWidget {
  const WhistScreen({super.key, required this.setup, this.resumeFrom});

  final WhistSetup setup;
  final SavedWhist? resumeFrom;

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    return switch (setup.variant) {
      WhistVariant.classic => LocalTableScreen(
        size: setup.players,
        firstGame: setup.tableGame(resumeFrom: resumeFrom),
        nextGame: setup.tableGame(),
        createTable: (body, send, onNextRound, pace) => WhistController(
          first: WhistSnapshot.fromJson(body),
          send: send,
          onNextRound: onNextRound,
          // Nach einer gewonnenen Partie beginnt die nächste bei null.
          onRoundEnd: (t) => _save(
            settings,
            t.phase,
            t.roundNumber,
            t.dealer,
            t.isGameOver ? const [0, 0] : t.scores,
            games: t.games,
          ),
          pace: pace,
        ),
        buildTable: (table, actions) => WhistTable(
          game: table as WhistController,
          matchOverActions: actions,
        ),
      ),
      WhistVariant.duel => LocalTableScreen(
        size: setup.players,
        firstGame: setup.tableGame(resumeFrom: resumeFrom),
        nextGame: setup.tableGame(),
        createTable: (body, send, onNextRound, pace) => DuelController(
          first: DuelSnapshot.fromJson(body),
          send: send,
          onNextRound: onNextRound,
          onRoundEnd: (t) =>
              _save(settings, t.phase, t.roundNumber, t.dealer, t.scores),
          pace: pace,
        ),
        buildTable: (table, actions) =>
            DuelTable(game: table as DuelController, matchOverActions: actions),
      ),
      WhistVariant.knockout => LocalTableScreen(
        size: setup.players,
        firstGame: setup.tableGame(resumeFrom: resumeFrom),
        nextGame: setup.tableGame(),
        createTable: (body, send, onNextRound, pace) => KnockoutController(
          first: KnockoutSnapshot.fromJson(body),
          send: send,
          onNextRound: onNextRound,
          onRoundEnd: (t) => _saveKnockout(settings, t),
          pace: pace,
        ),
        buildTable: (table, actions) => KnockoutTable(
          game: table as KnockoutController,
          matchOverActions: actions,
        ),
      ),
      WhistVariant.solo => LocalTableScreen(
        size: setup.players,
        firstGame: setup.tableGame(resumeFrom: resumeFrom),
        nextGame: setup.tableGame(),
        createTable: (body, send, onNextRound, pace) => SoloController(
          first: SoloSnapshot.fromJson(body),
          send: send,
          onNextRound: onNextRound,
          onRoundEnd: (t) =>
              _save(settings, t.phase, t.completedRounds, t.dealer, t.scores),
          pace: pace,
        ),
        buildTable: (table, actions) =>
            SoloTable(game: table as SoloController, matchOverActions: actions),
      ),
    };
  }

  void _save(
    AppSettings settings,
    WhistPhase phase,
    int round,
    int dealer,
    List<int> scores, {
    List<int> games = const [0, 0],
  }) => settings.savedWhist = phase == WhistPhase.matchOver
      ? null
      : SavedWhist(
          setup: setup,
          completedRounds: round,
          lastDealer: dealer,
          scores: scores,
          games: games,
        );

  void _saveKnockout(AppSettings settings, KnockoutSnapshot table) =>
      settings.savedWhist = table.phase == WhistPhase.matchOver
      ? null
      : SavedWhist(
          setup: setup,
          completedRounds: table.roundNumber,
          lastDealer: table.start.dealer,
          knockout: KnockoutProgress(
            standing: table.standing,
            lastTricks: KnockoutBoard.after(table.start, table.events).tricks,
            graceUsed: table.graceUsed,
          ),
        );
}
