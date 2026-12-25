import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schnapsen_core/schnapsen_core.dart'
    show ContractSnapshot, SchnapsenPhase, SchnapsenSnapshot;

import '../app_settings.dart';
import '../contract_controller.dart';
import '../schnapsen_controller.dart';
import '../widgets/contract_table.dart';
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
    if (setup.players > 2) {
      return LocalTableScreen(
        size: setup.players,
        firstGame: setup.tableGame(resumeFrom: resumeFrom),
        nextGame: setup.tableGame(),
        createTable: (body, send, onNextRound, pace) => ContractController(
          first: ContractSnapshot.fromJson(body),
          send: send,
          onNextRound: onNextRound,
          onRoundEnd: (t) =>
              _save(settings, t.phase, t.roundNumber, t.dealer, t.scores),
          pace: pace,
        ),
        buildTable: (table, actions) => ContractTable(
          game: table as ContractController,
          matchOverActions: actions,
        ),
      );
    }
    return LocalTableScreen(
      size: setup.players,
      firstGame: setup.tableGame(resumeFrom: resumeFrom),
      nextGame: setup.tableGame(),
      createTable: (body, send, onNextRound, pace) => SchnapsenController(
        first: SchnapsenSnapshot.fromJson(body),
        send: send,
        onNextRound: onNextRound,
        onRoundEnd: (t) =>
            _save(settings, t.phase, t.roundNumber, t.dealer, t.scores),
        pace: pace,
      ),
      buildTable: (table, actions) => SchnapsenTable(
        game: table as SchnapsenController,
        matchOverActions: actions,
      ),
    );
  }

  void _save(
    AppSettings settings,
    SchnapsenPhase phase,
    int round,
    int dealer,
    List<int> scores,
  ) => settings.savedSchnapsen = phase == SchnapsenPhase.matchOver
      ? null
      : SavedSchnapsen(
          setup: setup,
          completedRounds: round,
          lastDealer: dealer,
          scores: scores,
        );
}
