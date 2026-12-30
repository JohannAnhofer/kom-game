import 'package:card_core/card_core.dart' as core;
import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../card_table_controller.dart';
import '../widgets/leave_game_dialog.dart';

/// Eine Partie gegen die KI auf diesem Gerät. Sie läuft über dieselbe
/// Tischleitung wie im WLAN, nur ohne Netz.
class LocalTableScreen extends StatefulWidget {
  const LocalTableScreen({
    super.key,
    required this.size,
    required this.firstGame,
    required this.nextGame,
    required this.createTable,
    required this.buildTable,
  });

  /// Plätze am Tisch.
  final int size;

  /// Das Spiel für die erste Partie, vielleicht ab einem Spielstand.
  final core.TableGame firstGame;

  /// Das Spiel für jede weitere Partie.
  final core.TableGame nextGame;

  /// Baut den Tisch zum ersten Stand [body].
  final HostedTable Function(
    Map<String, Object?> body,
    void Function(core.PlayerMessage) send,
    VoidCallback onNextRound,
    double Function() pace,
  )
  createTable;

  /// Zeigt den Tisch mit [matchOverActions] unter dem Endstand.
  final Widget Function(HostedTable table, List<Widget> matchOverActions)
  buildTable;

  @override
  State<LocalTableScreen> createState() => _LocalTableScreenState();
}

class _LocalTableScreenState extends State<LocalTableScreen> {
  core.TableHost? _host;
  HostedTable? _game;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_host == null) _start(widget.firstGame);
  }

  void _start(core.TableGame game) {
    final settings = SettingsScope.of(context);
    double pace() => settings.pace.factor;
    final host = _host = core.TableHost(
      size: widget.size,
      game: game,
      pace: pace,
      reservedFace: settings.playerPicture,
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
            () => _game = widget.createTable(
              body,
              (m) => playerEnd.send(m.toJson()),
              host.nextRound,
              pace,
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
    _start(widget.nextGame);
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

  Future<void> _confirmLeave(HostedTable game) async {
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
        child: widget.buildTable(game, [
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(tr('Zum Start', 'Back to start')),
          ),
          FilledButton(
            onPressed: _playAgain,
            child: Text(tr('Neue Partie', 'New game')),
          ),
        ]),
      ),
    );
  }
}
