import 'package:card_core/card_core.dart' show tr;
import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;

import '../app_settings.dart';
import '../game_controller.dart';
import '../table_controller.dart';
import '../widgets/game_table.dart';
import '../widgets/leave_game_dialog.dart';

/// Eine Partie gegen die KI auf diesem Gerät.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.setup,
    this.resumeFrom,
    this.controller,
  });

  final GameSetup setup;
  final SavedGame? resumeFrom;

  /// Für Tests injizierbar.
  final GameController? controller;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  GameController? _controller;

  GameController get _game => _controller!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= widget.controller ?? _create(widget.resumeFrom);
  }

  GameController _create(SavedGame? resumeFrom) {
    final settings = SettingsScope.of(context);
    return GameController(
      widget.setup,
      resumeFrom: resumeFrom,
      pace: () => settings.pace.factor,
      quickSelect: () => settings.quickSelect,
      onRoundSaved: (saved) => settings.savedGame = saved,
      ownPicture: settings.playerPicture,
    );
  }

  void _playAgain() {
    final old = _game;
    setState(() => _controller = _create(null));
    old.dispose();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _confirmLeave() async {
    final done = _game.match.phase == core.MatchPhase.roundOver
        ? _game.match.roundNumber
        : _game.match.roundNumber - 1;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => LeaveGameDialog(completedRounds: done),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _game,
      builder: (context, _) => PopScope(
        canPop: _game.stage == TableStage.matchOver,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) _confirmLeave();
        },
        child: GameTable(
          game: _game,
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
