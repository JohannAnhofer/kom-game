import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/contract_controller.dart';
import 'package:kom_app/schnapsen_controller.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/widgets/contract_table.dart';
import 'package:kom_app/widgets/schnapsen_table.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schnapsen_core/schnapsen_core.dart' as core;
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

import 'helpers.dart';

const _names = ['Johny', 'Resi', 'Franz', 'Vroni'];
const _sizes = [Size(320, 568), Size(390, 844), Size(844, 390)];

List<core.SeatInfo> _seats(int count) => [
  for (final (p, name) in _names.take(count).indexed)
    core.SeatInfo(name, p == 0 ? core.SeatStatus.present : core.SeatStatus.bot),
];

List<core.Card> _cards(String text) => [
  for (final c in text.split(' '))
    core.schnapsenCard(
      switch (c[0]) {
        'k' => core.Suit.clubs,
        'p' => core.Suit.spades,
        'h' => core.Suit.hearts,
        _ => core.Suit.diamonds,
      },
      switch (c[1]) {
        'B' => core.Rank.jack,
        'D' => core.Rank.queen,
        'K' => core.Rank.king,
        'X' => core.Rank.ten,
        _ => core.Rank.ace,
      },
    ),
];

Future<void> _show(WidgetTester tester, Size size, Widget table) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    SettingsScope(
      settings: await testSettings(),
      child: MaterialApp(theme: komTheme(Cloth.petrol), home: table),
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _openFromScores(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Punktestand'));
  await _settle(tester);
  await tester.tap(find.text('Protokoll'));
  await _settle(tester);
}

Future<void> _close(WidgetTester tester) async {
  await tester.tapAt(const Offset(5, 5));
  await _settle(tester);
}

void main() {
  // Das Plugin merkt sich beim ersten Teilen, mit wem es spricht.
  final platform = FakeShare();
  setUpAll(() => SharePlatform.instance = platform);
  setUp(platform.shared.clear);
  void expectShared(List<String> files) => expect([
    for (final params in platform.shared) params.fileNameOverrides!.single,
  ], files);

  for (final size in _sizes) {
    testWidgets('zu dritt bei ${size.width.toInt()} Breite', (tester) async {
      final match = core.ContractMatch(core.ContractSeats.three, firstDealer: 2)
        // Du: hB kK kA dA pK pX, Resi: hD hK dB dD dK dX, Talon: hX pB.
        ..deal(
          _cards(
            'pK pX hB hD hK dB hA kX pA hX pB kK kA dA dD dK dX '
            'kB kD pD',
          ),
        );
      core.ContractSnapshot table() =>
          core.ContractSnapshot.of(match, _seats(3), 0);
      final game = ContractController(
        first: table(),
        send: (_) {},
        pace: () => 0,
      );
      void act(void Function() move) {
        move();
        game.receive(table().toJson());
      }

      await _show(
        tester,
        size,
        ContractTable(game: game, matchOverActions: const []),
      );
      act(() => match.nameTrump(0, _cards('pK').single));
      act(() => match.bid(0));
      act(() => match.bid(1, core.Contract.zehnergang.plain));
      act(() => match.bid(2));
      act(() => match.discard(1, _cards('hX pB')));
      act(() => match.kontra(2, said: true));
      act(() => match.kontra(1, said: false));
      act(() => match.play(1, _cards('dX').single));
      act(() => match.play(2, match.legalCards().first));
      act(() => match.play(0, match.legalCards().first));
      act(() => match.play(1, _cards('dK').single));
      act(() => match.play(2, match.legalCards().first));
      act(() => match.play(0, match.legalCards().first));
      await _settle(tester);

      await _openFromScores(tester);
      for (final text in [
        'Protokoll Runde 1',
        'Zehnergang: Resi',
        'Du rufst Pik',
        'Du: weiter',
        'Resi: Zehnergang',
        'Resi nimmt den Talon',
        'Resi legt zwei Karten ab',
        'Franz spritzt: doppelt',
        '1. Stich',
        '2. Stich',
        // Vom Gegner ist nur der erste Stich offen.
        'verdeckt bis zum Ende der Runde',
        'Wird nach der Runde aufgedeckt.',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('Resi hat abgelegt'), findsNothing);
      expect(tester.takeException(), isNull);
      await _close(tester);

      act(() => match.layDown(1));
      await _settle(tester);
      expect(match.board.laidDown!.holds, isTrue);
      await tester.tap(find.text('Protokoll'));
      await _settle(tester);
      for (final text in [
        'Zehnergang: Resi. Punkte: Resi +16',
        'Resi legt auf',
        'Resi hatte noch',
        'Du hattest noch',
        'Lag im Talon',
        'Resi hat abgelegt',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('verdeckt bis zum Ende der Runde'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Herz 10, Pik Bube')), findsWidgets);
      expect(tester.takeException(), isNull);
      await _close(tester);

      // In der nächsten Runde lässt sich noch zurückblättern.
      act(match.startNextRound);
      await _settle(tester);
      await _openFromScores(tester);
      expect(find.text('Protokoll Runde 2'), findsOneWidget);
      expect(find.text('Noch keine'), findsOneWidget);
      await tester.tap(find.byTooltip('Vorige Runde'));
      await _settle(tester);
      expect(find.text('Protokoll Runde 1'), findsOneWidget);
      expect(find.text('Resi hat abgelegt'), findsOneWidget);
      await tapShare(tester, 'Als PDF teilen');
      await tapShare(tester, 'Alle Runden');
      expectShared([
        'Protokoll Schnapsen zu dritt Runde 1.pdf',
        'Protokoll Schnapsen zu dritt.pdf',
      ]);
      await tester.tap(find.byTooltip('Folgende Runde'));
      await _settle(tester);
      expect(find.text('Protokoll Runde 2'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _close(tester);
      game.dispose();
    });

    testWidgets('zu zweit bei ${size.width.toInt()} Breite', (tester) async {
      final match = core.SchnapsenMatch(firstDealer: 1)
        ..deal(
          _cards(
            'hB kA kX pA pX pB hA kK kD pK pD hX hK hD dA dX dK dD '
            'dB kB',
          ),
        );
      core.SchnapsenSnapshot table() =>
          core.SchnapsenSnapshot.of(match, _seats(2), 0);
      final game = SchnapsenController(
        first: table(),
        send: (_) {},
        pace: () => 0,
      );
      void act(void Function() move) {
        move();
        game.receive(table().toJson());
      }

      await _show(
        tester,
        size,
        SchnapsenTable(game: game, matchOverActions: const []),
      );
      act(() => match.swap(0));
      act(() => match.play(0, _cards('kA').single));
      act(() => match.play(1, match.legalCards().first));
      await _settle(tester);
      await _openFromScores(tester);
      for (final text in [
        'Trumpf Herz',
        'Du tauschst den Buben gegen',
        '1. Stich',
        'Offene Trumpfkarte',
        'Du hast gezogen',
        'Der Rest wird nach der Runde aufgedeckt.',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('Resi hat gezogen'), findsNothing);
      expect(tester.takeException(), isNull);
      await _close(tester);

      act(() => match.close(0));
      act(() => match.claim(0));
      await _settle(tester);
      await tester.tap(find.text('Protokoll'));
      await _settle(tester);
      for (final text in [
        'Trumpf Herz. Punkte: Resi +3',
        'Du drehst zu',
        'Du meldest 66',
        'Resi hat gezogen',
        'Liegen geblieben',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      await tapShare(tester, 'Als PDF teilen');
      expectShared(['Protokoll Schnapsen zu zweit Runde 1.pdf']);
      expect(tester.takeException(), isNull);
      await _close(tester);
      game.dispose();
    });
  }

  testWidgets('zu viert passen vier Karten nebeneinander', (tester) async {
    final match = core.ContractMatch(core.ContractSeats.four, firstDealer: 3)
      ..startNextRound()
      ..nameTrump(0);
    for (final p in [0, 1, 2, 3]) {
      match.bid(p);
    }
    while (match.board.step == core.ContractStep.kontra) {
      match.kontra(match.toMove!, said: false);
    }
    while (match.toMove != null) {
      match.play(match.toMove!, match.legalCards().first);
    }
    final game = ContractController(
      first: core.ContractSnapshot.of(match, _seats(4), 0),
      send: (_) {},
      pace: () => 0,
    );
    await _show(
      tester,
      const Size(320, 568),
      ContractTable(game: game, matchOverActions: const []),
    );
    await tester.tap(find.text('Protokoll'));
    await _settle(tester);
    final won = match.board.result!.declarerWon;
    final points = match.board.result!.points;
    expect(
      find.text(
        'Normales Spiel: Du. '
        'Punkte: ${won ? 'Du und Franz' : 'Resi und Vroni'} +$points',
      ),
      findsOneWidget,
    );
    expect(find.text('5. Stich'), findsOneWidget);
    expect(find.text('verdeckt bis zum Ende der Runde'), findsNothing);
    // Zu viert gibt es keinen Talon.
    expect(find.text('Talon'), findsNothing);
    await tapShare(tester, 'Als PDF teilen');
    expectShared(['Protokoll Schnapsen zu viert Runde 1.pdf']);
    expect(tester.takeException(), isNull);
    await _close(tester);
    game.dispose();
  });
}
