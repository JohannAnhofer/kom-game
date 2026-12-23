import 'package:material_ui/material_ui.dart';
import 'package:whist_core/whist_core.dart'
    show WhistPhase, WhistSnapshot, whistPlayers;

import '../app_settings.dart';
import '../game_setup.dart';
import '../whist_controller.dart';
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
    return LocalTableScreen(
      size: whistPlayers,
      firstGame: setup.tableGame(resumeFrom: resumeFrom),
      nextGame: setup.tableGame(),
      createTable: (body, send, onNextRound, pace) => WhistController(
        first: WhistSnapshot.fromJson(body),
        send: send,
        onNextRound: onNextRound,
        onRoundEnd: (table) => _save(settings, table),
        pace: pace,
      ),
      buildTable: (table, actions) =>
          WhistTable(game: table as WhistController, matchOverActions: actions),
    );
  }

  void _save(AppSettings settings, WhistSnapshot table) =>
      settings.savedWhist = table.phase == WhistPhase.matchOver
      ? null
      : SavedWhist(
          setup: setup,
          completedRounds: table.roundNumber,
          lastDealer: table.dealer,
          scores: table.scores,
        );
}
