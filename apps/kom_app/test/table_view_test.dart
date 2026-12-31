import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/game_controller.dart';
import 'package:kom_app/table_controller.dart';
import 'package:kom_app/widgets/game_table.dart';
import 'package:kom_app/widgets/playing_card.dart';
import 'package:kom_app/widgets/seat_view.dart';
import 'package:kom_app/widgets/table_view.dart';
import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;

import 'helpers.dart';

void main() {
  for (final size in const [Size(390, 330), Size(390, 380), Size(390, 560)]) {
    testWidgets('$size: hoher Stapel bleibt unter dem oberen Platz', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final game = GameController(const PraesidentSetup(), random: Random(1));
      final deck = core.buildPacks(1);
      for (var i = 0; i < 4; i++) {
        game.pile.add(TablePlay(i, i, [deck[i]]));
      }
      final settings = await testSettings();
      await tester.pumpWidget(
        SettingsScope(
          settings: settings,
          child: MaterialApp(
            home: Scaffold(
              body: TableView(
                game: game,
                seatLook: (p) => praesidentSeat(game, p, settings),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      final seat = tester.getRect(find.byType(SeatView).at(1));
      for (final card in find.byType(PlayingCard).evaluate()) {
        final rect = tester.getRect(find.byWidget(card.widget));
        expect(rect.top, greaterThanOrEqualTo(seat.bottom));
      }
      await tester.pumpWidget(const SizedBox());
      game.dispose();
    });
  }
}
