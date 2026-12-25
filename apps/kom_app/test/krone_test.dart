import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/card_table_controller.dart';
import 'package:kom_app/krone_controller.dart';
import 'package:kom_app/lan/lan_session.dart';
import 'package:kom_app/main.dart';
import 'package:kom_app/screens/lan_table_screen.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/widgets/die_view.dart';
import 'package:kom_app/widgets/krone_table.dart';
import 'package:kom_app/widgets/seat_view.dart';
import 'package:kom_games/kom_games.dart';
import 'package:krone_core/krone_core.dart' as core;
import 'package:material_ui/material_ui.dart';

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

KroneController _game(WidgetTester tester) =>
    tester.widget<KroneTable>(find.byType(KroneTable)).game;

/// Spielt über die Oberfläche, bis die Runde vorbei ist.
Future<void> _playRound(WidgetTester tester) async {
  for (var i = 0; i < 4000; i++) {
    final game = _game(tester);
    switch (game.stage) {
      case TableStage.roundOver || TableStage.matchOver:
        await tester.pump(const Duration(milliseconds: 500));
        return;
      case TableStage.returnCards:
        expect(game.tribute!.to, 0);
        final card = game.hand.first;
        game.toggle(card);
        await tester.pump();
        expect(
          game.selected,
          game.hand.where((c) => c.rank == card.rank).toSet(),
        );
        await tester.tap(find.text('Schenken'));
      case TableStage.yourTurn:
        if (game.canPass && i % 5 == 0) {
          await tester.tap(find.text('Passen'));
        } else {
          game.toggle(game.playableCards.first);
          await tester.pump();
          expect(game.canPlay, isTrue);
          await tester.tap(find.text('Legen'));
        }
      default:
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
  fail('Die Runde endet nicht');
}

const _seats = [
  core.SeatInfo('Johny', core.SeatStatus.present),
  core.SeatInfo('Resi', core.SeatStatus.bot),
  core.SeatInfo('Franz', core.SeatStatus.bot),
  core.SeatInfo('Lisl', core.SeatStatus.bot),
];

/// Ein Tisch, an dem der Test alle Plätze spielt; der Mensch ist Platz 0.
class _FixedTable {
  _FixedTable(this.match, {this.quickSelect = true});

  final core.KroneMatch match;
  final bool quickSelect;
  final List<core.MoveMessage> sent = [];
  late final game = KroneController(
    first: _snapshot,
    send: (m) => sent.add(m as core.MoveMessage),
    pace: () => 0,
    quickSelect: () => quickSelect,
  );

  core.KroneSnapshot get _snapshot => core.KroneSnapshot.of(match, _seats, 0);

  void update() => game.receive(_snapshot.toJson());

  Future<void> show(WidgetTester tester) async {
    await tester.pumpWidget(
      SettingsScope(
        settings: await testSettings(),
        child: MaterialApp(
          theme: komTheme(Cloth.petrol),
          home: KroneTable(game: game, matchOverActions: const []),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    game.dispose();
  }
}

core.KroneMatch _afterRound(List<int> order) => core.KroneMatch.resume(
  rules: core.KroneRules(packs: const [2]),
  completedRounds: 1,
  lastDealer: 3,
  scores: const [0, 0, 0, 0],
  lastFinishOrder: order,
  random: Random(1),
)..startNextRound();

void main() {
  for (final size in const [
    Size(320, 568),
    Size(390, 844),
    Size(844, 390),
    Size(820, 1180),
  ]) {
    for (final (players, packs) in const [
      (4, [1, 3]),
      (6, [2, 7]),
      (8, [1, 4, 5, 6, 8, 9]),
    ]) {
      testWidgets('$size, $players Spieler: ganze Partie ohne Layoutfehler', (
        tester,
      ) async {
        _setSize(tester, size);
        final settings = await testSettings({
          'game': 'krone',
          'pace': 'fast',
          'kroneSetup': jsonEncode(
            KroneSetup(
              players: players,
              // Zu viert gewinnt der Mensch damit fast immer und verschenkt
              // Almosen, sonst gibt er meist Tribut.
              level: players == 4 ? BotLevel.easy : BotLevel.medium,
              rules: core.KroneRules(packs: packs, rounds: 3),
            ).toJson(),
          ),
        });
        await tester.pumpWidget(KomApp(settings: settings));
        await _tapText(tester, 'Neue Partie');
        await tester.pump();
        expect(find.byType(SeatView), findsNWidgets(players - 1));
        expect(find.text('Runde 1 von 3'), findsOneWidget);
        if (packs.contains(2)) {
          expect(find.byType(DieView), findsNothing);
          expect(find.textContaining('mit der Startkarte'), findsOneWidget);
        } else {
          expect(find.byType(DieView), findsNWidgets(players));
          expect(find.text('Wer beginnt?'), findsOneWidget);
        }
        for (var round = 1; round <= 3; round++) {
          await _playRound(tester);
          expect(tester.takeException(), isNull);
          final game = _game(tester);
          final saved = (await AppSettings.load()).savedKrone;
          if (round == 3) {
            expect(game.stage, TableStage.matchOver);
            expect(saved, isNull);
            break;
          }
          expect(saved!.completedRounds, round);
          expect(saved.scores, game.scores);
          expect(saved.lastFinishOrder, game.lastFinishOrder);
          await _tapText(tester, 'Nächste Runde');
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 3));
      });
    }
  }

  testWidgets('als König: Tribut sehen, eine ganze Höhe schenken', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 568));
    final table = _FixedTable(_afterRound([0, 1, 2, 3]));
    await table.show(tester);
    final game = table.game;
    expect(find.text('Du bist König'), findsOneWidget);
    expect(find.text('Tribut von Lisl (Verstoßener):'), findsOneWidget);
    expect(game.givesAlms, isTrue);
    expect(game.freshCards, game.tribute!.cards!.toSet());
    expect(game.handSizes[0], game.hand.length);
    final card = game.hand.first;
    game.toggle(card);
    game.toggle(card);
    expect(game.selected, isEmpty);
    game.toggle(card);
    game.giveSelected();
    expect(table.sent.single.action, core.KroneMoveMessage.almsName);
    expect(table.sent.single.cards, [card.rank.index]);

    table.match.giveAlms(0, card.rank);
    table.update();
    await table.settle(tester);
    expect(game.stage, TableStage.exchanging);
    expect(find.text('Resi sucht Almosen aus'), findsOneWidget);
    expect(find.text('Du bist König'), findsNothing);
    table.match.giveAlms(1, table.match.round.hand(1).first.rank);
    table.update();
    await table.settle(tester);
    expect(game.handSizes, [
      for (var p = 0; p < 4; p++) table.match.round.hand(p).length,
    ]);
    expect(game.active, table.match.toMove);
    await table.close(tester);
  });

  testWidgets('als Verstoßener: Tribut und Almosen sehen', (tester) async {
    _setSize(tester, const Size(320, 568));
    final table = _FixedTable(_afterRound([1, 2, 3, 0]));
    await table.show(tester);
    expect(find.text('Dein Tribut an Resi (König):'), findsOneWidget);
    expect(find.textContaining('sucht gerade aus'), findsOneWidget);
    final gift = table.match.round.hand(1).first.rank;
    table.match.giveAlms(1, gift);
    table.update();
    await table.settle(tester);
    expect(find.text('Als Almosen bekommst du:'), findsOneWidget);
    expect(table.game.alms!.cards!.map((c) => c.rank).toSet(), {gift});
    // Hinter verdeckten Geschenken der anderen steckt nichts Lesbares.
    table.match.giveAlms(2, table.match.round.hand(2).first.rank);
    table.update();
    await table.settle(tester);
    final others = core.KroneSnapshot.of(
      table.match,
      _seats,
      0,
    ).events.whereType<core.KroneGift>().where((e) => !e.involves(0));
    expect(others, hasLength(2));
    expect(others.map((e) => e.cards), everyElement(isNull));
    await table.close(tester);
  });

  testWidgets('Karten einzeln wählen, wenn die Schnellauswahl aus ist', (
    tester,
  ) async {
    // Platz 0 ist König und bekommt damit in jedem Fall einen Zug.
    final match = _afterRound([0, 1, 2, 3]);
    match
      ..giveAlms(0, match.round.hand(0).first.rank)
      ..giveAlms(1, match.round.hand(1).first.rank);
    final bot = core.KroneMediumBot();
    while (match.toMove != 0) {
      final p = match.toMove!;
      bot.chooseMove(core.KroneView.of(match, p)).applyTo(match, p);
    }
    final table = _FixedTable(match, quickSelect: false);
    await table.show(tester);
    final game = table.game;
    expect(game.stage, TableStage.yourTurn);
    final card = game.playableCards.first;
    game.toggle(card);
    expect(game.selected, {card});
    expect(game.canPlay, (game.toBeat?.size ?? 1) == 1);
    await table.close(tester);
  });

  testWidgets('Einstellungen, Regeln und Fortsetzen', (tester) async {
    _setSize(tester, const Size(320, 568));
    await tester.pumpWidget(KomApp(settings: await testSettings()));
    await _tapText(tester, 'Kronenkampf');
    expect(find.text('Schwer'), findsNothing);
    await _tapText(tester, '10');
    expect(find.text('Etwa 42 Karten für jeden'), findsOneWidget);
    await tester.ensureVisible(find.text('9'));
    await _tapText(tester, '9');
    expect(find.textContaining('wird das eng'), findsOneWidget);
    for (final pack in ['9', '10', '1']) {
      await _tapText(tester, pack);
    }
    AppSettings settings = await AppSettings.load();
    expect(settings.kroneSetup.rules.packs, [3]);
    // Ein Pack bleibt immer im Spiel. Es gibt auch die „3“ bei den Runden.
    await tester.tap(find.text('3').last);
    await tester.pump();
    settings = await AppSettings.load();
    expect(settings.kroneSetup.rules.packs, [3]);
    expect(settings.tableSetup.kind, GameKind.krone);

    await _tapText(tester, 'Spielregeln');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Almosen'), 200);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());

    settings.savedKrone = SavedKrone(
      setup: KroneSetup(),
      completedRounds: 2,
      lastDealer: 1,
      scores: const [2, 5, 4, 3],
      lastFinishOrder: const [3, 1, 0, 2],
    );
    await tester.pumpWidget(KomApp(settings: await AppSettings.load()));
    await _tapText(tester, 'Fortsetzen: Runde 3 von 4');
    await tester.pump(const Duration(milliseconds: 100));
    final game = _game(tester);
    expect(game.roundNumber, 3);
    expect(game.scores, [2, 5, 4, 3]);
    expect(game.titles![0], core.KroneTitle.jester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Warteraum und gemeinsame Partie', (tester) async {
    _setSize(tester, const Size(320, 568));
    final session = LanSession.host(
      name: 'Johny',
      token: 'gastgeber',
      tableGame: KroneSetup().tableGame(),
      size: 4,
      pace: () => 1,
      quickSelect: () => true,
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
    core.KroneSnapshot? seen;
    guestEnd.messages.listen((json) {
      if (core.HostMessage.parse(json) case core.SnapshotMessage(:final body)) {
        seen = core.KroneSnapshot.fromJson(body);
      }
    });
    guestEnd.send(const core.HelloMessage(name: 'Ben', token: 'b').toJson());
    await tester.pump();
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Kronenkampf: 4 Runden mit den Packs 1 und 3'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Partie starten'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    expect(_game(tester).nameOf(1), 'Ben');
    // Beide sehen denselben Wurf, jeder von seinem Platz aus.
    final mine = _game(tester).roll!.rolls;
    final theirs = seen!.events.whereType<core.KroneRolled>().first.rolls;
    expect(theirs, {for (final e in mine.entries) (e.key - 1) % 4: e.value});
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('die Würfel liegen still, wenn feststeht, wer beginnt', (
    tester,
  ) async {
    _setSize(tester, const Size(390, 844));
    final settings = await testSettings({'game': 'krone'});
    await tester.pumpWidget(KomApp(settings: settings));
    await _tapText(tester, 'Neue Partie');
    for (var i = 0; i < 40 && !_game(tester).rollSettled; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(_game(tester).rollSettled, isTrue);
    expect(find.text('Passen'), findsNothing);
    final dice = tester.stateList(find.byType(DieView)).toList();
    await tester.pump(const Duration(milliseconds: 50));
    // Dieselben Würfel wie vorher, keiner rollt von vorne los.
    expect(tester.stateList(find.byType(DieView)), dice);
    for (final paint in tester.widgetList<CustomPaint>(
      find.descendant(
        of: find.byType(DieView),
        matching: find.byType(CustomPaint),
      ),
    )) {
      expect(dieIsAtRest(paint.painter!), isTrue);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('jeder Würfel lässt sich mit jeder Zahl zeichnen', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Wrap(
          children: [
            for (final die in core.Die.values)
              for (var n = 1; n <= die.sides; n++)
                DieView(die: die, value: n, size: 40),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Würfel mit 20 Seiten: 17'), findsOneWidget);
    for (final die in core.Die.values) {
      for (var n = 1; n <= die.sides; n++) {
        expect(dieFront(die, n), n, reason: '$die');
      }
    }
    expect(tester.takeException(), isNull);
  });
}
