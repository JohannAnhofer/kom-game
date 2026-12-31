import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/card_table_controller.dart';
import 'package:kom_app/lan/lan_session.dart';
import 'package:kom_app/lan/table_player.dart';
import 'package:kom_app/main.dart';
import 'package:kom_app/screens/lan_table_screen.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/whist_controller.dart';
import 'package:kom_app/widgets/hand_view.dart';
import 'package:kom_app/widgets/playing_card.dart';
import 'package:kom_app/widgets/seat_view.dart';
import 'package:kom_app/widgets/whist_table.dart';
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

WhistController _game(WidgetTester tester) =>
    tester.widget<WhistTable>(find.byType(WhistTable)).game;

/// Spielt über die Oberfläche, bis die Runde vorbei ist. [check] läuft nach
/// jedem Schritt.
Future<void> _playRound(WidgetTester tester, {void Function()? check}) async {
  for (var i = 0; i < 1000; i++) {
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
    await tester.pump(const Duration(milliseconds: 200));
    check?.call();
  }
  fail('Die Runde endet nicht');
}

void main() {
  for (final size in const [
    Size(320, 568),
    Size(390, 844),
    Size(844, 390),
    Size(820, 1180),
  ]) {
    testWidgets('$size: eine Runde Whist ohne Layoutfehler', (tester) async {
      _setSize(tester, size);
      final settings = await testSettings({
        'game': 'whist',
        'pace': 'fast',
        // Eine Runde bringt höchstens 7 Punkte, es folgt also immer eine
        // zweite.
        'whistSetup': jsonEncode(
          const WhistSetup(rules: core.WhistRules(target: 10)).toJson(),
        ),
      });
      await tester.pumpWidget(KomApp(settings: settings));
      await _tapText(tester, 'Neue Partie');
      await tester.pump();
      expect(find.text('Trumpf'), findsOneWidget);
      expect(find.byType(SeatView), findsNWidgets(3));

      var checkedTricks = 0;
      await _playRound(
        tester,
        check: () {
          final game = _game(tester);
          // Kurz vor dem Abräumen liegen alle vier Karten still.
          if (game.pile.length != 4 || game.active != null) return;
          if (game.sweepTo != null) return;
          checkedTricks++;
          final things = [
            for (final e in find.byType(SeatView).evaluate())
              tester.getRect(find.byWidget(e.widget)).deflate(8),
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
      expect(checkedTricks, greaterThan(5));
      expect(find.textContaining('Runde geht an'), findsOneWidget);
      // Auch im Querformat ohne Scrollen zu erreichen.
      expect(find.text('Nächste Runde').hitTestable(), findsOneWidget);
      final saved =
          (await AppSettings.load()).savedOf(GameKind.whist) as SavedWhist;
      expect(saved.completedRounds, 1);

      await tester.tap(find.byTooltip('Partie verlassen'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('mit Runde 2'), findsOneWidget);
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

  testWidgets('erster Tipp wählt, zweiter legt, Falsches geht nicht', (
    tester,
  ) async {
    _setSize(tester, const Size(390, 844));
    await tester.pumpWidget(
      KomApp(settings: await testSettings({'game': 'whist'})),
    );
    await _tapText(tester, 'Neue Partie');
    for (var i = 0; _game(tester).stage != TableStage.yourTurn; i++) {
      if (i > 100) fail('Der Mensch kommt nicht dran');
      await tester.pump(const Duration(milliseconds: 200));
    }
    // Austeilen und Seitenwechsel abwarten.
    await tester.pump(const Duration(seconds: 1));
    final game = _game(tester);
    for (final c in game.hand.where((c) => !game.playableCards.contains(c))) {
      game.toggle(c);
    }
    expect(game.selected, isEmpty);
    final card = game.sortedHand.lastWhere(game.playableCards.contains);
    final finder = find.descendant(
      of: find.byType(HandView),
      matching: find.byWidgetPredicate(
        (w) => w is PlayingCard && w.card == card,
      ),
    );
    Offset spot() => tester.getTopLeft(finder) + const Offset(6, 20);
    await tester.tapAt(spot());
    await tester.pump(const Duration(milliseconds: 300));
    expect(game.selected, {card});
    expect(find.text('Noch einmal tippen zum Legen'), findsOneWidget);
    await tester.tapAt(spot());
    await tester.pump(const Duration(milliseconds: 100));
    expect(game.hand, isNot(contains(card)));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('Spielwahl zeigt eigene Einstellungen und Regeln', (
    tester,
  ) async {
    _setSize(tester, const Size(390, 844));
    await tester.pumpWidget(KomApp(settings: await testSettings()));
    expect(find.text('Gegner'), findsOneWidget);
    await _tapText(tester, 'Whist');
    expect(find.text('Gegner'), findsNothing);
    await _tapText(tester, '7');
    await _tapText(tester, 'Spielregeln');
    await tester.pumpAndSettle();
    expect(find.text('Austeilen und Trumpf'), findsOneWidget);
    final reloaded = await AppSettings.load();
    expect(reloaded.game, GameKind.whist);
    expect(reloaded.whistSetup.rules.target, 7);
  });

  testWidgets(
    'Schalter für Honneurs und Robber bleiben beim Ändern des Ziels an',
    (tester) async {
      _setSize(tester, const Size(320, 568));
      await tester.pumpWidget(
        KomApp(settings: await testSettings({'game': 'whist'})),
      );
      await _tapText(tester, 'Honneurs');
      await _tapText(tester, 'Robber');
      await _tapText(tester, '10');
      final rules = (await AppSettings.load()).whistSetup.rules;
      expect((rules.target, rules.honours, rules.rubber), (10, true, true));
      await _tapText(tester, WhistVariant.duel.label);
      expect(find.text('Honneurs'), findsNothing);
      expect(find.text('Robber'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Honneurs entscheiden die Partie gegen die Stiche', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 568));
    // So lange spielen, bis ein Paar weniger Stiche hat und trotzdem gewinnt.
    final random = Random(3);
    final bot = core.WhistEasyBot(random: random);
    late core.WhistMatch match;
    late int winner;
    do {
      match = core.WhistMatch(
        rules: const core.WhistRules(honours: true),
        random: random,
      );
      while (match.phase != core.MatchPhase.matchOver) {
        match.startNextRound();
        while (match.toMove != null) {
          final p = match.toMove!;
          match.play(p, bot.chooseMove(core.WhistView.of(match, p)));
        }
      }
      winner = match.scores[0] > match.scores[1] ? 0 : 1;
    } while (match.tricks[winner] > 6);

    final game = WhistController(
      first: core.WhistSnapshot.of(match, [
        for (final name in ['Anna', 'Ben', 'Cleo', 'Dora'])
          core.SeatInfo(name, core.SeatStatus.bot),
      ], winner),
      send: (_) {},
      pace: () => 1,
    );
    await tester.pumpWidget(
      SettingsScope(
        settings: await testSettings(),
        child: MaterialApp(
          theme: komTheme(Cloth.petrol),
          home: WhistTable(game: game, matchOverActions: const []),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Ihr gewinnt die Partie'), findsOneWidget);
    final points = match.honourPoints[winner];
    expect(find.textContaining(', $points für Honneurs'), findsOneWidget);
    expect(find.text('+$points'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Robber: ganze Partien nacheinander, mit Fortsetzen', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 568));
    await tester.pumpWidget(
      KomApp(settings: await testSettings({'game': 'whist', 'pace': 'fast'})),
    );
    await _tapText(tester, 'Robber');
    await _tapText(tester, 'Neue Partie');
    expect(find.text('Partie 1, bis 5 Punkte'), findsOneWidget);

    var resumed = false;
    for (var round = 0; round < 40; round++) {
      await _playRound(tester);
      expect(tester.takeException(), isNull);
      final game = _game(tester);
      final won = game.games[0] + game.games[1];
      final us = game.scores[0] > game.scores[1];
      if (game.stage == TableStage.matchOver) {
        expect(game.games, contains(2));
        expect(
          find.text(
            us ? 'Ihr gewinnt den Robber' : 'Die Gegner gewinnen den Robber',
          ),
          findsOneWidget,
        );
        expect(find.text('2 Partien'), findsOneWidget);
        expect((await AppSettings.load()).savedOf(GameKind.whist), isNull);
        expect(resumed, isTrue);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
        return;
      }
      if (!game.isGameOver) {
        await _tapText(tester, 'Nächste Runde');
        continue;
      }
      expect(find.text('Partie $won, bis 5 Punkte'), findsOneWidget);
      expect(
        find.text('Partie $won geht an ${us ? 'euch' : 'die Gegner'}'),
        findsOneWidget,
      );
      final saved =
          (await AppSettings.load()).savedOf(GameKind.whist) as SavedWhist;
      expect(saved.scores, [0, 0]);
      expect(saved.games, game.games);
      if (resumed) {
        await _tapText(tester, 'Nächste Partie');
      } else {
        resumed = true;
        await tester.tap(find.byTooltip('Partie verlassen'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await _tapText(tester, 'Verlassen');
        await tester.pumpAndSettle();
        await _tapText(tester, 'Fortsetzen: Partie ${won + 1}, Stand 0 : 0');
      }
      await tester.pump(const Duration(milliseconds: 100));
      expect(_game(tester).games, saved.games);
      expect(_game(tester).scores, [0, 0]);
      expect(find.text('Partie ${won + 1}, bis 5 Punkte'), findsOneWidget);
    }
    fail('Der Robber endet nicht');
  });

  testWidgets('Warteraum: Partner wählen und gemeinsam spielen', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 568));
    final session = LanSession.host(
      TablePlayer(name: 'Johny', token: 'gastgeber'),
      tableGame: const WhistSetup(
        rules: core.WhistRules(honours: true, rubber: true),
      ).tableGame(),
      size: 4,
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
    for (final name in ['Maximiliane W', 'Wwwwwwwwwwww', 'Ben']) {
      final (hostEnd, guestEnd) = core.localLinks();
      session.host!.connect(hostEnd);
      guestEnd.messages.listen((_) {});
      guestEnd.send(core.HelloMessage(name: name, token: name).toJson());
    }
    await tester.pump();
    await tester.pump();
    expect(find.text('Plätze am Tisch'), findsNothing);
    await tester.scrollUntilVisible(
      find.textContaining('Ein Paar sind'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.textContaining('Whist als Robber bis 5 Punkte mit Honneurs'),
      findsOneWidget,
    );
    await tester.tap(find.text('Ben').last);
    await tester.pump();
    await tester.pump();
    expect(session.lobby!.partner, 3);
    expect(find.textContaining('Johny und Ben'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Partie starten'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    expect(_game(tester).nameOf(WhistController.partner), 'Ben');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  test('unlesbarer Whist-Spielstand wird ignoriert', () async {
    const good = SavedWhist(
      setup: WhistSetup(),
      completedRounds: 2,
      lastDealer: 1,
      scores: [3, 1],
    );
    final broken = good.toJson()..['scores'] = [9, 0];
    var settings = await testSettings({'savedWhist': jsonEncode(broken)});
    expect(settings.savedOf(GameKind.whist), isNull);
    settings = await testSettings({'savedWhist': jsonEncode(good.toJson())});
    expect((settings.savedOf(GameKind.whist)! as SavedWhist).scores, [3, 1]);
  });
}
