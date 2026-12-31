import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/card_table_controller.dart';
import 'package:kom_app/duel_controller.dart';
import 'package:kom_app/lan/lan_session.dart';
import 'package:kom_app/lan/table_player.dart';
import 'package:kom_app/main.dart';
import 'package:kom_app/screens/lan_table_screen.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/widgets/duel_table.dart';
import 'package:kom_app/widgets/hand_view.dart';
import 'package:kom_app/widgets/playing_card.dart';
import 'package:kom_app/widgets/seat_view.dart';
import 'package:kom_app/widgets/table_corner.dart';
import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart';
import 'package:whist_core/whist_core.dart' as core;

import 'helpers.dart';

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

DuelController _game(WidgetTester tester) =>
    tester.widget<DuelTable>(find.byType(DuelTable)).game;

/// Spielt über die Oberfläche, bis die Runde vorbei ist. [check] läuft nach
/// jedem Schritt.
Future<void> _playRound(WidgetTester tester, {void Function()? check}) async {
  for (var i = 0; i < 2000; i++) {
    final game = _game(tester);
    if (game.stage == TableStage.roundOver ||
        game.stage == TableStage.matchOver) {
      await tester.pump(const Duration(milliseconds: 500));
      return;
    }
    if (game.stage == TableStage.yourTurn) {
      game.toggle(game.playableCards.first);
      await tester.pump();
      await tester.tap(find.text('Legen'));
    }
    await tester.pump(const Duration(milliseconds: 100));
    check?.call();
  }
  fail('Die Runde endet nicht');
}

String _setup() => jsonEncode(
  // Eine Runde bringt höchstens 7 Punkte, es folgt also immer eine zweite.
  const WhistSetup(
    variant: WhistVariant.duel,
    rules: core.WhistRules(target: 10),
  ).toJson(),
);

void main() {
  for (final size in const [
    Size(320, 568),
    Size(390, 844),
    Size(844, 390),
    Size(820, 1180),
    Size(1376, 1032),
  ]) {
    testWidgets('$size: eine Runde zu zweit ohne Layoutfehler', (tester) async {
      _setSize(tester, size);
      final settings = await testSettings({
        'game': 'whist',
        'pace': 'fast',
        'whistSetup': _setup(),
      });
      await tester.pumpWidget(KomApp(settings: settings));
      expect(find.text('Whist zu zweit mit Stapel'), findsOneWidget);
      await _tapText(tester, 'Neue Partie');
      await tester.pump();
      expect(find.text('Stapel: 26'), findsOneWidget);
      expect(find.byType(SeatView), findsOneWidget);

      var checkedTricks = 0;
      var announced = false;
      int? rowCount;
      await _playRound(
        tester,
        check: () {
          final game = _game(tester);
          expect(game.hand.toSet(), hasLength(game.handSizes[0]));
          if (!game.board.counts) {
            final rows = {
              for (final e
                  in find
                      .descendant(
                        of: find.byType(HandView),
                        matching: find.byType(AnimatedPositioned),
                      )
                      .evaluate())
                (e.widget as AnimatedPositioned).top!.round(),
            };
            expect(rows, hasLength(rowCount ??= rows.length));
          }
          announced |= find
              .text('Stapel leer: Ab jetzt zählen die Stiche')
              .evaluate()
              .isNotEmpty;
          // Kurz vor dem Abräumen liegen beide Karten still.
          if (game.pile.length != 2 || game.active != null) return;
          if (game.sweepTo != null) return;
          checkedTricks++;
          final things = [
            tester.getRect(find.byType(SeatView)).deflate(8),
            for (final e in find.byType(TableCorner).evaluate())
              tester.getRect(find.byWidget(e.widget)),
            for (final play in game.pile)
              tester.getRect(
                find.descendant(
                  of: find.byKey(ValueKey(play.id)),
                  matching: find.byType(PlayingCard),
                ),
              ),
          ];
          for (final (i, a) in things.indexed) {
            for (final b in things.skip(i + 1)) {
              final shared = a.intersect(b);
              expect(
                shared.width <= 6 || shared.height <= 6,
                isTrue,
                reason: '$a verdeckt $b',
              );
            }
          }
        },
      );
      expect(tester.takeException(), isNull);
      expect(checkedTricks, greaterThan(20));
      expect(announced, isTrue);
      expect(find.textContaining('Runde geht an'), findsOneWidget);
      final saved =
          (await AppSettings.load()).savedOf(GameKind.whist) as SavedWhist;
      expect(saved.completedRounds, 1);
      expect(saved.setup.variant, WhistVariant.duel);

      await tester.tap(find.byTooltip('Partie verlassen'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await _tapText(tester, 'Verlassen');
      await tester.pumpAndSettle();
      final [own, other] = saved.scores;
      await _tapText(tester, 'Fortsetzen: Runde 2, Stand $own : $other');
      await tester.pump(const Duration(milliseconds: 100));
      expect(_game(tester).roundNumber, 2);
      expect(_game(tester).scores, saved.scores);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  }

  testWidgets('Variante wählen, eigene Regeln, bleibt gespeichert', (
    tester,
  ) async {
    _setSize(tester, const Size(390, 844));
    await tester.pumpWidget(
      KomApp(settings: await testSettings({'game': 'whist'})),
    );
    expect(find.text('Klassisches Whist zu viert'), findsOneWidget);
    await _tapText(tester, 'Zu zweit');
    await _tapText(tester, 'Spielregeln');
    await tester.pumpAndSettle();
    expect(find.text('Mit Stapel'), findsOneWidget);
    final reloaded = await AppSettings.load();
    expect(reloaded.whistSetup.variant, WhistVariant.duel);
    expect(reloaded.tableSetup.size, 2);
  });

  testWidgets('Tisch im WLAN: Warteraum und Spiel zu zweit', (tester) async {
    _setSize(tester, const Size(320, 568));
    final session = LanSession.host(
      TablePlayer(name: 'Johny', token: 'gastgeber'),
      tableGame: const WhistSetup(variant: WhistVariant.duel).tableGame(),
      size: 2,
      port: 0,
    );
    await tester.pumpWidget(
      SettingsScope(
        settings: await testSettings(),
        child: MaterialApp(
          theme: komTheme(Cloth.petrol),
          home: LanTableScreen(session: session),
        ),
      ),
    );
    final (hostEnd, guestEnd) = core.localLinks();
    session.host!.connect(hostEnd);
    guestEnd.messages.listen((_) {});
    guestEnd.send(const core.HelloMessage(name: 'Ben', token: 'b').toJson());
    await tester.pump();
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Whist zu zweit bis 5 Punkte'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Partie starten'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    expect(_game(tester).nameOf(DuelController.opponent), 'Ben');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  test('Spielstände aus älteren Versionen bleiben lesbar', () async {
    const saved = SavedWhist(
      setup: WhistSetup(),
      completedRounds: 2,
      lastDealer: 3,
      scores: [3, 1],
    );
    final old = saved.toJson();
    (old['setup']! as Map).remove('variant');
    final settings = await testSettings({'savedWhist': jsonEncode(old)});
    expect(
      (settings.savedOf(GameKind.whist)! as SavedWhist).setup.variant,
      WhistVariant.classic,
    );
    // Geber 3 gibt es zu zweit nicht.
    (old['setup']! as Map)['variant'] = 'duel';
    final broken = await testSettings({'savedWhist': jsonEncode(old)});
    expect(broken.savedOf(GameKind.whist), isNull);
  });
}
