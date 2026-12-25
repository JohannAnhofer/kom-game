import 'package:kom_games/kom_games.dart';
import 'package:krone_core/krone_core.dart' show KronePhase, KroneSnapshot;
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../krone_controller.dart';
import '../widgets/krone_table.dart';
import 'local_table_screen.dart';

/// Eine Partie Kronenkampf gegen die KI.
class KroneScreen extends StatelessWidget {
  const KroneScreen({super.key, required this.setup, this.resumeFrom});

  final KroneSetup setup;
  final SavedKrone? resumeFrom;

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    return LocalTableScreen(
      size: setup.players,
      firstGame: setup.tableGame(resumeFrom: resumeFrom),
      nextGame: setup.tableGame(),
      createTable: (body, send, onNextRound, pace) => KroneController(
        first: KroneSnapshot.fromJson(body),
        send: send,
        onNextRound: onNextRound,
        onRoundEnd: (t) => _save(settings, t),
        pace: pace,
        quickSelect: () => settings.quickSelect,
      ),
      buildTable: (table, actions) =>
          KroneTable(game: table as KroneController, matchOverActions: actions),
    );
  }

  void _save(AppSettings settings, KroneSnapshot table) =>
      settings.savedKrone = table.phase == KronePhase.matchOver
      ? null
      : SavedKrone(
          setup: setup,
          completedRounds: table.roundNumber,
          lastDealer: table.dealer,
          scores: table.scores,
          lastFinishOrder: table.lastFinishOrder!,
        );
}
