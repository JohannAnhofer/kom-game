import 'dart:math';

import 'package:card_core/card_core.dart' as core;
import 'package:card_core/card_core.dart' show tr;
import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../card_table_controller.dart';
import '../game_tables.dart';
import '../hosted_table_controller.dart';
import '../widgets/leave_game_dialog.dart';

/// Eine Partie gegen die KI auf diesem Gerät. Sie läuft über dieselbe
/// Tischleitung wie im WLAN, nur ohne Netz.
class LocalTableScreen extends StatefulWidget {
  const LocalTableScreen({
    super.key,
    required this.setup,
    this.resumeFrom,
    this.random,
  });

  final GameSetup setup;

  /// Der Stand, ab dem die erste Partie weitergeht.
  final SavedGame? resumeFrom;

  /// Für Tests, in denen die Karten feststehen.
  final Random? random;

  @override
  State<LocalTableScreen> createState() => _LocalTableScreenState();
}

class _LocalTableScreenState extends State<LocalTableScreen> {
  core.TableHost? _host;
  HostedTableController? _game;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_host == null) _start(widget.resumeFrom);
  }

  void _start(SavedGame? resumeFrom) {
    final settings = SettingsScope.of(context);
    final setup = widget.setup;
    double pace() => settings.pace.factor;
    final host = _host = core.TableHost(
      size: setup.players,
      game: setup.tableGame(resumeFrom: resumeFrom),
      // Ist der Mensch fertig, spielen die anderen den Rest zügig aus.
      pace: () => pace() * (_game?.haste ?? 1),
      random: widget.random,
      reservedFace: settings.playerPicture,
    );
    final (hostEnd, playerEnd) = core.localLinks();
    playerEnd.messages.listen((json) {
      final message = core.HostMessage.parse(json);
      if (!mounted || host != _host) return;
      switch (message) {
        case core.LobbyMessage():
          host.start();
        case core.SnapshotMessage(game: final id, :final body):
          final running = _game;
          if (running != null) {
            running.receive(body);
            return;
          }
          setState(
            () => _game = openTable(
              id,
              body,
              send: (m) => playerEnd.send(m.toJson()),
              onNextRound: host.nextRound,
              onRoundEnd: (table) =>
                  settings.keepSaved(setup.kind, setup.savedAfter(table)),
              pace: pace,
              quickSelect: () => settings.quickSelect,
            ),
          );
        case core.SaidMessage(:final seat, :final taunt):
          _game?.taunts.say(seat, taunt);
        default:
          break;
      }
    });
    host.connect(hostEnd);
    playerEnd.send(
      core.HelloMessage(name: tr('Du', 'You'), token: 'du').toJson(),
    );
  }

  void _playAgain() {
    final old = _game;
    _host?.close();
    setState(() => _game = null);
    _start(null);
    old?.dispose();
  }

  @override
  void dispose() {
    final host = _host;
    _host = null;
    host?.close();
    _game?.dispose();
    super.dispose();
  }

  Future<void> _confirmLeave(HostedTableController game) async {
    final done = game.stage == TableStage.roundOver
        ? game.roundNumber
        : game.roundNumber - 1;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => LeaveGameDialog(completedRounds: done),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final game = _game;
    // Nur für einen Augenblick, bis die Karten ausgeteilt sind.
    if (game == null) return const Scaffold();
    return ListenableBuilder(
      listenable: game,
      builder: (context, _) => PopScope(
        canPop: game.stage == TableStage.matchOver,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) _confirmLeave(game);
        },
        child: showTable(
          game,
          matchOverActions: [
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(tr('Zum Start', 'Back to start')),
            ),
            FilledButton(
              onPressed: _playAgain,
              child: Text(tr('Neue Partie', 'New game')),
            ),
          ],
        ),
      ),
    );
  }
}
