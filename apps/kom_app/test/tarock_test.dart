import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/card_table_controller.dart';
import 'package:kom_app/lan/lan_session.dart';
import 'package:kom_app/lan/table_player.dart';
import 'package:kom_app/main.dart';
import 'package:kom_app/screens/lan_table_screen.dart';
import 'package:kom_app/tarock_controller.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/widgets/card_pictures.dart';
import 'package:kom_app/widgets/playing_card.dart';
import 'package:kom_app/widgets/seat_view.dart';
import 'package:kom_app/widgets/tarock_table.dart';
import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarock_core/tarock_core.dart' as core;

import 'helpers.dart';

/// `--dart-define=KOM_SHOTS=<Ordner>` legt dort Bilder ab.
const _shots = String.fromEnvironment('KOM_SHOTS');

void _setSize(WidgetTester tester, Size size) {
  final ratio = _shots.isEmpty ? 1.0 : 2.0;
  tester.view.physicalSize = size * ratio;
  tester.view.devicePixelRatio = ratio;
  addTearDown(tester.view.reset);
}

Future<void> _shot(WidgetTester tester, String name) async {
  if (_shots.isEmpty) return;
  await tester.runAsync(
    () => CardPictures.instance.prepare([
      for (final c in core.tarockDeck) ?tarockPicture(c),
    ]),
  );
  await tester.pump();
  final size = tester.view.physicalSize / tester.view.devicePixelRatio;
  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & tester.view.physicalSize);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_shots/${size.width.toInt()}-$name.png')
        .writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

TarockController _game(WidgetTester tester) =>
    tester.widget<TarockTable>(find.byType(TarockTable)).game;

/// Die Karte [card] auf einer Tafel oder in der Hand.
Finder _card(core.TarockCard card) =>
    find.byWidgetPredicate((w) => w is PlayingCard && w.card == card);

/// Spielt über die Oberfläche, bis die Runde vorbei ist.
Future<void> _playRound(WidgetTester tester) async {
  for (var i = 0; i < 4000; i++) {
    final game = _game(tester);
    if (game.isRoundOver) {
      await tester.pump(const Duration(milliseconds: 500));
      return;
    }
    switch (game.task) {
      case core.TarockStep.bid:
        // Reihum jedes Spiel einmal versuchen.
        final options = game.biddable;
        final contract = options[game.roundNumber % options.length];
        final chip = find.text('${contract.label} ${tarockWorth(contract)}');
        await tester.ensureVisible(chip);
        await tester.pump();
        await tester.tap(chip);
        await tester.pump();
        await tester.tap(find.widgetWithText(FilledButton, 'Ansagen'));
      case core.TarockStep.callKing:
        final king = core.tarockCard(core.Suit.values[game.roundNumber % 4], 8);
        await tester.tap(_card(king).first);
        await tester.pump();
        await tester.tap(find.text('Rufen'));
      case core.TarockStep.takeTalon:
        await tester.tap(_card(game.board.halfOf(1).last).first);
        await tester.pump();
        await tester.tap(find.text('Nehmen'));
      case core.TarockStep.discard:
        for (final card in game.playableCards.toList()) {
          if (game.discardsLeft == 0) break;
          if (!game.selected.contains(card)) game.toggle(card);
        }
        await tester.pump();
        await tester.tap(find.text('Verlegen'));
      case core.TarockStep.announce:
        // Jede zweite Runde alles ansagen, was geht.
        if (game.roundNumber.isEven || game.board.needsBird) {
          for (final say in game.sayable) {
            final chip = find.textContaining(
              RegExp('^${RegExp.escape(tarockSayName(say))} [×0-9]'),
            );
            await tester.ensureVisible(chip);
            await tester.pump();
            await tester.tap(chip);
            await tester.pump();
          }
        }
        await tester.tap(
          find.widgetWithText(
            FilledButton,
            game.chosenSays.isEmpty ? 'Weiter' : 'Ansagen',
          ),
        );
      case core.TarockStep.play:
        game.toggle(game.playableCards.last);
        await tester.pump();
        await tester.tap(find.text('Legen'));
      case _:
        break;
    }
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  }
  fail('Die Runde endet nicht');
}

/// Ein Tisch mit fester Verteilung, bei dem der Test für die anderen zieht.
/// Der Mensch sitzt auf Platz [seat] der Partie.
class _FixedTable {
  _FixedTable(this.seat, {int seed = 1, int dealer = 0, this.watching = false})
    : match = core.TarockMatch(firstDealer: dealer, random: Random(seed))
        ..startNextRound();

