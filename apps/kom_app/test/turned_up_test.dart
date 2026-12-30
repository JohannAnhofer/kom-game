import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/contract_controller.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/widgets/contract_table.dart';
import 'package:kom_app/widgets/playing_card.dart';
import 'package:kom_app/widgets/seat_view.dart';
import 'package:kom_app/widgets/table_corner.dart';
import 'package:kom_app/widgets/table_scaffold.dart';
import 'package:kom_app/widgets/table_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schnapsen_core/schnapsen_core.dart' as core;

import 'helpers.dart';

/// `--dart-define=KOM_SHOTS=<Ordner>` legt dort Bilder ab.
const _shots = String.fromEnvironment('KOM_SHOTS');

const _names = ['Johny', 'Resi', 'Sepp', 'Vroni'];

Future<void> _shot(WidgetTester tester, String name) async {
  if (_shots.isEmpty) return;
  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & tester.view.physicalSize);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_shots/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Finder _cardIn(Type parent, core.Card card) => find.descendant(
  of: find.byType(parent),
  matching: find.byWidgetPredicate((w) => w is PlayingCard && w.card == card),
);

/// Schlägt auf und spielt bis zur ersten Karte. Mit [beggar] sagt der Platz
/// nach dem Rufer einen Bettler an.
Future<void> _check(
  WidgetTester tester,
  Size size,
  int players,
  int caller, {
  bool beggar = false,
  bool watching = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final match = core.ContractMatch(
    core.ContractSeats.of(players),
    firstDealer: (caller + players - 1) % players,
    random: Random(caller),
  )..startNextRound();
  expect(match.toMove, caller);
  final seats = [
    for (final name in _names.take(players))
      core.SeatInfo(name, core.SeatStatus.present),
  ];
  Map<String, Object?> view() =>
      core.ContractSnapshot.of(match, seats, watching ? players : 0).toJson();
  final game = ContractController(
    first: core.ContractSnapshot.fromJson(view()),
    send: (_) {},
    pace: () => 1,
    watching: watching,
  );
  await tester.pumpWidget(
    SettingsScope(
      settings: await testSettings(),
      child: MaterialApp(
        theme: komTheme(Cloth.petrol),
        home: ContractTable(game: game, matchOverActions: const []),
      ),
    ),
  );
  Future<void> settle() async {
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  await settle();
  match.nameTrump(caller);
  final card = (match.events.single as core.ContractTrumpNamed).turned!;
  final name =
      '${size.width.toInt()}x${size.height.toInt()}-$players-$caller'
      '${beggar ? '-bettler' : ''}${watching ? '-tv' : ''}';
  var panels = 0;

  Future<void> expectVisible() async {
    game.receive(view());
    await settle();
    expect(tester.takeException(), isNull);
    final panel = find.byType(TablePanel);
    final Rect rect;
    if (panel.evaluate().isNotEmpty) {
      panels++;
      final shown = _cardIn(TablePanel, card);
      expect(shown, findsOneWidget);
      rect = tester.getRect(shown);
      expect(
        rect.overlaps(tester.getRect(find.text('Ansagen').first)),
        isFalse,
      );
      for (final e in find.byType(ChoiceChip).evaluate()) {
        final chip = tester.getRect(find.byWidget(e.widget));
        expect(rect.overlaps(chip.deflate(6)), isFalse);
      }
      await _shot(tester, '$name-tafel');
    } else {
      final shown = _cardIn(TableView, card);
      expect(shown, findsOneWidget);
      rect = tester.getRect(shown);
      for (final type in [SeatView, TableCorner]) {
        for (final e in find.byType(type).evaluate()) {
          final other = tester
              .getRect(find.byWidget(e.widget))
              .deflate(type == SeatView ? 8 : 0);
          final shared = rect.intersect(other);
          expect(
            shared.width <= 5 || shared.height <= 5,
            isTrue,
            reason: '$other verdeckt $rect',
          );
        }
      }
      await _shot(tester, '$name-${match.board.step.name}');
    }
    expect((Offset.zero & size).contains(rect.topLeft), isTrue);
    expect((Offset.zero & size).contains(rect.bottomRight), isTrue);
  }

  await expectVisible();
  while (match.board.step != core.ContractStep.play) {
    final seat = match.toMove!;
    switch (match.board.step) {
      case core.ContractStep.bid:
        final bids = beggar && seat == (caller + 1) % players;
        match.bid(seat, bids ? core.Contract.bettler.plain : null);
      case core.ContractStep.discard:
        // Auch wer die Karte ablegt, lässt sie bis zum Ausspielen liegen.
        match.discard(seat, match.hand(seat).take(2).toList());
      default:
        match.kontra(seat, said: false);
    }
    await expectVisible();
  }
  if (!watching) expect(panels, greaterThan(0));

  match.play(match.toMove!, match.legalCards().first);
  game.receive(view());
  await settle();
  expect(game.board.turnedUp, isNull);
  expect(
    _cardIn(TableView, card),
    game.pile.single.cards.single == card ? findsOneWidget : findsNothing,
  );
  await tester.pumpWidget(const SizedBox());
  game.dispose();
  await tester.pump(const Duration(seconds: 13));
}

void main() {
  for (final players in [3, 4]) {
    for (final size in const [
      Size(320, 568),
      Size(390, 844),
      Size(844, 390),
      Size(820, 1180),
      Size(1376, 1032),
    ]) {
      testWidgets('$size, zu $players: die aufgeschlagene Karte bleibt bis zum '
          'Ausspielen sichtbar', (tester) async {
        for (var caller = 0; caller < players; caller++) {
          await _check(tester, size, players, caller);
        }
        await _check(tester, size, players, 1, beggar: true);
      });
    }
    testWidgets('Fernseher, zu $players: die aufgeschlagene Karte bleibt bis '
        'zum Ausspielen sichtbar', (tester) async {
      for (var caller = 0; caller < players; caller++) {
        await _check(
          tester,
          const Size(1920, 1080),
          players,
          caller,
          watching: true,
        );
      }
    });
  }
}
