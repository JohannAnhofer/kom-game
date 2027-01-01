import 'package:card_core/card_core.dart' as core show Card;
import 'package:card_core/card_core.dart' show Suit, tr;
import 'package:material_ui/material_ui.dart';

import '../card_table_controller.dart';
import 'playing_card.dart' show suitName;
import 'table_scaffold.dart';

/// Die Spielfläche einer Partie, für jedes Spiel ein eigener Nachkomme.
abstract class GameTable<G extends CardTableController>
    extends StatelessWidget {
  const GameTable({
    super.key,
    required this.game,
    required this.matchOverActions,
    this.nextRoundHint,
    this.banner,
  });

  final G game;

  /// Tasten unter dem Endstand.
  final List<Widget> matchOverActions;

  /// Steht statt der Taste „Nächste Runde“, wenn jemand anderes sie startet.
  final String? nextRoundHint;

  /// Hinweis über dem Tisch, z. B. wenn die Verbindung weg ist.
  final Widget? banner;

  /// Der Tisch, wie er gerade aussieht.
  @protected
  Widget buildTable(BuildContext context);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: game,
    builder: (context, _) => buildTable(context),
  );

  /// Führt [action] aus und lässt das Gerät dabei kurz vibrieren.
  @protected
  VoidCallback thump(BuildContext context, VoidCallback action) => () {
    thumpHaptic(context);
    action();
  };

  /// Wie [thump], aber nur ganz leicht.
  @protected
  VoidCallback tick(BuildContext context, VoidCallback action) => () {
    tickHaptic(context);
    action();
  };

  /// Die Tasten nach der Runde. Neben dem Hinweis und nicht auf der Tafel: Im
  /// Querformat oder mit vielen Spielern müsste man dort erst zur Taste
  /// scrollen.
  @protected
  List<Widget> roundOverActions({
    required VoidCallback onLog,
    String? nextRound,
  }) => [
    LogButton(onPressed: onLog),
    if (game.stage == TableStage.roundOver && nextRoundHint == null) ...[
      const SizedBox(width: 6),
      FilledButton(
        onPressed: game.nextRound,
        child: Text(nextRound ?? tr('Nächste Runde', 'Next round')),
      ),
    ],
  ];

  /// Die Taste zum Legen der gewählten Karten; ohne [play] ist sie aus.
  @protected
  Widget playButton(BuildContext context, VoidCallback? play) => FilledButton(
    onPressed: play == null ? null : thump(context, play),
    child: Text(tr('Legen', 'Play')),
  );

  /// Was am Tisch gerade passiert, sonst wer dran ist.
  @protected
  String get waitingPrompt {
    if (game.message case final message?) return message;
    final p = game.active;
    return p == null || p == game.human
        ? ''
        : tr('${game.nameOf(p)} ist dran', "It's ${game.nameOf(p)}'s turn");
  }

  /// Was mit der gewählten Karte zu tun ist, siehe
  /// [CardTableController.toggle].
  @protected
  String get tapAgainPrompt =>
      tr('Noch einmal tippen zum Legen', 'Tap again to play');

  /// Was auf die Farbe [led] zu legen ist; `null` heißt anspielen.
  @protected
  String followPrompt(Suit? led, {bool hasTrumps = true}) {
    if (led == null) return tr('Du spielst an', 'You lead');
    final german = suitName(led);
    final english = german.toLowerCase();
    if (game.hand.any((c) => c is core.Card && c.suit == led)) {
      return tr('Bediene $german', 'Follow suit: $english');
    }
    return hasTrumps
        ? tr(
            'Kein $german: trumpfen oder abwerfen',
            'No $english: trump or discard',
          )
        : tr('Kein $german: abwerfen', 'No $english: discard');
  }
}
