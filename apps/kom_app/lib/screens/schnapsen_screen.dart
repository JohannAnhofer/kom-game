import 'package:material_ui/material_ui.dart';
import 'package:schnapsen_core/schnapsen_core.dart'
    show SchnapsenPhase, SchnapsenSnapshot;

import '../app_settings.dart';
import '../game_setup.dart';
import '../schnapsen_controller.dart';
import '../widgets/schnapsen_table.dart';
import 'local_table_screen.dart';

/// Eine Partie Schnapsen gegen die KI.
class SchnapsenScreen extends StatelessWidget {
  const SchnapsenScreen({super.key, required this.setup, this.resumeFrom});

  final SchnapsenSetup setup;
  final SavedSchnapsen? resumeFrom;

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    return LocalTableScreen(
      firstGame: setup.tableGame(resumeFrom: resumeFrom),
      nextGame: setup.tableGame(),
      createTable: (body, send, onNextRound, pace) => SchnapsenController(
        first: SchnapsenSnapshot.fromJson(body),
        send: send,
        onNextRound: onNextRound,
        onRoundEnd: (table) => _save(settings, table),
        pace: pace,
      ),
      buildTable: (table, actions) => SchnapsenTable(
        game: table as SchnapsenController,
        matchOverActions: actions,
      ),
    );
  }

  void _save(AppSettings settings, SchnapsenSnapshot table) =>
      settings.savedSchnapsen = table.phase == SchnapsenPhase.matchOver
      ? null
      : SavedSchnapsen(
          setup: setup,
          completedRounds: table.roundNumber,
          lastDealer: table.dealer,
          scores: table.scores,
        );
}
