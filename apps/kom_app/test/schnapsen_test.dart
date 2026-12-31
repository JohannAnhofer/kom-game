import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/card_table_controller.dart';
import 'package:kom_app/lan/lan_session.dart';
import 'package:kom_app/lan/table_player.dart';
import 'package:kom_app/main.dart';
import 'package:kom_app/schnapsen_controller.dart';
import 'package:kom_app/screens/lan_table_screen.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/widgets/playing_card.dart';
import 'package:kom_app/widgets/schnapsen_parts.dart';
import 'package:kom_app/widgets/schnapsen_table.dart';
import 'package:kom_app/widgets/seat_view.dart';
import 'package:kom_app/widgets/table_corner.dart';
import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schnapsen_core/schnapsen_core.dart' as core;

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

SchnapsenController _game(WidgetTester tester) =>
    tester.widget<SchnapsenTable>(find.byType(SchnapsenTable)).game;

bool _isOver(SchnapsenController game) =>
    game.stage == TableStage.roundOver || game.stage == TableStage.matchOver;

/// Spielt über die Oberfläche, bis die Runde vorbei ist. [check] läuft nach
/// jedem Schritt.
Future<void> _playRound(WidgetTester tester, {void Function()? check}) async {
  for (var i = 0; i < 1000; i++) {
    final game = _game(tester);
    if (_isOver(game)) {
      await tester.pump(const Duration(milliseconds: 500));
      return;
    }
    if (game.canSwap) {
      await tester.tap(find.text('Tauschen'));
    } else if (game.stage == TableStage.yourTurn) {
      game.toggle(game.playableCards.first);
      await tester.pump();
      final meld = game.selectedMeld;
      await tester.tap(find.text(meld > 0 ? '$meld ansagen' : 'Legen'));
      await tester.pump();
      if (game.confirmingClaim) await tester.tap(find.text('Nur $meld'));
    }
    await tester.pump(const Duration(milliseconds: 100));
    check?.call();
  }
  fail('Die Runde endet nicht');
}

core.Card _c(core.Suit suit, core.Rank rank) => core.schnapsenCard(suit, rank);

const _h = core.Suit.hearts;
const _s = core.Suit.spades;
const _k = core.Suit.clubs;
const _d = core.Suit.diamonds;

/// Ein Tisch mit festen Karten. Der Mensch hat Vorhand, Herz ist Trumpf.
class _FixedTable {
  _FixedTable(List<core.Card> own, List<core.Card> other, core.Card turnUp) {
    final used = {...own, ...other, turnUp};
    match.deal([
      ...own.take(3),
      ...other.take(3),
      turnUp,
      ...own.skip(3),
      ...other.skip(3),
      ...core.schnapsenDeck.where((c) => !used.contains(c)),
    ]);
  }

  final match = core.SchnapsenMatch(firstDealer: 1);
  late final game = SchnapsenController(
    first: _snapshot,
    send: (m) {
      if (m is! core.MoveMessage) return;
      final move = core.SchnapsenMove(
        core.SchnapsenAction.values.byName(m.action),
        m.cards.isEmpty ? null : core.schnapsenDeck[m.cards.single],
      );
      act(0, move);
    },
    pace: () => 0,
  );

  core.SchnapsenSnapshot get _snapshot =>
      core.SchnapsenSnapshot.of(match, const [
        core.SeatInfo('Johny', core.SeatStatus.present),
        core.SeatInfo('Resi', core.SeatStatus.bot),
      ], 0);

  void act(int seat, core.SchnapsenMove move) {
    move.applyTo(match, seat);
    game.receive(_snapshot.toJson());
  }

