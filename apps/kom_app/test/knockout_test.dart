import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/card_table_controller.dart';
import 'package:kom_app/knockout_controller.dart';
import 'package:kom_app/lan/lan_session.dart';
import 'package:kom_app/lan/table_player.dart';
import 'package:kom_app/main.dart';
import 'package:kom_app/screens/lan_table_screen.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/widgets/knockout_table.dart';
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

KnockoutController _game(WidgetTester tester) =>
    tester.widget<KnockoutTable>(find.byType(KnockoutTable)).game;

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
    if (game.canNameTrump) {
      await tester.tap(find.byTooltip('Herz ist Trumpf'));
    } else if (game.canHold && game.roundNumber.isOdd) {
      await tester.tap(find.text('Aufheben'));
    } else if (game.stage == TableStage.yourTurn) {
      game.toggle(game.playableCards.last);
      await tester.pump();
      await tester.tap(find.text('Legen'));
    }
    await tester.pump(const Duration(milliseconds: 100));
    check?.call();
  }
  fail('Die Runde endet nicht');
}

/// Ein Tisch mit vorgegebenem Stand; der Mensch ist Platz 0 von 3.
class _FixedTable {
  _FixedTable(this.match);

  final core.KnockoutMatch match;
  late final game = KnockoutController(
    first: _snapshot,
    send: (m) {
      if (m is! core.MoveMessage) return;
      switch (m.action) {
        case core.KnockoutMoveMessage.holdName:
          match.hold(0);
        case core.KnockoutMoveMessage.trumpName:
          match.nameTrump(0, core.Suit.values[m.cards.single]);
        default:
          match.play(0, core.whistDeck[m.cards.single]);
      }
      update();
    },
    pace: () => 0,
  );

  core.KnockoutSnapshot get _snapshot => core.KnockoutSnapshot.of(match, const [
    core.SeatInfo('Johny', core.SeatStatus.present),
    core.SeatInfo('Resi', core.SeatStatus.bot),
    core.SeatInfo('Franz', core.SeatStatus.bot),
  ], 0);

  void update() => game.receive(_snapshot.toJson());

