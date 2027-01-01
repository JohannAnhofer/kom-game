import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/main.dart';
import 'package:kom_app/widgets/hand_view.dart';
import 'package:kom_app/widgets/playing_card.dart';
import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;

import 'helpers.dart';

const _sizes = {
  'kleines Handy': Size(320, 568),
  'Handy hoch': Size(390, 844),
  'Handy quer': Size(844, 390),
  'iPad Pro hoch': Size(1032, 1376),
  'iPad Pro quer': Size(1376, 1032),
  'Tablet': Size(820, 1180),
};

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  for (final MapEntry(key: name, value: size) in _sizes.entries) {
    for (final players in [3, 4, 8]) {
      testWidgets('$name, $players Spieler: Tisch ohne Layoutfehler', (
        tester,
      ) async {
        _setSize(tester, size);
        final setup = PraesidentSetup(
          players: players,
          settings: core.RuleSettings(
            packs: core.RuleSettings.suggestedPacks(players),
          ),
        );
        final settings = await testSettings({
          'setup': jsonEncode(setup.toJson()),
        });
        await tester.pumpWidget(KomApp(settings: settings));
        await _tapText(tester, 'Neue Partie');
        expect(find.text('Legen'), findsOneWidget);
        expect(find.byType(PlayingCard), findsWidgets);
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
        expect(tester.takeException(), isNull);

        await tester.tap(find.byTooltip('Partie verlassen'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Verlassen'));
        await tester.pumpAndSettle();
        expect(find.text('Neue Partie'), findsOneWidget);
      });
    }

    test('$name: jede Hand passt in die Breite', () {
      final deck = core.buildPacks(4)..shuffle();
      final layout = HandLayout.forScreen(size, size.width - 16);
      for (var n = 1; n <= 39; n++) {
        final hand = core.sortedCards(deck.take(n));
        final height = layout.heightFor(n);
        final positions = layout.positions(
          hand,
          height,
          groupOf: (c) => (c as core.Card).rank,
        );
        expect(positions, hasLength(n));
        for (final p in positions.values) {
          expect(p.dx, greaterThanOrEqualTo(-0.01));
          expect(
            p.dx + layout.cardWidth,
            lessThanOrEqualTo(layout.width + .01),
          );
          expect(p.dy, greaterThanOrEqualTo(-0.01));
        }
      }
    });
  }

  testWidgets('Einstellungen bleiben gespeichert', (tester) async {
    _setSize(tester, const Size(390, 844));
    final settings = await testSettings();
    await tester.pumpWidget(KomApp(settings: settings));
    await _tapText(tester, 'Einstellungen');
    await tester.tap(find.text('Blau'));
    await tester.tap(find.text('Schnell'));
    await tester.scrollUntilVisible(find.text('Höfliche Titel'), 100);
    await tester.tap(find.text('Höfliche Titel'));
    await tester.pumpAndSettle();

    final reloaded = await AppSettings.load();
    expect(reloaded.cloth.label, 'Blau');
    expect(reloaded.pace, Pace.fast);
    expect(reloaded.titleLabel(core.Title.scum), 'Bettler');
  });

  testWidgets('angefangene Partie lässt sich fortsetzen', (tester) async {
    _setSize(tester, const Size(390, 844));
    final settings = await testSettings();
    settings.keepSaved(
      GameKind.praesident,
      const SavedPraesident(
        setup: PraesidentSetup(),
        completedRounds: 3,
        scores: [9, 6, 0, 3],
        lastFinishOrder: [0, 1, 3, 2],
      ),
    );
    final reloaded = await AppSettings.load();
    await tester.pumpWidget(KomApp(settings: reloaded));
    await _tapText(tester, 'Fortsetzen: Runde 4 von 10');
    expect(find.text('Du bist Präsident'), findsOneWidget);
    expect(find.text('Zurückgeben'), findsOneWidget);
  });

  testWidgets('„Jeder nur einmal“ wird gespeichert und ersetzt '
      '„Wiedereinsteigen“', (tester) async {
    _setSize(tester, const Size(390, 844));
    await tester.pumpWidget(KomApp(settings: await testSettings()));
    await _tapText(tester, 'Regeln der Partie');
    expect(find.text('Wiedereinsteigen'), findsOneWidget);
    await _tapText(tester, 'Jeder nur einmal');
    expect(find.text('Wiedereinsteigen'), findsNothing);
    final reloaded = await AppSettings.load();
    expect(reloaded.praesidentSetup.settings.oneTurnPerTrick, isTrue);
  });

  test('Einstellungen aus älteren Versionen bleiben lesbar', () {
    final old = const PraesidentSetup(players: 5).toJson()
      ..remove('oneTurnPerTrick');
    final setup = PraesidentSetup.fromJson(old);
    expect(setup.players, 5);
    expect(setup.settings.oneTurnPerTrick, isFalse);
  });

  test('unlesbarer Spielstand wird ignoriert', () async {
    final settings = await testSettings({
      'savedGame': '{"setup":{}}',
      'setup': 'kaputt',
      'cloth': 'gibtsnicht',
    });
    expect(settings.savedOf(GameKind.praesident), isNull);
    expect(settings.praesidentSetup.players, 4);
  });
}
