import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/game_controller.dart';
import 'package:praesident_core/praesident_core.dart';

void main() {
  test('Mensch beginnt in Runde 1 nicht automatisch (Geber ist Platz 0)', () {
    final game = GameController(const GameSetup(), random: Random(3));
    // Links vom Geber (Platz 0) sitzt Platz 1: die KI spielt zuerst.
    expect(game.match.round!.toMove, 1);
    // 110 Karten: Platz 1 und 2 bekommen 28, der Geber 27.
    expect(game.hand, hasLength(27));
    game.dispose();
  });

  testWidgets('KI-Züge laufen, bis der Mensch dran ist', (tester) async {
    final game = GameController(
      const GameSetup(),
      random: Random(5),
      botDelay: const Duration(milliseconds: 10),
    );
    for (var i = 0; i < 20 && !game.isHumanTurn; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(game.isHumanTurn || game.match.phase != MatchPhase.playing, isTrue);
    game.dispose();
  });

  testWidgets('eine ganze Runde lässt sich mit einfachen Zügen spielen', (
    tester,
  ) async {
    final game = GameController(
      const GameSetup(settings: RuleSettings(rounds: 2)),
      random: Random(11),
      botDelay: Duration.zero,
    );
    final helper = MediumBot();
    for (var step = 0; step < 2000; step++) {
      if (game.match.phase == MatchPhase.matchOver) break;
      if (game.match.phase == MatchPhase.roundOver) {
        game.nextRound();
      } else if (game.humanReturnCount > 0) {
        final cards = helper.chooseReturnCards(
          game.hand,
          game.humanReturnCount,
        );
        cards.forEach(game.toggle);
        game.returnSelected();
      } else if (game.isHumanTurn) {
        final view = PlayerView.fromRound(game.round!, GameController.human);
        final move = helper.chooseMove(view);
        if (move.isPass) {
          game.pass();
        } else {
          move.cards!.forEach(game.toggle);
          game.playSelected();
        }
      }
      await tester.pump(const Duration(milliseconds: 1));
    }
    expect(game.match.phase, MatchPhase.matchOver);
    game.dispose();
  });
}