  Future<void> show(WidgetTester tester) async {
    await tester.pumpWidget(
      SettingsScope(
        settings: await testSettings(),
        child: MaterialApp(
          theme: komTheme(Cloth.petrol),
          home: SchnapsenTable(
            game: game,
            matchOverActions: const [Text('Noch einmal')],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  for (final size in const [
    Size(320, 568),
    Size(390, 844),
    Size(844, 390),
    Size(820, 1180),
  ]) {
    testWidgets('$size: eine Runde Schnapsen ohne Layoutfehler', (
      tester,
    ) async {
      _setSize(tester, size);
      final settings = await testSettings({
        'game': 'schnapsen',
        'pace': 'fast',
      });
      await tester.pumpWidget(KomApp(settings: settings));
      await _tapText(tester, 'Neue Partie');
      await tester.pump();
      expect(find.byType(TableCorner), findsNWidgets(2));
      expect(find.byType(SeatView), findsOneWidget);

      var checkedTricks = 0;
      await _playRound(
        tester,
        check: () {
          final game = _game(tester);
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
                // Bei einer Ansage liegt die hergezeigte Karte darunter.
                find
                    .descendant(
                      of: find.byKey(ValueKey(play.id)),
                      matching: find.byType(PlayingCard),
                    )
                    .last,
              ),
          ];
          for (final (i, a) in things.indexed) {
            for (final b in things.skip(i + 1)) {
              final shared = a.intersect(b);
              // Die beiden Karten des Stichs dürfen sich leicht decken.
              expect(
                shared.width <= 6 || shared.height <= 8,
                isTrue,
                reason: '$a verdeckt $b',
              );
            }
          }
        },
      );
      expect(tester.takeException(), isNull);
      expect(checkedTricks, greaterThan(0));
      expect(find.textContaining('Runde geht an'), findsOneWidget);
      final saved = (await AppSettings.load()).savedOf(
        GameKind.schnapsen,
      ) as SavedSchnapsen;
      expect(saved.completedRounds, 1);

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

  testWidgets('eine ganze Partie endet mit einem Bummerl', (tester) async {
    _setSize(tester, const Size(320, 568));
    final settings = await testSettings({'game': 'schnapsen', 'pace': 'fast'});
    await tester.pumpWidget(KomApp(settings: settings));
    await _tapText(tester, 'Neue Partie');
    for (var round = 0; round < 14; round++) {
      await _playRound(tester);
      if (_game(tester).stage == TableStage.matchOver) break;
      await _tapText(tester, 'Nächste Runde');
    }
    // Auch ein Spruch kann vom Gewinnen handeln.
    expect(find.textContaining(' die Partie'), findsOneWidget);
    expect(find.textContaining('Bummerl für'), findsOneWidget);
    expect((await AppSettings.load()).savedOf(GameKind.schnapsen), isNull);
    await _tapText(tester, 'Neue Partie');
    expect(_game(tester).roundNumber, 1);
    expect(_game(tester).scores, [0, 0]);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('tauschen, zudrehen mit Nachfrage, 40 ansagen', (tester) async {
    _setSize(tester, const Size(320, 568));
    final table = _FixedTable(
      [
        _c(_h, core.Rank.jack),
        _c(_h, core.Rank.queen),
        _c(_h, core.Rank.king),
        _c(_s, core.Rank.ace),
        _c(_k, core.Rank.ace),
      ],
      [
        _c(_s, core.Rank.jack),
        _c(_s, core.Rank.queen),
        _c(_k, core.Rank.jack),
        _c(_d, core.Rank.queen),
        _c(_d, core.Rank.king),
      ],
      _c(_h, core.Rank.ace),
    );
    final game = table.game;
    await table.show(tester);
    expect(find.text('Du spielst an oder tauschst den Buben'), findsOneWidget);
    expect(find.text('Zudrehen'), findsNothing);
    await tester.tap(find.text('Tauschen'));
    await _settle(tester);
    expect(game.hand, contains(_c(_h, core.Rank.ace)));
    expect(game.board.trumpCard, _c(_h, core.Rank.jack));
    Finder inTalon(Type type) => find.descendant(
      of: find.byType(TableCorner).first,
      matching: find.byType(type),
    );
    expect(inTalon(PlayingCard), findsOneWidget);
    expect(inTalon(CardBack), findsOneWidget);

    await tester.tap(find.text('Zudrehen'));
    await tester.pump();
    expect(game.board.closedBy, isNull);
    await tester.tap(find.text('Nein'));
    await tester.pump();
    expect(game.confirmingClose, isFalse);
    await tester.tap(find.text('Zudrehen'));
    await tester.pump();
    await tester.tap(find.text('Zudrehen'));
    await _settle(tester);
    expect(game.board.closedBy, 0);
    expect(find.text('Zugedreht'), findsOneWidget);
    // Die Trumpfkarte liegt jetzt verdeckt auf dem Talon.
    expect(inTalon(PlayingCard), findsNothing);
    expect(inTalon(CardBack), findsNWidgets(2));
    expect(inTalon(SuitIcon), findsOneWidget);

    // Ohne Stich gibt es nichts zu melden.
    expect(find.text('66'), findsNothing);
    game.toggle(_c(_h, core.Rank.queen));
    await tester.pump();
    await tester.tap(find.text('40 ansagen'));
    await _settle(tester);
    expect(find.text('0 : 0'), findsOneWidget);
    table.act(1, core.SchnapsenMove.play(_c(_s, core.Rank.jack)));
    await _settle(tester);
    // Zu sehen sind nur die Stiche, nicht die Augen.
    expect(find.text('1 : 0'), findsOneWidget);
    expect(find.textContaining('45'), findsNothing);
    await tester.tap(find.text('1 : 0'));
    await tester.pumpAndSettle();
    expect(find.text('Deine Stiche'), findsOneWidget);
    expect(find.text('Erster Stich von Resi'), findsOneWidget);
    expect(find.text('kein Stich'), findsOneWidget);
    await tester.tapAt(const Offset(160, 40));
    await tester.pumpAndSettle();
    expect(game.hand, hasLength(4));

    game.toggle(_c(_s, core.Rank.ace));
    game.toggle(_c(_s, core.Rank.ace));
    await _settle(tester);
    table.act(1, core.SchnapsenMove.play(_c(_s, core.Rank.queen)));
    await _settle(tester);
    game
      ..toggle(_c(_k, core.Rank.ace))
      ..toggle(_c(_k, core.Rank.ace));
    await _settle(tester);
    table.act(1, core.SchnapsenMove.play(_c(_k, core.Rank.jack)));
    await _settle(tester);
    // Die Runde läuft weiter, bis sich jemand meldet.
    expect(game.stage, TableStage.yourTurn);
    await tester.tap(find.text('66'));
    await tester.pump();
    expect(find.text('Hast du 66 Augen?'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('66 melden'));
    await _settle(tester);
    expect(
      find.text(
        'Du hast 72 Augen. Beim Zudrehen hatte Resi noch keinen Stich.',
      ),
      findsOneWidget,
    );
    expect(find.text('+3'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    game.dispose();
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('wer sich beim Melden verzählt, verliert die Runde', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 568));
    final table = _FixedTable(
      [
        _c(_h, core.Rank.ace),
        _c(_h, core.Rank.queen),
        _c(_h, core.Rank.king),
        _c(_s, core.Rank.ace),
        _c(_h, core.Rank.jack),
      ],
      [
        _c(_s, core.Rank.jack),
        _c(_s, core.Rank.queen),
        _c(_k, core.Rank.jack),
        _c(_d, core.Rank.queen),
        _c(_d, core.Rank.king),
      ],
      _c(_h, core.Rank.ten),
    );
    final game = table.game;
    await table.show(tester);
    game
      ..toggle(_c(_s, core.Rank.ace))
      ..toggle(_c(_s, core.Rank.ace));
    await _settle(tester);
    table.act(1, core.SchnapsenMove.play(_c(_s, core.Rank.jack)));
    await _settle(tester);
    // Bube tauschen, dazu 66 und Tauschen nebeneinander auf 320 Pixeln.
    expect(find.text('Tauschen'), findsOneWidget);
    expect(find.text('66'), findsOneWidget);
    expect(tester.takeException(), isNull);
    game.toggle(_c(_h, core.Rank.queen));
    await tester.pump();
    await tester.tap(find.text('66'));
    await tester.pump();
    expect(find.text('40 ansagen und 66 melden?'), findsOneWidget);
    await tester.tap(find.text('66 melden'));
    await _settle(tester);
    expect(find.text('Du hast 66 gemeldet, aber nur 53 Augen'), findsOneWidget);
    expect(find.text('+3'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    game.dispose();
    await tester.pump(const Duration(seconds: 5));
  });

  for (final claims in [true, false]) {
    testWidgets('beim Ansagen gleich 66 melden: ${claims ? 'ja' : 'nein'}', (
      tester,
    ) async {
      _setSize(tester, const Size(320, 568));
      final table = _FixedTable(
        [
          _c(_h, core.Rank.ace),
          _c(_h, core.Rank.queen),
          _c(_h, core.Rank.king),
          _c(_s, core.Rank.ace),
          _c(_k, core.Rank.jack),
        ],
        [
          _c(_s, core.Rank.ten),
          _c(_h, core.Rank.ten),
          _c(_s, core.Rank.king),
          _c(_d, core.Rank.queen),
          _c(_d, core.Rank.king),
        ],
        _c(_h, core.Rank.jack),
      );
      final game = table.game;
      await table.show(tester);
      for (final (own, other) in [
        (_c(_s, core.Rank.ace), _c(_s, core.Rank.ten)),
        (_c(_h, core.Rank.ace), _c(_s, core.Rank.king)),
      ]) {
        game
          ..toggle(own)
          ..toggle(own);
        await _settle(tester);
        table.act(1, core.SchnapsenMove.play(other));
        await _settle(tester);
      }
      // 36 Augen aus zwei Stichen, mit dem Vierziger 76. Auch der zweite Tipp
      // auf die Karte sagt an.
      final queen = _c(_h, core.Rank.queen);
      game
        ..toggle(queen)
        ..toggle(queen);
      await tester.pump();
      expect(find.text('40 ansagen und 66 melden?'), findsOneWidget);
      expect(find.text('Nur 40'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(game.hand, contains(queen));

      await tester.tap(find.text(claims ? '66 melden' : 'Nur 40'));
      await _settle(tester);
      if (claims) {
        // Der Gegner hätte mit dem Zehner stechen können.
        expect(table.match.toMove, isNull);
        expect(game.stage, TableStage.roundOver);
        expect(find.text('Du hast 66 gemeldet und 76 Augen'), findsOneWidget);
      } else {
        expect(table.match.toMove, 1);
        expect(game.pile.single.meld?.eyes, 40);
      }
      await tester.pumpWidget(const SizedBox());
      game.dispose();
      await tester.pump(const Duration(seconds: 5));
    });
  }

  for (final size in const [Size(320, 568), Size(844, 390)]) {
    testWidgets('$size: alle eigenen Stiche, vom Gegner nur der erste', (
      tester,
    ) async {
      _setSize(tester, size);
      final tricks = [
        for (var i = 0; i < 20; i += 2) core.schnapsenDeck.sublist(i, i + 2),
      ];
      await tester.pumpWidget(
        MaterialApp(
          theme: komTheme(Cloth.petrol),
          home: Center(
            child: TricksCorner(
              own: tricks.sublist(0, 7),
              other: tricks.sublist(7),
              ownTitle: 'Deine Stiche',
              otherTitle: 'Erster Stich von Resi',
            ),
          ),
        ),
      );
      await tester.tap(find.text('7 : 3'));
      await tester.pumpAndSettle();
      final shown = [
        for (final e in tester.widgetList<PlayingCard>(
          find.byType(PlayingCard),
        ))
          e.card,
      ];
      expect(shown, core.schnapsenDeck.sublist(0, 16));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('gezogene Karten kommen erst nach dem Stich auf die Hand', (
    tester,
  ) async {
    _setSize(tester, const Size(390, 844));
    final table = _FixedTable(
      [
        for (final r in [core.Rank.jack, core.Rank.ten, core.Rank.ace])
          _c(_s, r),
        _c(_k, core.Rank.jack),
        _c(_d, core.Rank.jack),
      ],
      [
        for (final r in [core.Rank.queen, core.Rank.king]) _c(_s, r),
        for (final r in [core.Rank.queen, core.Rank.king]) _c(_k, r),
        _c(_d, core.Rank.queen),
      ],
      _c(_h, core.Rank.ace),
    );
    final game = table.game;
    await table.show(tester);
    game
      ..toggle(_c(_s, core.Rank.ace))
      ..toggle(_c(_s, core.Rank.ace));
    await _settle(tester);
    expect(game.hand, hasLength(4));
    final sizes = <int>{};
    game.addListener(() {
      if (game.pile.isNotEmpty) sizes.add(game.hand.length);
    });
    table.act(1, core.SchnapsenMove.play(_c(_d, core.Rank.queen)));
    await _settle(tester);
    expect(sizes, {4});
    expect(game.hand, hasLength(5));
    expect(game.hand.toSet(), table.match.hand(0).toSet());
    expect(game.freshCards, hasLength(1));
    expect(find.text('Talon: 8'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    game.dispose();
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Spielwahl zeigt Einstellungen und Regeln', (tester) async {
    _setSize(tester, const Size(320, 568));
    await tester.pumpWidget(KomApp(settings: await testSettings()));
    await _tapText(tester, 'Schnapsen');
    expect(find.text('Punkte zum Sieg'), findsNothing);
    await _tapText(tester, 'Schwer');
    await _tapText(tester, 'Spielregeln');
    await tester.pumpAndSettle();
    expect(find.text('Austeilen'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final reloaded = await AppSettings.load();
    expect(reloaded.game, GameKind.schnapsen);
    expect(reloaded.schnapsenSetup.level, BotLevel.hard);
  });

  testWidgets('gemeinsam im WLAN zu zweit', (tester) async {
    _setSize(tester, const Size(320, 568));
    final session = LanSession.host(
      TablePlayer(name: 'Johny', token: 'gastgeber'),
      tableGame: const SchnapsenSetup().tableGame(),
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
    guestEnd.send(const core.HelloMessage(name: 'Ben', token: 'ben').toJson());
    await tester.pump();
    await tester.pump();
    expect(find.text('Dein Partner'), findsNothing);
    await tester.scrollUntilVisible(
      find.textContaining('Schnapsen zu zweit'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Partie starten'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    expect(_game(tester).nameOf(SchnapsenController.opponent), 'Ben');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  test('unlesbarer Schnapsen-Spielstand wird ignoriert', () async {
    const good = SavedSchnapsen(
      setup: SchnapsenSetup(),
      completedRounds: 2,
      lastDealer: 1,
      scores: [3, 1],
    );
    final broken = good.toJson()..['scores'] = [7, 0];
    var settings = await testSettings({'savedSchnapsen': jsonEncode(broken)});
    expect(settings.savedOf(GameKind.schnapsen), isNull);
    settings = await testSettings({
      'savedSchnapsen': jsonEncode(good.toJson()),
    });
    expect((settings.savedOf(GameKind.schnapsen)! as SavedSchnapsen).scores, [
      3,
      1,
    ]);
  });
}
