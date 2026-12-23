import 'package:material_ui/material_ui.dart';
import 'package:whist_core/whist_core.dart' as core;

import '../app_settings.dart';
import '../card_table_controller.dart';
import '../game_setup.dart';
import '../whist_controller.dart';
import '../widgets/leave_game_dialog.dart';
import '../widgets/whist_table.dart';

/// Eine Partie Whist gegen die KI auf diesem Gerät. Sie läuft über dieselbe
/// Tischleitung wie im WLAN, nur ohne Netz.
class WhistScreen extends StatefulWidget {
  const WhistScreen({super.key, required this.setup, this.resumeFrom});

  final WhistSetup setup;
  final SavedWhist? resumeFrom;

  @override
  State<WhistScreen> createState() => _WhistScreenState();
}

class _WhistScreenState extends State<WhistScreen> {
  core.TableHost? _host;
  WhistController? _game;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_host == null) _start(widget.resumeFrom);
  }

  void _start(SavedWhist? resumeFrom) {
    final settings = SettingsScope.of(context);
    double pace() => settings.pace.factor;
    final host = _host = core.TableHost(
      size: core.whistPlayers,
      game: widget.setup.tableGame(resumeFrom: resumeFrom),
      pace: pace,
    );
    final (hostEnd, playerEnd) = core.localLinks();
    playerEnd.messages.listen((json) {
      final message = core.HostMessage.parse(json);
      if (!mounted || host != _host) return;
      switch (message) {
        case core.LobbyMessage():
          host.start();
        case core.SnapshotMessage(:final body):
          final running = _game;
          if (running != null) {
            running.receive(body);
            return;
          }
          setState(
            () => _game = WhistController(
              first: core.WhistSnapshot.fromJson(body),
              send: (m) => playerEnd.send(m.toJson()),
              onNextRound: host.nextRound,
              onRoundEnd: (table) => _save(settings, table),
              pace: pace,
            ),
          );
        case core.SaidMessage(:final seat, :final taunt):
          _game?.taunts.say(seat, taunt);
        default:
          break;
      }
    });
    host.connect(hostEnd);
    playerEnd.send(const core.HelloMessage(name: 'Du', token: 'du').toJson());
  }

  void _save(AppSettings settings, core.WhistSnapshot table) =>
      settings.savedWhist = table.phase == core.WhistPhase.matchOver
      ? null
      : SavedWhist(
          setup: widget.setup,
          completedRounds: table.roundNumber,
          lastDealer: table.dealer,
          scores: table.scores,
        );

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

  Future<void> _confirmLeave(WhistController game) async {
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
        child: WhistTable(
          game: game,
          matchOverActions: [
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Zum Start'),
            ),
            FilledButton(
              onPressed: _playAgain,
              child: const Text('Neue Partie'),
            ),
          ],
        ),
      ),
    );
  }
}
