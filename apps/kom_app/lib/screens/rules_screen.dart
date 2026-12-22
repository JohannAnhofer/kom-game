import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;

import '../app_settings.dart';
import '../theme.dart';

/// Kurzfassung der Spielregeln.
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final scum = settings.titleLabel(core.Title.scum);
    final viceScum = settings.titleLabel(core.Title.viceScum);
    final sections = [
      (
        'Ziel',
        'Werde deine Karten als Erster los. Wer als Erster fertig ist, wird '
            'Präsident, der Letzte wird $scum.',
      ),
      (
        'Kartenwerte',
        'Von niedrig nach hoch: 3, 4, 5, 6, 7, 8, 9, 10, Bube, Dame, König, '
            'Ass, 2, Joker. Die Farben zählen nicht.',
      ),
      (
        'Ein Stich',
        'Wer anspielt, legt eine oder mehrere Karten vom gleichen Rang. Reihum '
            'legt jeder genauso viele Karten mit höherem Rang oder passt. Wer '
            'gepasst hat, ist bis zum Ende des Stichs draußen. Wer zuletzt '
            'gelegt hat, gewinnt den Stich und spielt neu an. Kannst du nichts '
            'Höheres legen, passt das Spiel automatisch für dich.',
      ),
      (
        'Joker',
        'Joker sind nicht zu schlagen. Legt jemand einen oder mehrere Joker, '
            'endet der Stich sofort, und er spielt neu an. Ist „Joker als '
            'Platzhalter“ eingeschaltet, zählt ein Joker neben anderen Karten '
            'wie deren Rang, und der Stich läuft weiter.',
      ),
      (
        'Varianten',
        'Mit „Jeder nur einmal“ endet der Stich, sobald jeder einmal gelegt '
            'oder gepasst hat. Mit „Wiedereinsteigen“ darf man nach dem Passen '
            'im selben Stich wieder legen. Beides stellst du vor der Partie '
            'unter „Regeln der Partie“ ein.',
      ),
      (
        'Kartentausch',
        'Ab der zweiten Runde gibt $scum seine 2 besten Karten an den '
            'Präsidenten und bekommt 2 beliebige zurück. $viceScum und '
            'Vizepräsident tauschen genauso eine Karte. Danach spielt der '
            'Präsident an. Zu dritt gibt es keine Vize-Ämter.',
      ),
      (
        'Punkte',
        'Je Runde bekommt der Präsident 3 Punkte, der Vizepräsident 2 und '
            'jeder aus dem Volk 1. Die beiden Letzten gehen leer aus. Nach der '
            'letzten Runde gewinnt, wer die meisten Punkte hat.',
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Spielregeln')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              children: [
                for (final (title, text) in sections) ...[
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: displayFont,
                      fontWeight: FontWeight.w600,
                      fontSize: 22,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 2, bottom: 18),
                    child: Text(
                      text,
                      style: const TextStyle(fontSize: 16, height: 1.45),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
