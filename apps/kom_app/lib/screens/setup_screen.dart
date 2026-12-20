import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart';

import '../game_controller.dart';
import 'game_screen.dart';

/// Startbildschirm: Spielerzahl, KI-Stärke und Regel-Optionen wählen.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  int _players = 4;
  int _packs = RuleSettings.suggestedPacks(4);
  BotLevel _level = BotLevel.medium;
  bool _jokersAreWild = false;
  bool _passIsFinal = true;
  int _rounds = 10;

  void _start() {
    final setup = GameSetup(
      players: _players,
      level: _level,
      settings: RuleSettings(
        packs: _packs,
        jokersAreWild: _jokersAreWild,
        passIsFinal: _passIsFinal,
        rounds: _rounds,
      ),
    );
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => GameScreen(setup: setup)));
  }

  @override
  Widget build(BuildContext context) {
    final cardsEach = (_packs * cardsPerPack / _players).floor();
    return Scaffold(
      appBar: AppBar(title: const Text('KoM – Präsident (Test)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Stepper(
            label: 'Spieler (du + KI)',
            value: _players,
            min: 3,
            max: 8,
            onChanged: (v) => setState(() {
              _players = v;
              _packs = RuleSettings.suggestedPacks(v);
            }),
          ),
          _Stepper(
            label: 'Päckchen zu 55 Karten',
            value: _packs,
            min: 1,
            max: 4,
            onChanged: (v) => setState(() => _packs = v),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 8),
            child: Text('etwa $cardsEach Karten pro Spieler'),
          ),
          _Stepper(
            label: 'Runden',
            value: _rounds,
            min: 1,
            max: 20,
            onChanged: (v) => setState(() => _rounds = v),
          ),
          ListTile(
            title: const Text('KI-Stärke'),
            trailing: SegmentedButton<BotLevel>(
              segments: [
                for (final l in BotLevel.values)
                  ButtonSegment(value: l, label: Text(l.label)),
              ],
              selected: {_level},
              onSelectionChanged: (s) => setState(() => _level = s.first),
            ),
          ),
          SwitchListTile(
            title: const Text('Joker als Platzhalter'),
            subtitle: const Text('z. B. 9 + 9 + Joker = drei Neunen'),
            value: _jokersAreWild,
            onChanged: (v) => setState(() => _jokersAreWild = v),
          ),
          SwitchListTile(
            title: const Text('Passen ist endgültig'),
            subtitle: const Text('Wer passt, ist bis Stichende draußen'),
            value: _passIsFinal,
            onChanged: (v) => setState(() => _passIsFinal = v),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _start,
            icon: const Icon(Icons.play_arrow),
            label: const Text('Spiel starten'),
          ),
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(label),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'weniger',
            onPressed: value > min ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove),
          ),
          Text('$value', style: Theme.of(context).textTheme.titleMedium),
          IconButton(
            tooltip: 'mehr',
            onPressed: value < max ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}