  final int seat;
  final bool watching;
  final core.TarockMatch match;
  late final game = TarockController(
    first: _snapshot,
    send: (m) {
      if (m is! core.MoveMessage) return;
      core.TarockMove(m.action, m.cards).applyTo(match, seat);
      update();
    },
    pace: () => 0,
    watching: watching,
  );

  core.TarockSnapshot get _snapshot => core.TarockSnapshot.fromJson(
    jsonDecode(
      jsonEncode(
        core.TarockSnapshot.of(match, const [
          core.SeatInfo('Anna', core.SeatStatus.bot),
          core.SeatInfo('Resi', core.SeatStatus.bot),
          core.SeatInfo('Franz', core.SeatStatus.bot),
          core.SeatInfo('Sepp', core.SeatStatus.bot),
        ], watching ? 4 : seat).toJson(),
      ),
    ) as Map<String, Object?>,
  );

  void update() => game.receive(_snapshot.toJson());

  /// Niemand sagt etwas an.
  void noSays() {
    while (match.board.step == core.TarockStep.announce) {
      match.announce(match.toMove!, const []);
    }
  }

  void bid(List<core.TarockContract?> bids) {
    for (final bid in bids) {
      match.bid(match.toMove!, bid);
    }
  }

  /// Zieht für alle, bis [stop] gilt.
  void playUntil(bool Function() stop) {
    final bot = core.TarockMediumBot(random: Random(1));
    while (match.toMove != null && !stop()) {
      final p = match.toMove!;
      bot.chooseMove(core.TarockView.of(match, p)).applyTo(match, p);
    }
  }

