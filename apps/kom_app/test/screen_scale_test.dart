import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/main.dart';
import 'package:kom_app/widgets/hand_view.dart';
import 'package:kom_app/widgets/playing_card.dart';
import 'package:kom_app/widgets/screen_scale.dart';
import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Breite der ersten Handkarte auf dem Bildschirm.
double _handCardWidth(WidgetTester tester) => tester
    .getRect(
      find
          .descendant(
            of: find.byType(HandView),
            matching: find.byType(PlayingCard),
          )
          .first,
    )
    .width;

void main() {
  test('Handys bleiben unverändert, Tablets werden größer', () {
    expect(scaleForScreen(const Size(402, 874)), 1);
    expect(scaleForScreen(const Size(874, 402)), 1);
    expect(scaleForScreen(const Size(834, 1210)), closeTo(1.13, 0.01));
    expect(scaleForScreen(const Size(1032, 1376)), closeTo(1.39, 0.01));
    expect(
      scaleForScreen(const Size(1376, 1032)),
      scaleForScreen(const Size(1032, 1376)),
    );
  });

  testWidgets('Abstände des Geräts werden mitgerechnet', (tester) async {
    _setSize(tester, const Size(925, 1200));
    tester.view.padding = const FakeViewPadding(top: 30, bottom: 15);
    late MediaQueryData inner;
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => ScreenScale(child: child!),
        home: Builder(
          builder: (context) {
            inner = MediaQuery.of(context);
            return const SizedBox.expand();
          },
        ),
      ),
    );
    expect(inner.size, const Size(740, 960));
    expect(inner.padding, const EdgeInsets.only(top: 24, bottom: 12));
  });

  for (final size in const [
    Size(834, 1210),
    Size(1210, 834),
    Size(1032, 1376),
    Size(1376, 1032),
  ]) {
    testWidgets('$size: „Neue Partie“ ist ohne Scrollen zu sehen', (
      tester,
    ) async {
      _setSize(tester, size);
      tester.view.padding = const FakeViewPadding(top: 32, bottom: 20);
      for (final game in GameKind.values) {
        await tester.pumpWidget(
          KomApp(
            key: ValueKey(game),
            settings: await testSettings({'game': game.name}),
          ),
        );
        final button = tester.getRect(
          find.widgetWithText(FilledButton, 'Neue Partie'),
        );
        expect(button.bottom, lessThan(size.height - 20), reason: game.label);
      }
    });
  }

  testWidgets('Drehen und Verkleinern behält die laufende Partie', (
    tester,
  ) async {
    _setSize(tester, const Size(1032, 1376));
    await tester.pumpWidget(
      KomApp(settings: await testSettings({'game': 'whist'})),
    );
    await tester.tap(find.text('Neue Partie'));
    await tester.pumpAndSettle();
    final game = tester.widget<HandView>(find.byType(HandView)).game;
    expect(_handCardWidth(tester), greaterThan(110));

    for (final size in const [Size(1376, 1032), Size(400, 1032)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.widget<HandView>(find.byType(HandView)).game, same(game));
    }
    expect(_handCardWidth(tester), lessThan(70));
  });
}
