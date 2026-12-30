import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';

/// Nachfrage beim Verlassen einer Partie, die nach jeder Runde gespeichert
/// wird.
class LeaveGameDialog extends StatelessWidget {
  const LeaveGameDialog({super.key, required this.completedRounds});

  final int completedRounds;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(tr('Partie verlassen?', 'Leave the game?')),
    content: Text(
      completedRounds == 0
          ? tr(
              'Gespeichert wird nach jeder Runde. Diese erste Runde geht '
                  'verloren.',
              'The game is saved after every round. This first round will be '
                  'lost.',
            )
          : tr(
              'Du kannst später mit Runde ${completedRounds + 1} weiterspielen.',
              'You can continue later with round ${completedRounds + 1}.',
            ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: Text(tr('Weiterspielen', 'Keep playing')),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, true),
        child: Text(tr('Verlassen', 'Leave')),
      ),
    ],
  );
}