  Future<void> show(WidgetTester tester) async {
    await tester.pumpWidget(
      SettingsScope(
        settings: await testSettings(),
        child: MaterialApp(
          theme: komTheme(Cloth.petrol),
          home: TarockTable(game: game, matchOverActions: const []),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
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

const _pass = <core.TarockContract?>[null, null, null];

void main() {
  for (final size in _sizes) {
    testWidgets('$size: ganze Partie ohne Layoutfehler', (tester) async {
      _setSize(tester, size);
      final settings = await testSettings({
        'game': 'tarock',
        'pace': 'fast',
        'tarockSetup': jsonEncode(
          const TarockSetup(
            level: BotLevel.easy,
            rules: core.TarockRules(rounds: 4),
          ).toJson(),
        ),
      });
      await tester.pumpWidget(KomApp(settings: settings));
      await _tapText(tester, 'Neue Partie');
      await tester.pump();
      expect(find.byType(SeatView), findsNWidgets(3));
      expect(find.text('Runde 1 von 4'), findsOneWidget);
      for (var round = 1; ; round++) {
        await _playRound(tester);
        final game = _game(tester);
        expect(game.scores.reduce((a, b) => a + b), 0);
        final saved =
            (await AppSettings.load()).savedOf(GameKind.tarock) as SavedTarock?;
        if (game.stage == TableStage.matchOver) {
          expect(round, 4);
          expect(saved, isNull);
          expect(find.textContaining('die Partie'), findsOneWidget);
          break;
        }
        expect(saved!.completedRounds, round);
        expect(saved.scores, game.scores);
        await _tapText(tester, 'Nächste Runde');
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('$size: ein Rufer vom Bieten bis zur Abrechnung', (
      tester,
    ) async {
      _setSize(tester, size);
      final table = _FixedTable(1, seed: 11)..bid(_pass);
      await table.show(tester);
      final game = table.game;
      expect(find.text('Alle passen: Wähle ein Spiel'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Ansagen'))
            .onPressed,
        isNull,
      );
      for (final contract in core.TarockContract.values.reversed) {
        final chip = find.text('${contract.label} ${tarockWorth(contract)}');
        await tester.ensureVisible(chip);
        await tester.pump();
        await tester.tap(chip);
        await tester.pump();
        expect(find.text(tarockHint(contract)), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      await _shot(tester, '1-bieten');
      await tester.tap(find.widgetWithText(FilledButton, 'Ansagen'));
      await table.settle(tester);

      // Ein König, den jemand anderes auf der Hand hat.
      final king = [
        for (final p in [0, 2, 3])
          ...table.match.hand(p).where((c) => c.isKing),
      ].first;
      await tester.tap(_card(king).first);
      await tester.pump();
      await _shot(tester, '2-rufen');
      await tester.tap(find.text('Rufen'));
      await table.settle(tester);
      expect(find.text('Welche Hälfte nimmst du?'), findsOneWidget);
      final half = table.match.board.halfOf(1);
      await tester.tap(_card(half.first).first);
      await tester.pump();
      await _shot(tester, '3-talon');
      await tester.tap(find.text('Nehmen'));
      await table.settle(tester);
      expect(game.hand, hasLength(15));
      expect(game.freshCards, half.toSet());
      for (final card in game.playableCards.take(3).toList()) {
        if (!game.selected.contains(card)) {
          await tester.tap(_card(card).last, warnIfMissed: false);
          await tester.pump();
        }
      }
      // Auf der Hand verdecken sich Karten; zur Sicherheit auffüllen.
      for (final card in game.playableCards.toList()) {
        if (game.discardsLeft == 0) break;
        if (!game.selected.contains(card)) game.toggle(card);
      }
      await tester.pump(const Duration(milliseconds: 300));
      await _shot(tester, '4-verlegen');
      await tester.tap(find.text('Verlegen'));
      await table.settle(tester);
      expect(game.hand, hasLength(12));
      expect(find.text('Willst du etwas ansagen?'), findsOneWidget);
      await _shot(tester, '4b-ansagen');
      await tester.tap(find.widgetWithText(FilledButton, 'Weiter'));
      for (final p in [2, 3, 0]) {
        table.match.announce(p, const []);
      }
      table.update();
      await table.settle(tester);
      expect(find.text('Du spielst an'), findsOneWidget);
      // Wer den König hat, steht noch nirgends.
      for (final word in ['Partner', 'Gegner']) {
        expect(find.text(word), findsNothing);
      }
      table
        ..playUntil(
          () => table.match.toMove == 1 && table.match.board.trick.length == 3,
        )
        ..update();
      await table.settle(tester);
      await _shot(tester, '5-stich');
      // Lange drücken zeigt die Karte groß.
      final shown = game.hand.firstWhere((c) => tarockPicture(c) != null);
      await tester.longPressAt(
        tester.getTopLeft(_card(shown).last) + const Offset(6, 12),
      );
      await tester.pumpAndSettle();
      final large = find.byWidgetPredicate(
        (w) => w is PlayingCard && w.card == shown && w.width == 260,
      );
      expect(large, findsOneWidget);
      expect(find.text(cardName(shown)), findsOneWidget);
      await _shot(tester, '5b-gross');
      Navigator.of(tester.element(large)).pop();
      await tester.pumpAndSettle();
      table
        ..playUntil(
          () => table.match.board.partnerKnown && table.match.toMove == 1,
        )
        ..update();
      await table.settle(tester);
      expect(find.text('Partner'), findsOneWidget);
      expect(find.text('Gegner'), findsNWidgets(2));
      await _shot(tester, '6-partner');
      table
        ..playUntil(() => false)
        ..update();
      await table.settle(tester);
      await table.settle(tester);
      expect(find.textContaining('den Rufer'), findsOneWidget);
      expect(find.textContaining('Punkte'), findsOneWidget);
      await _shot(tester, '7-ergebnis');
      await tester.tap(find.text('Protokoll'));
      await table.settle(tester);
      expect(find.textContaining('Rufer: Du und'), findsWidgets);
      await _shot(tester, '8-protokoll');
      await table.close(tester);
    });

    testWidgets('$size: Trischaken und die Ansicht der anderen', (
      tester,
    ) async {
      _setSize(tester, size);
      final table = _FixedTable(1, seed: 3)
        ..bid([..._pass, core.TarockContract.trischaken]);
      await table.show(tester);
      expect(find.text('Trischaken'), findsOneWidget);
      table
        ..playUntil(
          () =>
              table.match.toMove == 1 &&
              table.match.board.tricks.length == 5 &&
              table.match.board.trick.isNotEmpty,
        )
        ..update();
      await table.settle(tester);
      await _shot(tester, 't1-stich');
      table
        ..playUntil(() => false)
        ..update();
      await table.settle(tester);
      await table.settle(tester);
      expect(find.textContaining('das Trischaken'), findsOneWidget);
      await _shot(tester, 't2-ergebnis');
      await table.close(tester);
    });

    testWidgets('$size: ouvert liegen alle Hände offen', (tester) async {
      _setSize(tester, size);
      // Einmal spielt der Mensch selbst, einmal der Platz nach ihm.
      for (final (seat, contract, name) in [
        (1, core.TarockContract.bettlerOuvert, 'o1-selbst'),
        (0, core.TarockContract.piccoloOuvert, 'o2-gegen'),
      ]) {
        late _FixedTable table;
        for (var seed = 1; ; seed++) {
          table = _FixedTable(seat, seed: seed)
            ..bid([..._pass, contract])
            ..noSays();
          table.playUntil(
            () =>
                table.match.board.tricks.length == 1 &&
                table.match.board.trick.isEmpty,
          );
          if (table.match.board.step == core.TarockStep.play) break;
          table.game.dispose();
        }
        await table.show(tester);
        expect(find.textContaining('Ab dem zweiten Stich'), findsOneWidget);
        final seats = [
          for (final s in find.byType(SeatView).evaluate())
            tester.getCenter(find.byWidget(s.widget)),
        ];
        table
          ..playUntil(
            () =>
                table.match.board.open != null && table.match.toMove == seat ||
                table.match.toMove == null,
          )
          ..update();
        await table.settle(tester);
        if (!table.game.isRoundOver) {
          expect(find.textContaining('Ab dem zweiten Stich'), findsNothing);
          expect(find.bySemanticsLabel(RegExp('^Hand von ')), findsNWidgets(3));
          // Der Tisch springt beim Auflegen nicht.
          expect([
            for (final s in find.byType(SeatView).evaluate())
              tester.getCenter(find.byWidget(s.widget)),
          ], seats);
        }
        await _shot(tester, name);
        table
          ..playUntil(() => false)
          ..update();
        for (var i = 0; i < 4; i++) {
          await table.settle(tester);
        }
        expect(find.textContaining(contract.label), findsWidgets);
        expect(find.textContaining('Augen'), findsNothing);
        await _shot(tester, '$name-ergebnis');
        await table.close(tester);
      }
    });

    testWidgets('$size: Besserrufer, Ansagen und Kontra', (tester) async {
      _setSize(tester, size);
      // Eine Verteilung, bei der der Mensch den Pagat hat und der Herzkönig
      // bei Platz 2 ist.
      late _FixedTable table;
      for (var seed = 1; ; seed++) {
        table = _FixedTable(1, seed: seed)..bid(_pass);
        final hand = table.match.hand(1);
        final tarocks = hand.where((c) => c.isTarock).length;
        if (hand.contains(core.tarockCard(core.Suit.none, 1)) &&
            tarocks > 6 &&
            table.match
                .hand(2)
                .contains(core.tarockCard(core.Suit.hearts, 8))) {
          break;
        }
        table.game.dispose();
      }
      table.bid([core.TarockContract.besserrufer]);
      table.match
        ..callKing(1, core.Suit.hearts)
        ..takeHalf(1, 0);
      table.match.discard(
        1,
        core.tarockDiscardable(table.match.hand(1), 3).take(3).toList(),
      );
      await table.show(tester);
      final game = table.game;
      FilledButton button() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Ansagen'),
      );
      expect(find.text('Sag einen Vogel an'), findsOneWidget);
      expect(button().onPressed, isNull);
      expect(find.textContaining('Kontra'), findsNothing);
      await tester.tap(find.text('Trull 2'));
      await tester.pump();
      expect(button().onPressed, isNull);
      await tester.tap(find.text('Pagat ultimo 2'));
      await tester.pump();
      expect(button().onPressed, isNotNull);
      await _shot(tester, 'b1-ansagen');
      await tester.tap(find.widgetWithText(FilledButton, 'Ansagen'));
      table.match
        ..announce(2, [const core.TarockSay(core.TarockBonus.kingUltimo, 0)])
        ..announce(3, [
          const core.TarockSay(null, 1),
          const core.TarockSay(core.TarockBonus.pagat, 1),
        ])
        ..announce(0, const []);
      table.update();
      await table.settle(tester);
      expect(
        find.textContaining('Angesagt: Spiel ×2 · Trull (Du)'),
        findsOneWidget,
      );
      expect(game.isFriend(1), isTrue);
      await tester.tap(find.text('Rekontra Pagat ultimo 8'));
      await tester.pump();
      await _shot(tester, 'b2-rekontra');
      await tester.tap(find.widgetWithText(FilledButton, 'Ansagen'));
      for (final p in [2, 3, 0]) {
        table.match.announce(p, const []);
      }
      table.update();
      await table.settle(tester);
      expect(find.textContaining('Pagat ultimo ×4 (Du)'), findsOneWidget);
      // Der Pagat bleibt bis zum letzten Stich auf der Hand.
      expect(
        game.playableCards,
        isNot(contains(core.tarockCard(core.Suit.none, 1))),
      );
      table
        ..playUntil(
          () => table.match.toMove == 1 && table.match.board.trick.length == 3,
        )
        ..update();
      await table.settle(tester);
      await _shot(tester, 'b3-stich');
      table
        ..playUntil(() => false)
        ..update();
      await table.settle(tester);
      await table.settle(tester);
      expect(find.textContaining('den Besserrufer'), findsOneWidget);
      expect(find.text('Kontra: Spiel ×2'), findsOneWidget);
      expect(find.textContaining('Pagat ultimo! +8'), findsOneWidget);
      await _shot(tester, 'b4-ergebnis');
      await tester.tap(find.text('Protokoll'));
      await table.settle(tester);
      expect(find.text('Du: Trull, Pagat ultimo'), findsOneWidget);
      await _shot(tester, 'b5-protokoll');
      await table.close(tester);
    });

    testWidgets('$size: ein Gegner gibt Kontra und sagt dann an', (
      tester,
    ) async {
      _setSize(tester, size);
      final table = _FixedTable(0, seed: 11)
        ..bid([..._pass, core.TarockContract.solorufer]);
      final king = table.match.hand(2).firstWhere((c) => c.isKing);
      table.match.callKing(1, king.suit);
      for (final p in [1, 2, 3]) {
        table.match.announce(p, const []);
      }
      await table.show(tester);
      expect(find.text('Kontra ×2'), findsOneWidget);
      expect(find.textContaining('Trull'), findsNothing);
      await tester.tap(find.text('Kontra ×2'));
      await tester.pump();
      await tester.tap(find.text('Trull 4'));
      await tester.pump();
      await _shot(tester, 'b6-kontra');
      // Ohne das Kontra geht auch die Prämie nicht mehr.
      await tester.tap(find.text('Kontra ×2'));
      await tester.pump();
      expect(table.game.chosenSays, isEmpty);
      await table.close(tester);
    });

    testWidgets('$size: Farbensolo', (tester) async {
      _setSize(tester, size);
      final table = _FixedTable(1, seed: 11)
        ..bid([..._pass, core.TarockContract.farbensolo])
        ..noSays();
      await table.show(tester);
      expect(table.game.playableCards.any((c) => c.isTarock), isFalse);
      table
        ..playUntil(
          () => table.match.toMove == 1 && table.match.board.trick.length == 3,
        )
        ..update();
      await table.settle(tester);
      await _shot(tester, 'f1-stich');
      table
        ..playUntil(() => false)
        ..update();
      await table.settle(tester);
      await table.settle(tester);
      expect(find.textContaining('das Farbensolo'), findsOneWidget);
      await _shot(tester, 'f2-ergebnis');
      await table.close(tester);
    });

    testWidgets('$size: Sechserdreier, 18 Karten auf der Hand', (tester) async {
      _setSize(tester, size);
      final table = _FixedTable(1, seed: 5)
        ..bid([..._pass, core.TarockContract.sechserdreier]);
      await table.show(tester);
      expect(table.game.hand, hasLength(18));
      expect(find.text('Verlege noch 6 Karten'), findsOneWidget);
      await _shot(tester, 's1-verlegen');
      await table.close(tester);
    });
  }

  testWidgets('gespielt wird gegen den Uhrzeigersinn', (tester) async {
    _setSize(tester, const Size(390, 844));
    final table = _FixedTable(1)
      ..bid([..._pass, core.TarockContract.trischaken]);
    await table.show(tester);
    Offset seat(String name) => tester.getCenter(
      find.byWidgetPredicate((w) => w is SeatView && w.look.name == name),
    );
    // Platz 2 kommt nach dem Menschen dran und sitzt rechts.
    expect(seat('Franz').dx, greaterThan(seat('Anna').dx));
    expect(seat('Sepp').dy, lessThan(seat('Franz').dy));
    for (var i = 0; i < 2; i++) {
      table.match.play(table.match.toMove!, table.match.legalCards().first);
    }
    table.update();
    await table.settle(tester);
    final card = table.game.pile.last;
    expect(card.player, 1);
    expect(
      tester.getCenter(_card(card.cards.single).first).dx,
      greaterThan(390 / 2),
      reason: 'Die Karte liegt auf seiner Seite',
    );
    await table.close(tester);
  });

  testWidgets('König im Talon: aufgeben', (tester) async {
    _setSize(tester, const Size(320, 568));
    // Eine Verteilung mit einem König im Talon suchen.
    for (var seed = 0; ; seed++) {
      final table = _FixedTable(1, seed: seed)
        ..bid([..._pass, core.TarockContract.rufer]);
      final held = [for (var p = 0; p < 4; p++) ...table.match.hand(p)];
      final king = core.tarockDeck
          .where((c) => c.isKing && !held.contains(c))
          .firstOrNull;
      if (king == null) continue;
      table.match.callKing(1, king.suit);
      await table.show(tester);
      expect(find.text('${cardName(king)} liegt im Talon'), findsOneWidget);
      await _shot(tester, 'k1-im-talon');
      await tester.tap(find.text('Aufgeben'));
      await table.settle(tester);
      expect(find.text('Du verlierst den Rufer'), findsOneWidget);
      expect(table.game.scores, [-3, 1, 1, 1]);
      await table.close(tester);
      return;
    }
  });

  testWidgets('wer den König hat, weiß als Einziger Bescheid', (tester) async {
    _setSize(tester, const Size(390, 844));
    for (final seat in [0, 2, 3]) {
      final table = _FixedTable(seat, seed: 11)
        ..bid([..._pass, core.TarockContract.rufer]);
      final king = table.match.hand(2).firstWhere((c) => c.isKing);
      table.match.callKing(1, king.suit);
      table.playUntil(() => table.match.board.step == core.TarockStep.announce);
      table.noSays();
      await table.show(tester);
      // Der Spieler sitzt vom Menschen aus auf diesem Platz.
      final declarer = (1 - seat) % 4;
      expect(table.game.board.declarer, declarer);
      expect(table.game.isFriend(declarer), seat == 2);
      if (seat != 2) {
        final others = [1, 2, 3]..remove(declarer);
        for (final p in others) {
          expect(table.game.attacks(p), isNull);
        }
      }
      await table.close(tester);
    }
  });

  testWidgets('wer nur den Tisch zeigt, sieht alle vier', (tester) async {
    _setSize(tester, const Size(1180, 820));
    final table = _FixedTable(0, seed: 11, watching: true)
      ..bid([..._pass, core.TarockContract.rufer])
      ..playUntil(() => false);
    await table.show(tester);
    for (var i = 0; i < 4; i++) {
      await table.settle(tester);
    }
    expect(find.byType(SeatView), findsNWidgets(4));
    expect(find.textContaining('den Rufer'), findsOneWidget);
    await table.close(tester);
  });

  testWidgets('beim Zuschauen liegen ouvert alle vier Hände offen', (
    tester,
  ) async {
    for (final size in const [Size(1180, 820), Size(390, 844)]) {
      _setSize(tester, size);
      late _FixedTable table;
      for (var seed = 1; ; seed++) {
        table = _FixedTable(0, seed: seed, watching: true)
          ..bid([..._pass, core.TarockContract.bettlerOuvert])
          ..noSays();
        final board = table.match.board;
        table.playUntil(() => board.open != null && board.trick.length == 3);
        if (board.trick.isNotEmpty) break;
        table.game.dispose();
      }
      await table.show(tester);
      for (var i = 0; i < 4; i++) {
        await table.settle(tester);
      }
      await _shot(tester, 'z1-zuschauen');
      expect(find.bySemanticsLabel(RegExp('^Hand von ')), findsNWidgets(4));
      await table.close(tester);
    }
  });

  testWidgets('Fortsetzen und eigene Regeln', (tester) async {
    _setSize(tester, const Size(320, 568));
    final settings = await testSettings({'game': 'tarock'});
    settings.keepSaved(
      GameKind.tarock,
      const SavedTarock(
        setup: TarockSetup(),
        completedRounds: 2,
        lastDealer: 1,
        scores: [-2, 6, -2, -2],
      ),
    );
    await tester.pumpWidget(KomApp(settings: await AppSettings.load()));
    await _tapText(tester, '12');
    expect(find.text('Tarock: Königrufen zu viert'), findsOneWidget);
    expect((await AppSettings.load()).tarockSetup.rules.rounds, 12);
    await _tapText(tester, 'Spielregeln');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Sechserdreier: 4 Punkte'), 200);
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

  testWidgets('gemeinsam im WLAN', (tester) async {
    _setSize(tester, const Size(320, 568));
    final session = LanSession.host(
      TablePlayer(name: 'Johny', token: 'gastgeber'),
      tableGame: const TarockSetup().tableGame(),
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
      find.text('Tarock: Königrufen, 8 Runden'),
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
