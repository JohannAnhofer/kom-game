import 'package:material_ui/material_ui.dart';

/// Nachfrage beim Verlassen einer Partie, die nach jeder Runde gespeichert
/// wird.
class LeaveGameDialog extends StatelessWidget {
  const LeaveGameDialog({super.key, required this.completedRounds});

  final int completedRounds;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Partie verlassen?'),
    content: Text(
      completedRounds == 0
          ? 'Gespeichert wird nach jeder Runde. Diese erste Runde geht '
                'verloren.'
          : 'Du kannst später mit Runde ${completedRounds + 1} weiterspielen.',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Weiterspielen'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, true),
        child: const Text('Verlassen'),
      ),
    ],
  );
}
