import 'dart:math';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/card_table_controller.dart';
import 'package:kom_app/contract_controller.dart';
import 'package:kom_app/lan/lan_session.dart';
import 'package:kom_app/lan/table_player.dart';
import 'package:kom_app/main.dart';
import 'package:kom_app/screens/lan_table_screen.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/widgets/contract_table.dart';
import 'package:kom_app/widgets/playing_card.dart';
import 'package:kom_app/widgets/seat_view.dart';
import 'package:kom_app/widgets/table_corner.dart';
import 'package:kom_app/widgets/table_view.dart';
import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schnapsen_core/schnapsen_core.dart' as core;

import 'helpers.dart';

String _setup(int players) => '{"level":"medium","players":$players}';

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

ContractController _game(WidgetTester tester) =>
    tester.widget<ContractTable>(find.byType(ContractTable)).game;

/// Spielt über die Oberfläche, bis die Runde vorbei ist. [check] läuft nach
/// jedem Schritt.
Future<void> _playRound(WidgetTester tester, {void Function()? check}) async {
  for (var i = 0; i < 1500; i++) {
    final game = _game(tester);
    if (game.stage == TableStage.roundOver ||
        game.stage == TableStage.matchOver) {
      await tester.pump(const Duration(milliseconds: 500));
      return;
    }
    switch (game.task) {
      case core.ContractStep.nameTrump:
        game.toggle(game.hand.first);
        await tester.pump();
        await tester.tap(find.textContaining(' rufen'));
      case core.ContractStep.bid:
        await tester.tap(find.text('Weiter'));
      case core.ContractStep.discard:
        final cards = game.playableCards.take(2).toList();
        cards.forEach(game.toggle);
        await tester.pump();
        await tester.tap(find.text('Ablegen'));
      case core.ContractStep.kontra:
        // Einmal spritzen, einmal nicht.
        final said = game.roundNumber.isOdd;
        final yes = game.board.factor == 1 ? 'Kontra' : 'Re';
        await tester.tap(find.text(said ? yes : 'Weiter'));
      case core.ContractStep.play:
        game.toggle(game.playableCards.first);
        await tester.pump();
        final meld = game.selectedMeld;
        await tester.tap(find.text(meld > 0 ? '$meld ansagen' : 'Legen'));
        await tester.pump();
        if (game.confirmingClaim) await tester.tap(find.text('Nur $meld'));
      case core.ContractStep.done || null:
        // Beim Ansagen rechnen die Computergegner in echter Zeit.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 4)),
        );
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

/// Ein Tisch mit festen Karten. Der Mensch auf Platz 0 ist Rufer.
class _FixedTable {
  _FixedTable(List<core.Card> own, List<core.Card> talon)
    : match = core.ContractMatch(core.ContractSeats.three, firstDealer: 2) {
    final rest = [
      for (final c in core.schnapsenDeck)
        if (!own.contains(c) && !talon.contains(c)) c,
    ];
    match.deal([
      ...own.take(3),
      ...rest.take(6),
      ...talon,
      ...own.skip(3),
      ...rest.skip(6),
    ]);
  }

  /// Zu [players] mit einem Bettler von Platz [declarer], der bis zum letzten
  /// Stich gut geht: Er legt immer niedrig, die anderen hoch.
  factory _FixedTable.beggar(int players, int declarer) {
    for (var seed = 0; seed < 5000; seed++) {
      final table = _FixedTable._beggar(players, declarer, seed);
      final probe = _FixedTable._beggar(players, declarer, seed);
      while (probe.match.toMove != null) {
        probe.match.play(probe.match.toMove!, probe.beggarCard);
      }
      if (probe.match.board.result!.declarerWon) return table;
    }
    throw StateError('kein Bettler gefunden');
  }

  _FixedTable._beggar(int players, int declarer, int seed)
    : match = core.ContractMatch(
        core.ContractSeats.of(players),
        firstDealer: players - 1,
        random: Random(seed),
      ) {
    match
      ..startNextRound()
      ..nameTrump(0);
    while (match.board.step != core.ContractStep.play) {
      final seat = match.toMove!;
      switch (match.board.step) {
        case core.ContractStep.bid:
          final open = match.board.call == core.Contract.normal.plain;
          match.bid(
            seat,
            seat == declarer && open ? core.Contract.bettler.plain : null,
          );
        case core.ContractStep.discard:
          final cards = [...match.hand(seat)]..sort(_byStrength);
          match.discard(seat, cards.reversed.take(2).toList());
        default:
          match.kontra(seat, said: false);
      }
    }
  }

  static int _byStrength(core.Card a, core.Card b) => core.Contract.bettler
      .strength(a.rank)
      .compareTo(core.Contract.bettler.strength(b.rank));

  core.Card get beggarCard {
    final cards = [...match.legalCards()]..sort(_byStrength);
    return match.toMove == match.board.declarer ? cards.first : cards.last;
  }

  final core.ContractMatch match;
  late final game = ContractController(
    first: _snapshot,
    send: (m) {
      if (m is core.MoveMessage) {
        act(0, core.ContractMoveMessage.parse(m));
      }
    },
    pace: () => 0,
  );

  core.ContractSnapshot get _snapshot => core.ContractSnapshot.of(match, [
    const core.SeatInfo('Johny', core.SeatStatus.present),
    for (final name in ['Resi', 'Sepp', 'Vroni'].take(match.seats.players - 1))
      core.SeatInfo(name, core.SeatStatus.bot),
  ], 0);

  void act(int seat, core.ContractMove move) {
    move.applyTo(match, seat);
    game.receive(_snapshot.toJson());
  }

  Future<void> show(WidgetTester tester) async {
    await tester.pumpWidget(
      SettingsScope(
        settings: await testSettings(),
        child: MaterialApp(
          theme: komTheme(Cloth.petrol),
          home: ContractTable(
            game: game,
            matchOverActions: const [Text('Noch einmal')],
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    game.dispose();
    await tester.pump(const Duration(seconds: 5));
  }
}

void main() {
  testWidgets('verlorener Schnapser: der Vierziger zählt nicht mehr', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final table = _FixedTable(
      [
        _c(_h, core.Rank.ace),
        _c(_h, core.Rank.king),
        _c(_h, core.Rank.queen),
        _c(_h, core.Rank.ten),
        _c(_s, core.Rank.ace),
        _c(_k, core.Rank.ace),
      ],
      [_c(_d, core.Rank.king), _c(_d, core.Rank.queen)],
    );
    table.match
      ..nameTrump(0, _c(_h, core.Rank.ace))
      ..bid(0, core.Contract.schnapser.plain)
      ..bid(1)
      ..bid(2)
      ..discard(0, [_c(_d, core.Rank.king), _c(_d, core.Rank.queen)])
      ..kontra(1, said: false)
      ..kontra(2, said: false);
    for (final rank in [core.Rank.queen, core.Rank.king, core.Rank.ace]) {
      table.match.play(0, _c(_h, rank));
      while (table.match.toMove != 0) {
        final cards = [...table.match.legalCards()]
          ..sort(_FixedTable._byStrength);
        table.match.play(table.match.toMove!, cards.first);
      }
    }
    await table.show(tester);
    table.game.askToClaim(true);
    table.game.claim();
    await table.settle(tester);
    expect(find.text('Du schaffst den Schnapser nicht'), findsOneWidget);
    expect(
      find.textContaining('Der Vierziger zählt nur bis zum 2. Stich'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await table.close(tester);
  });

  for (final size in const [
    Size(320, 568),
    Size(390, 844),
    Size(844, 390),
    Size(820, 1180),
    Size(1376, 1032),
  ]) {
    for (final players in [3, 4]) {
      testWidgets('$size: $players Spieler ohne Layoutfehler', (tester) async {
        _setSize(tester, size);
        final settings = await testSettings({
          'game': 'schnapsen',
          'pace': 'fast',
          'schnapsenSetup': _setup(players),
        });
        await tester.pumpWidget(KomApp(settings: settings));
        await _tapText(tester, 'Neue Partie');
        expect(find.byType(SeatView), findsNWidgets(players - 1));

        var checked = 0;
        void check() {
          final game = _game(tester);
          // Kurz vor dem Abräumen liegen alle Karten still.
          if (game.pile.length - game.settled != game.board.trickSize) return;
          if (game.active != null || game.sweepTo != null) return;
          checked++;
          final things = [
            for (final e in find.byType(SeatView).evaluate())
              tester.getRect(find.byWidget(e.widget)).deflate(8),
            for (final e in find.byType(TableCorner).evaluate())
              tester.getRect(find.byWidget(e.widget)),
          ];
          final played = [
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
            for (final b in [...things.skip(i + 1), ...played]) {
              final shared = a.intersect(b);
              expect(
                shared.width <= 6 || shared.height <= 8,
                isTrue,
                reason: '$a verdeckt $b',
              );
            }
          }
        }

        // So ist jeder einmal Rufer.
        for (var round = 0; round < players; round++) {
          await _playRound(tester, check: check);
          expect(tester.takeException(), isNull);
          expect(find.textContaining('schaff'), findsWidgets);
          if (_game(tester).stage == TableStage.matchOver) {
            await tester.pumpWidget(const SizedBox());
            await tester.pump(const Duration(seconds: 2));
            return;
          }
          if (round < players - 1) await _tapText(tester, 'Nächste Runde');
        }
        expect(checked, greaterThan(0));

        final saved = (await AppSettings.load()).savedOf(
          GameKind.schnapsen,
        ) as SavedSchnapsen;
        expect(saved.completedRounds, players);
        expect(saved.scores, hasLength(players));
        await tester.tap(find.byTooltip('Partie verlassen'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await _tapText(tester, 'Verlassen');
        await tester.pumpAndSettle();
        await _tapText(
          tester,
          'Fortsetzen: Runde ${players + 1}, Stand ${saved.standing}',
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(_game(tester).roundNumber, players + 1);
        expect(_game(tester).scores, saved.scores);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      });
    }
  }

  for (final size in const [
    Size(320, 568),
    Size(375, 667),
    Size(390, 844),
    Size(568, 320),
    Size(667, 375),
    Size(844, 390),
    Size(820, 1180),
    Size(1376, 1032),
  ]) {
    for (final (players, declarer) in const [
      (3, 0),
      (3, 1),
      (4, 0),
      (4, 1),
      (4, 2),
      (4, 3),
    ]) {
      testWidgets('$size: offener Bettler zu $players von Platz $declarer', (
        tester,
      ) async {
        _setSize(tester, size);
        final table = _FixedTable.beggar(players, declarer);
        final game = table.game;
        await table.show(tester);
        expect(find.text('Stiche'), findsNothing);
        final hands = table.match.seats.handSize;
        Rect cardOf(TablePlay play) => tester.getRect(
          find.descendant(
            of: find.byKey(ValueKey(play.id)),
            matching: find.byType(PlayingCard),
          ),
        );
        final places = <int, Rect>{};
        for (var i = 0; i < hands * 3; i++) {
          table.act(
            table.match.toMove!,
            core.ContractMove.play(table.beggarCard),
          );
          await table.settle(tester);
          // Nichts verschwindet, und nichts rückt nach.
          expect(game.pile, hasLength(i + 1));
          places[game.pile.last.id] = cardOf(game.pile.last);
          for (final play in game.pile) {
            expect(
              (cardOf(play).center - places[play.id]!.center).distance < 1,
              isTrue,
            );
          }
        }
        // Von jeder Karte sind Rang und Farbe frei.
        final cards = [for (final play in game.pile) cardOf(play)];
        final felt = tester.getRect(find.byType(TableView));
        final things = [
          for (final e in find.byType(SeatView).evaluate())
            tester.getRect(find.byWidget(e.widget)).deflate(4),
          for (final e in find.byType(TableCorner).evaluate())
            tester.getRect(find.byWidget(e.widget)),
        ];
        for (final (i, card) in cards.indexed) {
          expect(card.width, greaterThan(25));
          expect(felt.contains(card.topLeft), isTrue);
          expect(felt.contains(card.bottomRight), isTrue);
          final index = Rect.fromLTWH(
            card.left,
            card.top,
            card.width * 0.38,
            card.width * 0.66,
          );
          for (final other in cards.skip(i + 1)) {
            final shared = index.intersect(other);
            expect(
              shared.width <= 3 || shared.height <= 3,
              isTrue,
              reason: '$other verdeckt $card',
            );
          }
          for (final thing in things) {
            final shared = card.intersect(thing);
            expect(
              shared.width <= 3 || shared.height <= 3,
              isTrue,
              reason: '$card verdeckt $thing',
            );
          }
        }
        expect(find.textContaining('den Bettler'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await table.close(tester);
      });
    }
  }

  testWidgets('der offene Bettler steht nach dem Wiederkommen genauso da', (
    tester,
  ) async {
    _setSize(tester, const Size(390, 844));
    final table = _FixedTable.beggar(4, 1);
    for (var i = 0; i < 7; i++) {
      table.match.play(table.match.toMove!, table.beggarCard);
    }
    await table.show(tester);
    expect(table.game.pile, hasLength(7));
    expect(table.game.settled, 6);
    expect(table.game.winning, table.game.pile.last);
    await table.close(tester);
  });

  testWidgets('Trumpf rufen, Gang ansagen, ablegen, alle Stiche', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 568));
    final table = _FixedTable(
      [
        _c(_h, core.Rank.ace),
        _c(_h, core.Rank.ten),
        _c(_s, core.Rank.ace),
        _c(_k, core.Rank.ace),
        _c(_d, core.Rank.ace),
        _c(_h, core.Rank.king),
      ],
      [_c(_s, core.Rank.ten), _c(_h, core.Rank.queen)],
    );
    final game = table.game;
    await table.show(tester);
    // Erst drei Karten, dann die ganze Hand.
    expect(game.hand, hasLength(3));
    expect(find.text('Aufschlagen'), findsOneWidget);
    game.toggle(_c(_h, core.Rank.ten));
    await tester.pump();
    await tester.tap(find.text('Herz rufen'));
    await table.settle(tester);
    expect(game.hand, hasLength(6));
    expect(game.board.trump, _h);

    await tester.tap(find.text('Gang 9'));
    await tester.pump();
    expect(find.text('Gang für 9 Punkte'), findsOneWidget);
    expect(find.text('Ohne Trumpf alle Stiche machen.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Ansagen').last);
    await table.settle(tester);
    table
      ..act(1, const core.ContractMove.bid())
      ..act(2, const core.ContractMove.bid());
    await table.settle(tester);

    expect(game.board.declarer, 0);
    expect(game.hand, hasLength(8));
    expect(game.freshCards, hasLength(2));
    game
      ..toggle(_c(_h, core.Rank.queen))
      ..toggle(_c(_h, core.Rank.king))
      ..toggle(_c(_h, core.Rank.ten));
    // Die dritte Wahl ersetzt die erste.
    expect(game.selected, {_c(_h, core.Rank.king), _c(_h, core.Rank.ten)});
    game
      ..toggle(_c(_h, core.Rank.ten))
      ..toggle(_c(_h, core.Rank.queen));
    await tester.pump();
    await tester.tap(find.text('Ablegen'));
    await table.settle(tester);
    expect(game.hand, hasLength(6));
    expect(game.board.trump, isNull);
    expect(find.text('Gang: Du'), findsOneWidget);
    table.act(1, const core.ContractMove.kontra(said: true));
    await table.settle(tester);
    expect(find.text('Spritzt du zurück?'), findsOneWidget);
    await tester.tap(find.text('Re'));
    await table.settle(tester);
    expect(find.text('Gang ×4: Du'), findsOneWidget);

    for (final card in [
      _c(_h, core.Rank.ace),
      _c(_s, core.Rank.ace),
      _c(_k, core.Rank.ace),
      _c(_d, core.Rank.ace),
      _c(_h, core.Rank.ten),
      _c(_s, core.Rank.ten),
    ]) {
      game
        ..toggle(card)
        ..toggle(card);
      await table.settle(tester);
      for (
        var seat = table.match.toMove;
        seat != null && seat != 0;
        seat = table.match.toMove
      ) {
        table.act(seat, core.ContractMove.play(table.match.legalCards().first));
      }
      await table.settle(tester);
    }
    expect(find.text('Du schaffst den Gang'), findsOneWidget);
    expect(find.text('Zurückgespritzt: Es zählt vierfach'), findsOneWidget);
    expect(find.text('+36'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await table.close(tester);
  });

  testWidgets('ohne Talon, erster Stich, 66 melden', (tester) async {
    _setSize(tester, const Size(320, 568));
    final table = _FixedTable(
      [
        _c(_h, core.Rank.ace),
        _c(_h, core.Rank.king),
        _c(_h, core.Rank.queen),
        _c(_h, core.Rank.ten),
        _c(_s, core.Rank.ace),
        _c(_k, core.Rank.jack),
      ],
      [_c(_s, core.Rank.ten), _c(_d, core.Rank.queen)],
    );
    final game = table.game;
    await table.show(tester);
    game.toggle(_c(_h, core.Rank.ace));
    await tester.pump();
    await tester.tap(find.text('Herz rufen'));
    await table.settle(tester);

    final switcher = find.widgetWithText(FilterChip, 'Ohne Talon +1');
    expect(tester.widget<FilterChip>(switcher).onSelected, isNull);
    await tester.tap(find.text('Schnapser 6'));
    await tester.pump();
    await tester.ensureVisible(switcher);
    await tester.tap(switcher);
    await tester.pump();
    expect(find.text('Schnapser ohne Talon für 7 Punkte'), findsOneWidget);
    // Das normale Spiel überbietet nur ohne Talon.
    await tester.ensureVisible(find.text('Normales Spiel'));
    await tester.tap(find.text('Normales Spiel'));
    await tester.pump();
    expect(game.chosen, core.Contract.normal.fromHand);
    expect(game.canSwitchTalon, isFalse);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Ansagen').last);
    await table.settle(tester);
    for (final seat in [1, 2]) {
      table.act(seat, const core.ContractMove.bid());
    }
    for (final seat in [1, 2]) {
      table.act(seat, const core.ContractMove.kontra(said: false));
    }
    await table.settle(tester);
    expect(game.hand, hasLength(6));
    expect(game.task, core.ContractStep.play);
    expect(find.text('66'), findsNothing);

    Future<void> play(core.Card card) async {
      game
        ..toggle(card)
        ..toggle(card);
      await table.settle(tester);
      for (
        var seat = table.match.toMove;
        seat != null && seat != 0;
        seat = table.match.toMove
      ) {
        table.act(seat, core.ContractMove.play(table.match.legalCards().first));
      }
      await table.settle(tester);
    }

    await play(_c(_h, core.Rank.ace));
    await tester.tap(find.text('Stiche'));
    await tester.pumpAndSettle();
    expect(find.text('Deine Stiche'), findsOneWidget);
    expect(find.text('Erster Stich der Gegner'), findsOneWidget);
    expect(find.text('kein Stich'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Mit dem Ass allein sind es noch keine 66.
    await tester.tap(find.text('66'));
    await tester.pump();
    expect(find.text('Hast du 66 Augen?'), findsOneWidget);
    await tester.tap(find.text('Nein'));
    await tester.pump();
    await play(_c(_h, core.Rank.ten));
    game.toggle(_c(_h, core.Rank.king));
    await tester.pump();
    await tester.tap(find.text('40 ansagen'));
    await tester.pump();
    expect(find.text('40 ansagen und 66 melden?'), findsOneWidget);
    expect(find.text('Nur 40'), findsOneWidget);
    await tester.tap(find.text('66 melden'));
    await table.settle(tester);
    expect(
      find.text('Du schaffst das normale Spiel ohne Talon'),
      findsOneWidget,
    );
    // Gegner ohne Stich: drei Punkte und einer für das Spiel ohne Talon.
    expect(find.text('+4'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await table.close(tester);
  });

  testWidgets('nach dem Talon auf ein höheres Spiel erhöhen', (tester) async {
    _setSize(tester, const Size(320, 568));
    final table = _FixedTable(
      [
        _c(_h, core.Rank.ace),
        _c(_h, core.Rank.ten),
        _c(_s, core.Rank.ace),
        _c(_k, core.Rank.ace),
        _c(_d, core.Rank.jack),
        _c(_k, core.Rank.jack),
      ],
      [_c(_s, core.Rank.ten), _c(_d, core.Rank.ace)],
    );
    final game = table.game;
    table
      ..act(0, core.ContractMove.trump(_c(_h, core.Rank.ace)))
      ..act(0, core.ContractMove.bid(core.Contract.bettler.plain))
      ..act(1, const core.ContractMove.bid())
      ..act(2, const core.ContractMove.bid());
    await table.show(tester);
    await table.settle(tester);
    expect(find.text('Erhöhen'), findsOneWidget);
    // Die Taste bleibt auch mit gewählten Karten da.
    for (final rank in [core.Rank.jack, core.Rank.ace]) {
      game.toggle(_c(_d, rank));
      await tester.pump();
      expect(find.text('Erhöhen'), findsOneWidget);
    }
    expect(game.canConfirm, isTrue);
    // Der Hinweis daneben passt ganz hinein.
    final prompt = tester.renderObject<RenderParagraph>(
      find.text('Lege zwei Karten ab'),
    );
    expect(prompt.didExceedMaxLines, isFalse);

    await tester.tap(find.text('Erhöhen'));
    await tester.pump();
    expect(find.text('Bettler 4'), findsNothing);
    expect(find.text('Ohne Talon +1'), findsNothing);
    await tester.tap(find.text('Zurück'));
    await tester.pump();
    expect(find.text('Gang 9'), findsNothing);
    expect(game.selected, hasLength(2));
    await tester.tap(find.text('Erhöhen'));
    await tester.pump();
    await tester.tap(find.text('Gang 9'));
    await tester.pump();
    expect(find.text('Gang für 9 Punkte'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.widgetWithText(FilledButton, 'Erhöhen'));
    await table.settle(tester);
    expect(find.text('Gang: Du'), findsOneWidget);
    expect(game.task, core.ContractStep.discard);
    expect(game.hand, hasLength(8));
    game
      ..toggle(_c(_d, core.Rank.jack))
      ..toggle(_c(_k, core.Rank.jack));
    await tester.pump();
    await tester.tap(find.text('Ablegen'));
    await table.settle(tester);
    expect(game.board.contract, core.Contract.gang);
    expect(game.board.step, core.ContractStep.kontra);
    expect(tester.takeException(), isNull);
    await table.close(tester);
  });

  testWidgets('nach „Weiter“ gibt es nichts mehr zu erhöhen', (tester) async {
    _setSize(tester, const Size(320, 568));
    final table = _FixedTable(
      [
        _c(_h, core.Rank.ace),
        _c(_h, core.Rank.ten),
        _c(_s, core.Rank.ace),
        _c(_k, core.Rank.ace),
        _c(_d, core.Rank.jack),
        _c(_k, core.Rank.jack),
      ],
      [_c(_s, core.Rank.ten), _c(_d, core.Rank.ace)],
    );
    table.act(0, core.ContractMove.trump(_c(_h, core.Rank.ace)));
    await table.show(tester);
    await tester.tap(find.text('Weiter'));
    await table.settle(tester);
    table
      ..act(1, const core.ContractMove.bid())
      ..act(2, const core.ContractMove.bid());
    await table.settle(tester);
    expect(table.game.task, core.ContractStep.discard);
    expect(find.text('Lege zwei Karten ab'), findsOneWidget);
    expect(find.text('Erhöhen'), findsNothing);
    expect(tester.takeException(), isNull);
    await table.close(tester);
  });

  testWidgets('ohne höheres Spiel steht da, warum die Taste fehlt', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 568));
    final table = _FixedTable(
      [
        _c(_h, core.Rank.ace),
        _c(_h, core.Rank.ten),
        _c(_s, core.Rank.ace),
        _c(_k, core.Rank.ace),
        _c(_d, core.Rank.jack),
        _c(_k, core.Rank.jack),
      ],
      [_c(_s, core.Rank.ten), _c(_d, core.Rank.ace)],
    );
    table
      ..act(0, core.ContractMove.trump(_c(_h, core.Rank.ace)))
      ..act(0, core.ContractMove.bid(core.Contract.bauernschnapser.plain))
      ..act(1, const core.ContractMove.bid())
      ..act(2, const core.ContractMove.bid());
    await table.show(tester);
    await table.settle(tester);
    expect(find.text('Erhöhen'), findsNothing);
    final prompt = tester.renderObject<RenderParagraph>(
      find.text('Lege zwei Karten ab, höher geht es nicht'),
    );
    expect(prompt.didExceedMaxLines, isFalse);
    expect(tester.takeException(), isNull);
    await table.close(tester);
  });

  for (final size in const [
    Size(320, 568),
    Size(390, 844),
    Size(667, 375),
    Size(820, 1180),
  ]) {
    for (final good in [true, false]) {
      testWidgets(
        '$size: Gang auflegen, ${good ? 'gewonnen' : 'zu widerlegen'}',
        (tester) async {
          _setSize(tester, size);
          final table = _FixedTable(
            [
              _c(_h, core.Rank.ace),
              _c(_h, good ? core.Rank.ten : core.Rank.queen),
              _c(_s, core.Rank.ace),
              _c(_s, core.Rank.ten),
              _c(_k, core.Rank.ace),
              _c(_d, core.Rank.ace),
            ],
            [_c(_d, core.Rank.jack), _c(_d, core.Rank.queen)],
          );
          final game = table.game;
          table
            ..act(0, core.ContractMove.trump(_c(_h, core.Rank.ace)))
            ..act(0, core.ContractMove.bid(core.Contract.gang.fromHand))
            ..act(1, const core.ContractMove.bid())
            ..act(2, const core.ContractMove.bid());
          await table.show(tester);
          expect(find.text('Aufgelegt'), findsNothing);
          for (final seat in [1, 2]) {
            table.act(seat, const core.ContractMove.kontra(said: false));
          }
          await table.settle(tester);
          expect(find.text('Du spielst an'), findsOneWidget);

          // Die Taste bleibt auch mit einer gewählten Karte da.
          game.toggle(_c(_s, core.Rank.ace));
          await tester.pump();
          expect(find.text('Legen'), findsOneWidget);
          final prompt = tester.renderObject<RenderParagraph>(
            find.text('Noch einmal tippen'),
          );
          expect(prompt.didExceedMaxLines, isFalse);

          await tester.tap(find.text('Aufgelegt'));
          await tester.pump();
          final question = tester.renderObject<RenderParagraph>(
            find.text('Sicher nicht zu verlieren?'),
          );
          expect(question.didExceedMaxLines, isFalse);
          await tester.tap(find.text('Nein'));
          await tester.pump();
          expect(table.match.board.laidDown, isNull);
          await tester.tap(find.text('Aufgelegt'));
          await tester.pump();
          await tester.tap(find.text('Aufgelegt'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(table.match.board.laidDown!.holds, good);
          expect(tester.takeException(), isNull);
          await table.settle(tester);

          if (good) {
            expect(find.text('Du schaffst den Gang ohne Talon'), findsOne);
            expect(find.text('Aufgelegt: nicht mehr zu verlieren'), findsOne);
            expect(find.text('+10'), findsOneWidget);
          } else {
            expect(
              find.text('Du schaffst den Gang ohne Talon nicht'),
              findsOneWidget,
            );
            expect(
              find.textContaining('einen Stich mit Herz König'),
              findsOneWidget,
            );
            expect(find.text('+10'), findsNWidgets(2));
          }
          expect(game.hand, isEmpty);
          expect(tester.takeException(), isNull);
          await table.close(tester);
        },
      );
    }
  }

  testWidgets('beim Bettler lässt sich nicht auflegen', (tester) async {
    _setSize(tester, const Size(390, 844));
    final table = _FixedTable.beggar(3, 0);
    await table.show(tester);
    expect(table.game.task, core.ContractStep.play);
    expect(find.text('Legen'), findsOneWidget);
    expect(find.text('Aufgelegt'), findsNothing);
    await table.close(tester);
  });

  testWidgets('verzählt beim Melden', (tester) async {
    _setSize(tester, const Size(320, 568));
    final table = _FixedTable(
      [
        _c(_h, core.Rank.ace),
        _c(_h, core.Rank.ten),
        _c(_h, core.Rank.queen),
        _c(_k, core.Rank.jack),
        _c(_s, core.Rank.jack),
        _c(_d, core.Rank.jack),
      ],
      [_c(_s, core.Rank.queen), _c(_d, core.Rank.queen)],
    );
    table
      ..act(0, core.ContractMove.trump(_c(_h, core.Rank.ace)))
      ..act(0, core.ContractMove.bid(core.Contract.normal.fromHand))
      ..act(1, const core.ContractMove.bid())
      ..act(2, const core.ContractMove.bid())
      ..act(1, const core.ContractMove.kontra(said: true))
      ..act(0, const core.ContractMove.kontra(said: false))
      ..act(0, core.ContractMove.play(_c(_h, core.Rank.ace)));
    for (final seat in [1, 2]) {
      table.act(seat, core.ContractMove.play(table.match.legalCards().first));
    }
    table.act(0, core.ContractMove.claim());
    await table.show(tester);
    await table.settle(tester);
    expect(
      find.text('Du schaffst das normale Spiel ohne Talon nicht'),
      findsOneWidget,
    );
    expect(find.textContaining('aber es sind nur'), findsOneWidget);
    expect(find.text('Gespritzt: Es zählt doppelt'), findsOneWidget);
    // Beide Gegner: drei Punkte und einer ohne Talon, verdoppelt.
    expect(find.text('+8'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    await table.close(tester);
  });

  testWidgets('Spielerzahl wählen und die Regeln lesen', (tester) async {
    _setSize(tester, const Size(320, 568));
    final settings = await testSettings({'game': 'schnapsen'});
    await tester.pumpWidget(KomApp(settings: settings));
    expect(settings.tableSetup.size, 2);
    await _tapText(tester, '3');
    expect(settings.tableSetup.size, 3);
    await _tapText(tester, '4');
    expect(find.text('Bauernschnapsen zu viert'), findsOneWidget);
    await _tapText(tester, 'Spielregeln');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Zu viert: Punkte'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
    expect((await AppSettings.load()).schnapsenSetup.players, 4);
  });

  testWidgets('zu viert im WLAN mit gewähltem Partner', (tester) async {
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
    // Von zwei auf vier Plätze: Jetzt gibt es Partner.
    session.host!.resize(4);
    await tester.pump();
    await tester.pump();
    for (final text in ['Dein Partner', 'Ein Paar sind Johny und Ben']) {
      await tester.scrollUntilVisible(
        find.textContaining(text),
        100,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.tap(find.text('Partie starten'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    final game = _game(tester);
    expect(game.playerCount, 4);
    expect(game.nameOf(2), 'Ben');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('zwei Menschen und ein Computer im WLAN', (tester) async {
    _setSize(tester, const Size(320, 568));
    final session = LanSession.host(
      TablePlayer(name: 'Johny', token: 'gastgeber'),
      tableGame: const SchnapsenSetup(players: 3).tableGame(),
      size: 3,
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
    await tester.scrollUntilVisible(
      find.textContaining('Schnapsen zu dritt'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Partie starten'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    final game = _game(tester);
    expect([1, 2].map(game.nameOf), contains('Ben'));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  test('Spielstände vor dem Spiel zu dritt bleiben gültig', () {
    final old = SavedSchnapsen.fromJson({
      'setup': {'level': 'hard'},
      'completedRounds': 2,
      'lastDealer': 1,
      'scores': [3, 1],
    });
    expect(old.setup.players, 2);
    expect(
      () => SavedSchnapsen.fromJson({
        'setup': {'level': 'hard', 'players': 3},
        'completedRounds': 2,
        'lastDealer': 1,
        'scores': [3, 1],
      }),
      throwsA(anything),
    );
  });
}