  Future<void> show(WidgetTester tester) async {
    await tester.pumpWidget(
      SettingsScope(
        settings: await testSettings(),
        child: MaterialApp(
          theme: komTheme(Cloth.petrol),
          home: KnockoutTable(game: game, matchOverActions: const []),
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
}

core.KnockoutMatch _resume(
  List<core.KnockoutStanding> standing,
  List<int> lastTricks,
) => core.KnockoutMatch.resume(
  completedRounds: 4,
  lastDealer: 2,
  standing: standing,
  lastTricks: lastTricks,
  graceUsed: true,
)..deal(core.whistDeck);

const _full = core.KnockoutStanding.full;
const _grace = core.KnockoutStanding.grace;
const _out = core.KnockoutStanding.out;

void main() {
  for (final size in const [
    Size(320, 568),
    Size(390, 844),
    Size(844, 390),
    Size(820, 1180),
    Size(1376, 1032),
  ]) {
    for (final players in [2, 3, 5, 6, 7]) {
      testWidgets('$size, $players Spieler: ganze Partie ohne Layoutfehler', (
        tester,
      ) async {
        _setSize(tester, size);
        final settings = await testSettings({
          'game': 'whist',
          'pace': 'fast',
          'whistSetup': jsonEncode(
            WhistSetup(
              variant: WhistVariant.knockout,
              knockoutPlayers: players,
            ).toJson(),
          ),
        });
        await tester.pumpWidget(KomApp(settings: settings));
        await _tapText(tester, 'Neue Partie');
        await tester.pump();
        expect(find.byType(SeatView), findsNWidgets(players - 1));
        expect(find.text('Runde 1: 7 Karten'), findsOneWidget);

        var checkedTricks = 0;
        var before = <Rect>[];
        void check() {
          final game = _game(tester);
          if (game.pile.length < 2 || game.active != null) return;
          if (game.sweepTo != null) return;
          final fixed = [
            for (final e in find.byType(SeatView).evaluate())
              tester.getRect(find.byWidget(e.widget)).deflate(8),
            for (final e in find.byType(TableCorner).evaluate())
              tester.getRect(find.byWidget(e.widget)),
          ];
          final cards = [
            // In der Reihenfolge, in der sie gemalt werden.
            for (final e in find.byType(PlayingCard).evaluate())
              if (game.pile.any(
                (p) =>
                    p.cards.single == (e.widget as PlayingCard).card &&
                    !game.hand.contains(p.cards.single),
              ))
                tester.getRect(find.byWidget(e.widget)),
          ];
          expect(cards, hasLength(game.pile.length));
          // Im Flug darf die letzte Karte die anderen kurz verdecken.
          final still = listEquals(cards, before);
          before = cards;
          if (!still) return;
          checkedTricks++;
          for (final (i, card) in cards.indexed) {
            for (final other in fixed) {
              final shared = card.intersect(other);
              expect(
                shared.width <= 6 || shared.height <= 6,
                isTrue,
                reason: 'Karte $card verdeckt $other',
              );
            }
            // Wert und Farbe oben links müssen immer zu sehen sein.
            final index = Rect.fromLTWH(
              card.left,
              card.top,
              card.width * 0.36,
              card.height * 0.4,
            ).deflate(2);
            for (final later in cards.skip(i + 1)) {
              final shared = index.intersect(later);
              expect(
                shared.width <= 2 || shared.height <= 2,
                isTrue,
                reason: '$later verdeckt den Wert von $card',
              );
            }
          }
        }

        var rounds = 0;
        while (true) {
          await _playRound(tester, check: check);
          rounds++;
          expect(tester.takeException(), isNull);
          final saved =
              (await AppSettings.load()).savedOf(GameKind.whist) as SavedWhist?;
          if (_game(tester).stage == TableStage.matchOver) {
            expect(saved, isNull);
            expect(find.textContaining('die Partie'), findsOneWidget);
            break;
          }
          expect(saved!.completedRounds, rounds);
          expect(saved.knockout!.standing, _game(tester).standing);
          await tester.tap(find.text('Nächste Runde'));
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(checkedTricks, greaterThan(5));
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      });
    }
  }

  testWidgets('Trumpf bestimmen und Gnadenkarte aufheben oder legen', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 568));
    final chooses = _FixedTable(_resume([_full, _full, _out], [3, 1, 0]));
    await chooses.show(tester);
    expect(find.text('Wähle den Trumpf'), findsOneWidget);
    expect(find.text('ausgeschieden'), findsOneWidget);
    await tester.tap(find.byTooltip('Karo ist Trumpf'));
    await chooses.settle(tester);
    expect(chooses.match.board.trump, core.Suit.diamonds);
    expect(find.text('Resi ist dran'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    chooses.game.dispose();

    final graced = _FixedTable(_resume([_grace, _full, _full], [0, 2, 1]));
    graced.match
      ..nameTrump(1, core.Suit.spades)
      ..play(1, graced.match.hand(1).first)
      ..play(2, graced.match.hand(2).first);
    await graced.show(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Deine Gnadenkarte'), findsOneWidget);
    await tester.tap(find.text('Aufheben'));
    await graced.settle(tester);
    expect(graced.game.hand, hasLength(1));
    expect(graced.match.board.tricks[0], 0);
    await tester.pumpWidget(const SizedBox());
    graced.game.dispose();
  });

  testWidgets('Fortsetzen, eigene Regeln, Spielerzahl bleibt gespeichert', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 568));
    final settings = await testSettings({'game': 'whist'});
    settings.keepSaved(
      GameKind.whist,
      const SavedWhist(
        setup: WhistSetup(variant: WhistVariant.knockout, knockoutPlayers: 3),
        completedRounds: 2,
        lastDealer: 1,
        knockout: KnockoutProgress(
          standing: [_full, _out, _full],
          lastTricks: [4, 0, 2],
          graceUsed: true,
        ),
      ),
    );
    final reloaded = await AppSettings.load();
    await tester.pumpWidget(KomApp(settings: reloaded));
    await _tapText(tester, 'Knock-out');
    await _tapText(tester, '6');
    expect(find.text('Knock-out-Whist mit 6 Spielern'), findsOneWidget);
    expect((await AppSettings.load()).tableSetup.size, 6);
    await _tapText(tester, 'Spielregeln');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Gnadenkarte'), 200);
    await goBack(tester);
    await tester.pumpAndSettle();
    await _tapText(tester, 'Fortsetzen: Runde 3, noch 2 Spieler');
    await tester.pump(const Duration(milliseconds: 100));
    final game = _game(tester);
    expect(game.playerCount, 3);
    expect(game.start.handSize, 5);
    expect(game.start.chooser, 0);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  test('unlesbarer Spielstand wird ignoriert', () async {
    final broken = const SavedWhist(
      setup: WhistSetup(variant: WhistVariant.knockout),
      completedRounds: 2,
      lastDealer: 1,
      knockout: KnockoutProgress(
        standing: [_full, _out, _full],
        lastTricks: [4, 0, 2],
        graceUsed: true,
      ),
    ).toJson();
    // Drei Spieler im Stand, vier in den Einstellungen.
    var settings = await testSettings({'savedWhist': jsonEncode(broken)});
    expect(settings.savedOf(GameKind.whist), isNull);
    broken.remove('knockout');
    settings = await testSettings({'savedWhist': jsonEncode(broken)});
    expect(settings.savedOf(GameKind.whist), isNull);
  });

  testWidgets('Warteraum: Plätze wählen und gemeinsam spielen', (tester) async {
    _setSize(tester, const Size(320, 568));
    final session = LanSession.host(
      TablePlayer(name: 'Johny', token: 'gastgeber'),
      tableGame: const WhistSetup(variant: WhistVariant.knockout).tableGame(),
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
      find.textContaining('Knock-out-Whist: Wer'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('6'));
    await tester.pump();
    await tester.pump();
    expect(session.lobby!.size, 6);
    await tester.tap(find.text('Partie starten'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    expect(_game(tester).playerCount, 6);
    expect(_game(tester).nameOf(1), 'Ben');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
