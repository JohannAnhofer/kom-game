import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;

import '../app_settings.dart';
import '../game_setup.dart';
import '../theme.dart';

/// Kurzfassung der Regeln von [game].
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key, required this.game});

  final GameKind game;

  static const _whist = [
    (
      'Ziel',
      'Vier Spieler bilden zwei Paare, Partner sitzen einander gegenüber. '
          'Gemeinsam wollt ihr mehr Stiche machen als die Gegner.',
    ),
    (
      'Austeilen und Trumpf',
      'Jeder bekommt 13 von 52 Karten, Joker gibt es nicht. Die letzte Karte '
          'wird offen gezeigt und gehört dem Geber. Ihre Farbe ist Trumpf. '
          'Nach jeder Runde gibt der linke Nachbar.',
    ),
    (
      'Kartenwerte',
      'Von niedrig nach hoch: 2, 3, 4, 5, 6, 7, 8, 9, 10, Bube, Dame, König, '
          'Ass.',
    ),
    (
      'Ein Stich',
      'Links vom Geber wird angespielt. Reihum legt jeder eine Karte und muss '
          'die angespielte Farbe bedienen. Wer sie nicht hat, darf trumpfen '
          'oder eine beliebige Karte abwerfen. Der höchste Trumpf gewinnt, '
          'sonst die höchste Karte der angespielten Farbe. Wer den Stich '
          'macht, spielt den nächsten an.',
    ),
    (
      'Punkte',
      'Die Stiche der Partner zählen zusammen. Für jeden Stich über sechs '
          'bekommt das Paar einen Punkt. Wer zuerst die eingestellten Punkte '
          'erreicht (5, 7 oder 10), gewinnt die Partie.',
    ),
  ];

  static List<(String, String)> _praesident(AppSettings settings) {
    final scum = settings.titleLabel(core.Title.scum);
    final viceScum = settings.titleLabel(core.Title.viceScum);
    return [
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
  }

  @override
  Widget build(BuildContext context) {
    final sections = switch (game) {
      GameKind.praesident => _praesident(SettingsScope.of(context)),
      GameKind.whist => _whist,
    };
    return Scaffold(
      appBar: AppBar(title: Text('Spielregeln: ${game.label}')),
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
