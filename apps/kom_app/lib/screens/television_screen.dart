import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../theme.dart';
import 'home_screen.dart';
import 'lan_screen.dart';
import 'settings_screen.dart';

/// Startbildschirm auf dem Fernseher: Spiel wählen und den Tisch für alle
/// öffnen. Gespielt wird auf den Geräten der Mitspieler.
class TelevisionScreen extends StatelessWidget {
  const TelevisionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    return Scaffold(
      body: Container(
        constraints: const BoxConstraints.expand(),
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(-0.5, -0.3),
            radius: 1.3,
            colors: [settings.cloth.light, settings.cloth.dark],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          const KomIntro(
                            compact: true,
                            subtitle: 'Der Tisch für alle auf dem Fernseher',
                          ),
                          const SizedBox(height: 18),
                          FilledButton(
                            autofocus: true,
                            onPressed: () => openSharedTable(context),
                            child: const Text('Tisch eröffnen'),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Ihr spielt mit euren Handys, Tablets und '
                            'Laptops im selben WLAN. Freie Plätze übernimmt '
                            'die KI.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 16),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: KomColors.paper,
                            ),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const SettingsScreen(),
                              ),
                            ),
                            child: const Text('Einstellungen'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: SetupForm(settings: settings, watching: true),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
