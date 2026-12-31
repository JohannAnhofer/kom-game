import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/card_table_controller.dart';
import 'package:kom_app/lan/lan_session.dart';
import 'package:kom_app/lan/table_player.dart';
import 'package:kom_app/main.dart';
import 'package:kom_app/screens/lan_table_screen.dart';
import 'package:kom_app/solo_controller.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/widgets/seat_view.dart';
import 'package:kom_app/widgets/solo_table.dart';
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

SoloController _game(WidgetTester tester) =>
    tester.widget<SoloTable>(find.byType(SoloTable)).game;

/// Spielt über die Oberfläche, bis die Runde vorbei ist.
Future<void> _playRound(WidgetTester tester) async {
  var calls = _game(tester).roundNumber;
  for (var i = 0; i < 3000; i++) {
    final game = _game(tester);
    if (game.stage == TableStage.roundOver ||
        game.stage == TableStage.matchOver) {
      await tester.pump(const Duration(milliseconds: 500));
      return;
    }
    if (game.canCall) {
      // Reihum passen und das Niedrigste oder etwas Höheres ansagen.
      final call = switch (calls++ % 3) {
        0 => game.biddable.first,
        1 => core.SoloCall.pass,
        _ => game.biddable[game.biddable.length ~/ 2],
      };
      if (call == core.SoloCall.pass) {
        await tester.tap(find.text('Passen'));
      } else {
        await tester.ensureVisible(
          find.text('${soloName(call)} ${call.units}'),
        );
        await tester.pump();
        await tester.tap(find.text('${soloName(call)} ${call.units}'));
        await tester.pump();
        await tester.tap(
          find.widgetWithText(FilledButton, switch (call) {
            core.SoloCall.cop => 'Mitgehen',
            _ => 'Ansagen',
          }),
        );
      }
    } else if (game.canNameTrump) {
      await tester.tap(find.byTooltip(RegExp('ist Trumpf')).first);
    } else if (game.canSelect) {
      game.toggle(game.playableCards.last);
      await tester.pump();
      await tester.tap(find.text('Legen'));
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
  fail('Die Runde endet nicht');
}

/// Ein Tisch mit vorgegebener Verteilung; der Mensch ist Platz [seat], und
/// jeder hat eine ganze Farbe: links vom Geber Herz, dann Kreuz, Karo und der
/// Geber Pik.
class _FixedTable {
  _FixedTable(this.seat) {
    List<core.Card> suit(core.Suit suit) => core
        .whistSorted(core.whistDeck.where((c) => c.suit == suit))
        .reversed
        .toList();
    final hands = [
      suit(core.Suit.hearts),
      suit(core.Suit.clubs),
      suit(core.Suit.diamonds),
      suit(core.Suit.spades),
    ];
    match.deal([
      for (var i = 0; i < 13; i++)
        for (final hand in hands) hand[i],
    ]);
  }

  final int seat;
  final match = core.SoloMatch();
  late final game = SoloController(
    first: _snapshot,
    send: (m) {
      if (m is! core.MoveMessage) return;
      switch (m.action) {
        case core.SoloMoveMessage.callName:
          match.call(seat, core.SoloCall.values[m.cards.single]);
        case core.SoloMoveMessage.trumpName:
          match.nameTrump(seat, core.Suit.values[m.cards.single]);
        default:
          match.play(seat, core.whistDeck[m.cards.single]);
      }
      update();
    },
    pace: () => 0,
  );

  core.SoloSnapshot get _snapshot => core.SoloSnapshot.of(match, const [
    core.SeatInfo('Anna', core.SeatStatus.bot),
    core.SeatInfo('Resi', core.SeatStatus.bot),
    core.SeatInfo('Franz', core.SeatStatus.bot),
    core.SeatInfo('Sepp', core.SeatStatus.bot),
  ], seat);

  void update() => game.receive(_snapshot.toJson());

  void call(List<core.SoloCall> calls) {
    for (final call in calls) {
      match.call(match.toMove!, call);
    }
  }

  void playTrick() {
    for (var i = 0; i < 4; i++) {
      match.play(match.toMove!, match.legalCards().first);
    }
  }

  Future<void> show(WidgetTester tester) async {
    await tester.pumpWidget(
      SettingsScope(
        settings: await testSettings(),
        child: MaterialApp(
          theme: komTheme(Cloth.petrol),
          home: SoloTable(game: game, matchOverActions: const []),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    game.dispose();
  }
}

const _sizes = [
  Size(320, 568),
  Size(390, 844),
  Size(844, 390),
  Size(820, 1180),
];

void main() {
  for (final size in _sizes) {
    testWidgets('$size: ganze Partie ohne Layoutfehler', (tester) async {
      _setSize(tester, size);
      final settings = await testSettings({
        'game': 'whist',
        'pace': 'fast',
        'whistSetup': jsonEncode(
          const WhistSetup(
            variant: WhistVariant.solo,
            soloRules: core.SoloRules(rounds: 4),
          ).toJson(),
        ),
      });
      await tester.pumpWidget(KomApp(settings: settings));
      await _tapText(tester, 'Neue Partie');
      await tester.pump();
      expect(find.byType(SeatView), findsNWidgets(3));
      expect(find.text('Runde 1 von 4'), findsOneWidget);

      var completed = 0;
      while (true) {
        await _playRound(tester);
        expect(tester.takeException(), isNull);
        final game = _game(tester);
        if (!game.board.isThrownIn) completed++;
        expect(game.scores.reduce((a, b) => a + b), 0);
        final saved =
            (await AppSettings.load()).savedOf(GameKind.whist) as SavedWhist?;
        if (game.stage == TableStage.matchOver) {
          expect(completed, 4);
          expect(saved, isNull);
          expect(find.textContaining('die Partie'), findsOneWidget);
          break;
        }
        expect(saved!.completedRounds, completed);
        expect(saved.scores, game.scores);
        await _tapText(tester, 'Nächste Runde');
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('$size: alle Ansagen sind zu sehen und erklärt', (
      tester,
    ) async {
      _setSize(tester, size);
      final table = _FixedTable(1);
      await table.show(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Willst du etwas ansagen?'), findsOneWidget);
      for (final call in table.game.biddable) {
        final chip = find.text('${soloName(call)} ${call.units}');
        await tester.ensureVisible(chip);
        await tester.pump();
        await tester.tap(chip);
        await tester.pump();
        expect(find.text(soloHint(call)), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.widgetWithText(FilledButton, 'Ansagen'));
      await table.settle(tester);
      expect(table.match.board.contract, core.SoloCall.slam);
      await table.close(tester);
    });

    testWidgets('$size: offene Misère zeigt die Hand nach dem ersten Stich', (
      tester,
    ) async {
      _setSize(tester, size);
      final table = _FixedTable(0)
        ..call([
          core.SoloCall.pass,
          core.SoloCall.openMisere,
          core.SoloCall.pass,
          core.SoloCall.pass,
        ]);
      await table.show(tester);
      expect(
        find.textContaining('nach dem ersten Stich offen'),
        findsOneWidget,
      );
      expect(table.game.openHand, isNull);
      table
        ..match.play(1, table.match.legalCards().first)
        ..match.play(2, table.match.legalCards().first)
        ..match.play(3, table.match.legalCards().first)
        ..update();
      await table.settle(tester);
      table.game
        ..toggle(table.game.hand.first)
        ..playSelected();
      await table.settle(tester);
      expect(tester.takeException(), isNull);
      expect(table.game.openHand, table.match.hand(2).reversed);
      expect(find.text('2 3 4 5 6 7 8 9 10 B D K'), findsOneWidget);
      expect(find.text('Offene Misère: Franz'), findsOneWidget);
      await table.close(tester);
    });
  }

  testWidgets('Vorschlag, Mitgehen und Ergebnis', (tester) async {
    _setSize(tester, const Size(320, 568));
    final table = _FixedTable(0)
      ..call([core.SoloCall.prop, core.SoloCall.pass, core.SoloCall.pass]);
    await table.show(tester);
    expect(find.text('Resi: Vorschlag'), findsOneWidget);
    await tester.tap(find.text('Mitgehen 1'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Mitgehen'));
    await table.settle(tester);
    expect(find.text('Vorschlag: Resi und Du'), findsOneWidget);
    expect(find.text('Partner'), findsOneWidget);
    expect(find.text('Gegner'), findsNWidgets(2));
    while (table.match.toMove != null) {
      table.playTrick();
    }
    table.update();
    for (var i = 0; i < 10; i++) {
      await table.settle(tester);
    }
    expect(find.text('Ihr schafft den Vorschlag'), findsOneWidget);
    expect(find.text('8 von 8 Stichen'), findsOneWidget);
    expect(find.text('+1'), findsNWidgets(2));
    expect(find.text('−1'), findsNWidgets(2));
    await table.close(tester);
  });

  testWidgets('eigenen Trumpf bestimmen, aber nicht die offene Farbe', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 568));
    final table = _FixedTable(1)
      ..call([
        core.SoloCall.abundance,
        core.SoloCall.pass,
        core.SoloCall.pass,
        core.SoloCall.pass,
      ]);
    await table.show(tester);
    expect(find.text('Wähle deinen Trumpf'), findsOneWidget);
    expect(find.byTooltip('Pik ist Trumpf'), findsNothing);
    await tester.tap(find.byTooltip('Herz ist Trumpf'));
    await table.settle(tester);
    expect(table.match.board.trump, core.Suit.hearts);
    expect(find.text('Du spielst an'), findsOneWidget);
    await table.close(tester);
  });

  testWidgets('alle passen: Hinweis, und die Runde zählt nicht', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 568));
    final table = _FixedTable(0)
      ..call([core.SoloCall.pass, core.SoloCall.pass, core.SoloCall.pass]);
    await table.show(tester);
    await tester.tap(find.text('Passen'));
    await table.settle(tester);
    expect(find.text('Alle passen'), findsOneWidget);
    expect(find.text('Runde 1 von 8'), findsOneWidget);
    table
      ..match.startNextRound()
      ..update();
    await table.settle(tester);
    expect(find.text('Runde 1 von 8'), findsOneWidget);
    await table.close(tester);
  });

  testWidgets('Fortsetzen, eigene Regeln, Rundenzahl bleibt gespeichert', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 568));
    final settings = await testSettings({'game': 'whist'});
    settings.keepSaved(
      GameKind.whist,
      const SavedWhist(
        setup: WhistSetup(variant: WhistVariant.solo),
        completedRounds: 2,
        lastDealer: 1,
        scores: [-2, 6, -2, -2],
      ),
    );
    final reloaded = await AppSettings.load();
    await tester.pumpWidget(KomApp(settings: reloaded));
    await _tapText(tester, 'Solo');
    await _tapText(tester, '12');
    expect(find.text('Solo-Whist mit Ansagen'), findsOneWidget);
    expect((await AppSettings.load()).whistSetup.soloRules.rounds, 12);
    await _tapText(tester, 'Spielregeln');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Schlemm: 6 Punkte'), 200);
    await goBack(tester);
    await tester.pumpAndSettle();
    await _tapText(tester, 'Fortsetzen: Runde 3, du hast −2');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Runde 3 von 8'), findsOneWidget);
    expect(_game(tester).scores, [-2, 6, -2, -2]);
    expect(_game(tester).dealer, 2);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  test('unlesbarer Spielstand wird ignoriert', () async {
    final broken = const SavedWhist(
      setup: WhistSetup(variant: WhistVariant.solo),
      completedRounds: 2,
      lastDealer: 1,
      scores: [3, 0, 0, 0],
    ).toJson();
    final settings = await testSettings({'savedWhist': jsonEncode(broken)});
    expect(settings.savedOf(GameKind.whist), isNull);
  });

  testWidgets('gemeinsam im WLAN', (tester) async {
    _setSize(tester, const Size(320, 568));
    final session = LanSession.host(
      TablePlayer(name: 'Johny', token: 'gastgeber'),
      tableGame: const WhistSetup(variant: WhistVariant.solo).tableGame(),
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
    final (hostEnd, guestEnd) = core.localLinks();
    session.host!.connect(hostEnd);
    guestEnd.messages.listen((_) {});
    guestEnd.send(const core.HelloMessage(name: 'Ben', token: 'b').toJson());
    await tester.pump();
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Solo-Whist mit Ansagen, 8 Runden'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Partie starten'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    expect(_game(tester).nameOf(1), 'Ben');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
