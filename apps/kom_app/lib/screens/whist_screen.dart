import 'package:material_ui/material_ui.dart';
import 'package:whist_core/whist_core.dart'
    show DuelSnapshot, WhistPhase, WhistSnapshot;

import '../app_settings.dart';
import '../duel_controller.dart';
import '../game_setup.dart';
import '../whist_controller.dart';
import '../widgets/duel_table.dart';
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
        size: setup.variant.players,
        firstGame: setup.tableGame(resumeFrom: resumeFrom),
        nextGame: setup.tableGame(),
        createTable: (body, send, onNextRound, pace) => WhistController(
          first: WhistSnapshot.fromJson(body),
          send: send,
          onNextRound: onNextRound,
          onRoundEnd: (t) =>
              _save(settings, t.phase, t.roundNumber, t.dealer, t.scores),
          pace: pace,
        ),
        buildTable: (table, actions) => WhistTable(
          game: table as WhistController,
          matchOverActions: actions,
        ),
      ),
      WhistVariant.duel => LocalTableScreen(
        size: setup.variant.players,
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
    };
  }

  void _save(
    AppSettings settings,
    WhistPhase phase,
    int round,
    int dealer,
    List<int> scores,
  ) => settings.savedWhist = phase == WhistPhase.matchOver
      ? null
      : SavedWhist(
          setup: setup,
          completedRounds: round,
          lastDealer: dealer,
          scores: scores,
        );
}
